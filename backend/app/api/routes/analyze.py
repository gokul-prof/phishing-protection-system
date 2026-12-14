from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.api.deps import get_optional_user
from app.core.database import get_db
from app.core.rate_limit import rate_limit
from app.models.user import User
from app.schemas.analyze import (
    DeepAnalyzeRequest,
    DomainAnalyzeRequest,
    DomainAnalyzeResponse,
    MessageAnalyzeRequest,
    MessageAnalyzeResponse,
)
from app.services.domain_analyzer import analyze_url_and_domain
from app.services.message_analyzer import analyze_message_links
from app.services.prediction_service import (
    InvalidURLError,
    PredictionService,
    get_prediction_service,
)

router = APIRouter(prefix="/analyze", tags=["Advanced Analysis"])


@router.post(
    "/domain",
    response_model=DomainAnalyzeResponse,
    dependencies=[Depends(rate_limit("analyze_domain", 20))],
)
def analyze_domain(
    payload: DomainAnalyzeRequest,
    service: PredictionService = Depends(get_prediction_service),
    user: Optional[User] = Depends(get_optional_user),
    db: Session = Depends(get_db),
):
    """Phase 10A: URL signals, blocklist/reputation, and isolated worker DNS/SSL/RDAP/redirect check."""
    try:
        return analyze_url_and_domain(
            db=db,
            service=service,
            url=payload.url,
            user=user,
            include_live_inspection=payload.include_live_inspection,
            include_page_fetch=payload.include_page_fetch,
        )
    except InvalidURLError as exc:
        raise HTTPException(status_code=422, detail=str(exc))


@router.post(
    "/message",
    response_model=MessageAnalyzeResponse,
    dependencies=[Depends(rate_limit("analyze_message", 30))],
)
def analyze_message(
    payload: MessageAnalyzeRequest,
    service: PredictionService = Depends(get_prediction_service),
    user: Optional[User] = Depends(get_optional_user),
    db: Session = Depends(get_db),
):
    """Phase 10C: Extract and analyze links inside user-submitted SMS, Email, or Chat messages."""
    return analyze_message_links(
        db=db,
        service=service,
        channel=payload.channel,
        text=payload.text,
        user=user,
    )


@router.post(
    "/deep",
    response_model=DomainAnalyzeResponse,
    dependencies=[Depends(rate_limit("analyze_deep", 20))],
)
def analyze_deep(
    payload: DeepAnalyzeRequest,
    service: PredictionService = Depends(get_prediction_service),
    user: Optional[User] = Depends(get_optional_user),
    db: Session = Depends(get_db),
):
    """Phase 10B: Full URL, domain, and isolated passive website HTML/form/login analysis."""
    try:
        return analyze_url_and_domain(
            db=db,
            service=service,
            url=payload.url,
            user=user,
            include_live_inspection=payload.include_live_inspection,
            include_page_fetch=payload.include_page_fetch,
        )
    except InvalidURLError as exc:
        raise HTTPException(status_code=422, detail=str(exc))


@router.post(
    "/message",
    response_model=MessageAnalyzeResponse,
    dependencies=[Depends(rate_limit("analyze_message", 30))],
)
def analyze_message(
    payload: MessageAnalyzeRequest,
    service: PredictionService = Depends(get_prediction_service),
    user: Optional[User] = Depends(get_optional_user),
    db: Session = Depends(get_db),
):
    """Phase 10C: Extract and analyze links inside user-submitted SMS, Email, or Chat messages."""
    return analyze_message_links(
        db=db,
        service=service,
        channel=payload.channel,
        text=payload.text,
        user=user,
    )
