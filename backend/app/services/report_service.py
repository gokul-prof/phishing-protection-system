from io import BytesIO
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

from app.models.scan_history import ScanHistory

VERDICT_COLORS = {
    "phishing": colors.HexColor("#c62828"),
    "suspicious": colors.HexColor("#ef6c00"),
    "legitimate": colors.HexColor("#2e7d32"),
}

ADVICE = {
    "phishing": "Do not open this website and do not enter any password, card or personal details. "
    "If you already did, change your password and contact your bank or the service.",
    "suspicious": "Be careful. Check the address spelling and open the service from its official app "
    "or a bookmark you trust instead of this link.",
    "legitimate": "No warning signs were found in the URL text. This is not a guarantee of safety. "
    "Always check the address before entering sensitive data.",
}


def _p(text: str, style) -> Paragraph:
    """User data-va escape pannitu Paragraph-aakkum (XML injection thavirkka)."""
    return Paragraph(escape(str(text)), style)


def build_scan_pdf(scan: ScanHistory) -> bytes:
    buf = BytesIO()
    doc = SimpleDocTemplate(
        buf,
        pagesize=A4,
        leftMargin=20 * mm,
        rightMargin=20 * mm,
        topMargin=20 * mm,
        bottomMargin=20 * mm,
        title="Phishing Scan Report",
        author="Phishing Protection System",
    )
    styles = getSampleStyleSheet()
    cell = ParagraphStyle("cell", parent=styles["BodyText"], fontSize=10, leading=13, wordWrap="CJK")
    label = ParagraphStyle("label", parent=cell, fontName="Helvetica-Bold")
    small = ParagraphStyle("small", parent=cell, fontSize=8.5, leading=11, textColor=colors.HexColor("#555555"))

    verdict_color = VERDICT_COLORS.get(scan.verdict, colors.black)
    verdict_style = ParagraphStyle(
        "verdict", parent=cell, fontName="Helvetica-Bold", fontSize=14, leading=18, textColor=verdict_color
    )

    if scan.risk_score is None or (scan.risk_score == 0.0 and scan.verdict == "legitimate"):
        score = "N/A (allowlisted)"
    else:
        score = f"{scan.risk_score:.3f}"
    when = scan.created_at.strftime("%Y-%m-%d %H:%M UTC")

    rows = [
        [_p("Scan ID", label), _p(scan.scan_id, cell)],
        [_p("Date", label), _p(when, cell)],
        [_p("Website", label), _p(scan.host, cell)],
        [_p("URL (query removed)", label), _p(scan.url, cell)],
        [_p("Verdict", label), _p(scan.verdict.upper(), verdict_style)],
        [_p("Risk score", label), _p(score, cell)],
        [_p("Decided by", label), _p(scan.reason, cell)],
        [_p("Model", label), _p(scan.model_name, cell)],
    ]
    table = Table(rows, colWidths=[40 * mm, 130 * mm])
    table.setStyle(
        TableStyle(
            [
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
                ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#cccccc")),
                ("BACKGROUND", (0, 0), (0, -1), colors.HexColor("#f3f4f6")),
                ("TOPPADDING", (0, 0), (-1, -1), 6),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
            ]
        )
    )

    story = [
        Paragraph("Phishing Scan Report", styles["Title"]),
        Spacer(1, 6 * mm),
        table,
        Spacer(1, 8 * mm),
        Paragraph("What to do", styles["Heading3"]),
        _p(ADVICE.get(scan.verdict, ""), cell),
        Spacer(1, 8 * mm),
        Paragraph("About this result", styles["Heading3"]),
        _p(
            "The risk score is an estimate made from the text of the URL only. The website itself was "
            "not opened or inspected. The score is not a guarantee that a site is safe or malicious, "
            "and pages on popular hosting platforms cannot be judged from the URL alone.",
            small,
        ),
    ]
    doc.build(story)
    return buf.getvalue()
