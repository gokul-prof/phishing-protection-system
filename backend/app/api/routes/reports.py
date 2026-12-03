from fastapi import APIRouter, Depends, HTTPException, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.database import get_db
from app.core.rate_limit import rate_limit
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.services.report_service import build_scan_pdf

router = APIRouter(prefix="/reports", tags=["Reports"])


@router.get("/pdf/{scan_id}", dependencies=[Depends(rate_limit("report_pdf", 20))])
def scan_report_pdf(
    scan_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = db.scalar(
        select(ScanHistory).where(ScanHistory.scan_id == scan_id, ScanHistory.user_id == user.id)
    )
    if scan is None:
        raise HTTPException(status_code=404, detail="Scan not found")

    pdf = build_scan_pdf(scan)
    return Response(
        content=pdf,
        media_type="application/pdf",
        headers={"Content-Disposition": f'attachment; filename="scan-report-{scan.scan_id[:8]}.pdf"'},
    )
