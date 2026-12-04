import logging
from typing import Optional

from fastapi import Request
from sqlalchemy.orm import Session

from app.models.audit_log import AuditLog

logger = logging.getLogger("app.audit")


def client_ip(request: Optional[Request]) -> Optional[str]:
    if request is not None and request.client:
        return request.client.host
    return None


def audit(
    db: Session,
    action: str,
    request: Optional[Request] = None,
    user_id: Optional[int] = None,
    target: Optional[str] = None,
    detail: Optional[str] = None,
) -> None:
    """Audit record save pannum. Fail aanaalum request-a break pannaadhu."""
    try:
        db.add(
            AuditLog(
                user_id=user_id,
                action=action[:50],
                target=target[:255] if target else None,
                ip_address=client_ip(request),
                detail=detail[:500] if detail else None,
            )
        )
        db.commit()
    except Exception:
        db.rollback()
        logger.exception("audit log failed")