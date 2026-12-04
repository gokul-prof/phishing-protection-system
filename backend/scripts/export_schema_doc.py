import sys
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND))

from app import models  # noqa: E402,F401
from app.core.database import Base  # noqa: E402

OUT = BACKEND.parent / "docs" / "DATABASE_SCHEMA.md"


def main():
    lines = [
        "# Database Schema",
        "",
        "Generated from the SQLAlchemy models by `backend/scripts/export_schema_doc.py`.",
        "Do not edit by hand. Re-run the script after a model change.",
        "",
    ]
    for table in sorted(Base.metadata.tables.values(), key=lambda t: t.name):
        lines += [f"## {table.name}", "", "| Column | Type | Null | Key / Index |", "|---|---|---|---|"]
        for col in table.columns:
            keys = []
            if col.primary_key:
                keys.append("PK")
            for fk in col.foreign_keys:
                keys.append(f"FK -> {fk.target_fullname}")
            if col.unique:
                keys.append("unique")
            if col.index:
                keys.append("index")
            lines.append(
                f"| {col.name} | {col.type} | {'yes' if col.nullable else 'no'} | {', '.join(keys)} |"
            )
        extras = []
        for idx in table.indexes:
            cols = ", ".join(c.name for c in idx.columns)
            if len(idx.columns) > 1:
                extras.append(f"- Composite index `{idx.name}`: ({cols})")
        for c in table.constraints:
            if c.__class__.__name__ == "UniqueConstraint" and len(c.columns) > 1:
                extras.append(f"- Unique constraint `{c.name}`: ({', '.join(col.name for col in c.columns)})")
        if extras:
            lines += [""] + extras
        lines.append("")

    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text("\n".join(lines), encoding="utf-8")
    print(f"Saved: {OUT} ({len(Base.metadata.tables)} tables)")


if __name__ == "__main__":
    main()
