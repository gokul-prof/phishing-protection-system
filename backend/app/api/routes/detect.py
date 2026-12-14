from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user, get_optional_user
from app.core.database import get_db
from app.core.rate_limit import rate_limit
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.schemas.detect import (
    BatchItem,
    BatchRequest,
    BatchResponse,
    DetectRequest,
    DetectResponse,
)
from app.schemas.history import ScanOut
from app.services.override_service import apply_overrides
from app.services.prediction_service import (
    InvalidURLError,
    PredictionService,
    get_prediction_service,
)
from app.services.scan_service import find_previous_scan, record_scan

router = APIRouter(prefix="/detect", tags=["Detection"])


def _annotate_duplicate_and_record(db: Session, user: Optional[User], result: dict) -> dict:
    if user is None:
        result["scan_id"] = None
        return result
    previous = find_previous_scan(db, user, result["url"])
    if previous is not None:
        result["is_duplicate"] = True
        result["previous_scan_id"] = previous.scan_id
        result["previous_scanned_at"] = previous.created_at
    result["scan_id"] = record_scan(db, user, result)
    return result


@router.post(
    "",
    response_model=DetectResponse,
    dependencies=[Depends(rate_limit("detect", 60))],
)
def detect(
    payload: DetectRequest,
    service: PredictionService = Depends(get_prediction_service),
    user: Optional[User] = Depends(get_optional_user),
    db: Session = Depends(get_db),
):
    """URL text-a analyze pannum, website-a open pannaadhu. Login pannina history-la save aagum."""
    try:
        result = service.predict(payload.url)
    except InvalidURLError as e:
        raise HTTPException(status_code=422, detail=str(e))

    result = apply_overrides(db, result)
    return _annotate_duplicate_and_record(db, user, result)


@router.post(
    "/batch",
    response_model=BatchResponse,
    dependencies=[Depends(rate_limit("detect_batch", 10))],
)
def detect_batch(
    payload: BatchRequest,
    service: PredictionService = Depends(get_prediction_service),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    results = []
    for url in payload.urls:
        try:
            r = apply_overrides(db, service.predict(url))
            r = _annotate_duplicate_and_record(db, user, r)
            results.append(BatchItem(url=url, result=r))
        except InvalidURLError as e:
            results.append(BatchItem(url=url, error=str(e)))
    return BatchResponse(results=results)


@router.get("/{scan_id}", response_model=ScanOut)
def get_scan(
    scan_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = db.scalar(
        select(ScanHistory).where(ScanHistory.scan_id == scan_id, ScanHistory.user_id == user.id)
    )
    if scan is None:
        raise HTTPException(status_code=404, detail="Scan not found")
    return scan