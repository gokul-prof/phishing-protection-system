"""add threat_feed_runs table for phase 10D

Revision ID: 9b2c4e1a8f03
Revises: 70ed5fa0ee58
Create Date: 2026-12-14 11:02:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "9b2c4e1a8f03"
down_revision: Union[str, Sequence[str], None] = "70ed5fa0ee58"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "threat_feed_runs",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("source", sa.String(length=30), nullable=False),
        sa.Column("status", sa.String(length=20), nullable=False),
        sa.Column("fetched_count", sa.Integer(), nullable=False),
        sa.Column("added_count", sa.Integer(), nullable=False),
        sa.Column("updated_count", sa.Integer(), nullable=False),
        sa.Column("skipped_count", sa.Integer(), nullable=False),
        sa.Column("error_message", sa.Text(), nullable=True),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("finished_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_threat_feed_runs_source"), "threat_feed_runs", ["source"], unique=False)
    op.create_index(op.f("ix_threat_feed_runs_started_at"), "threat_feed_runs", ["started_at"], unique=False)
    op.create_index(op.f("ix_threat_feed_runs_status"), "threat_feed_runs", ["status"], unique=False)


def downgrade() -> None:
    op.drop_index(op.f("ix_threat_feed_runs_status"), table_name="threat_feed_runs")
    op.drop_index(op.f("ix_threat_feed_runs_started_at"), table_name="threat_feed_runs")
    op.drop_index(op.f("ix_threat_feed_runs_source"), table_name="threat_feed_runs")
    op.drop_table("threat_feed_runs")
