from fastapi import APIRouter, Depends, HTTPException

from app.schemas.detect import DetectRequest, DetectResponse
from app.services.prediction_service import (
    InvalidURLError,
    PredictionService,
    get_prediction_service,
)

router = APIRouter(prefix="/detect", tags=["Detection"])


@router.post("", response_model=DetectResponse)
def detect(
    payload: DetectRequest,
    service: PredictionService = Depends(get_prediction_service),
):
    """URL-a analyze pannum. Website-a open pannaadhu, URL text mattum paarkkum."""
    try:
        return service.predict(payload.url)
    except InvalidURLError as e:
        raise HTTPException(status_code=422, detail=str(e))