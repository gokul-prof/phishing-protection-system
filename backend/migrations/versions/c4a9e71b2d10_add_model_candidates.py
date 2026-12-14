"""add model_candidates table for phase 10E

Revision ID: c4a9e71b2d10
Revises: 9b2c4e1a8f03
Create Date: 2026-12-14 11:04:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "c4a9e71b2d10"
down_revision: Union[str, Sequence[str], None] = "9b2c4e1a8f03"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "model_candidates",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("candidate_id", sa.String(length=40), nullable=False),
        sa.Column("model_name", sa.String(length=50), nullable=False),
        sa.Column("dataset_source", sa.String(length=255), nullable=False),
        sa.Column("dataset_sha256", sa.String(length=64), nullable=False),
        sa.Column("train_rows", sa.Integer(), nullable=False),
        sa.Column("test_rows", sa.Integer(), nullable=False),
        sa.Column("threshold", sa.Float(), nullable=False),
        sa.Column("candidate_metrics_json", sa.Text(), nullable=False),
        sa.Column("prod_metrics_json", sa.Text(), nullable=False),
        sa.Column("passed_gate", sa.Boolean(), nullable=False),
        sa.Column("gate_reason", sa.String(length=255), nullable=False),
        sa.Column("status", sa.String(length=20), nullable=False),
        sa.Column("artifact_dir", sa.String(length=255), nullable=False),
        sa.Column("created_by", sa.Integer(), nullable=True),
        sa.Column("promoted_by", sa.Integer(), nullable=True),
        sa.Column("promoted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_model_candidates_candidate_id"), "model_candidates", ["candidate_id"], unique=True)
    op.create_index(op.f("ix_model_candidates_created_at"), "model_candidates", ["created_at"], unique=False)
    op.create_index(op.f("ix_model_candidates_passed_gate"), "model_candidates", ["passed_gate"], unique=False)
    op.create_index(op.f("ix_model_candidates_status"), "model_candidates", ["status"], unique=False)


def downgrade() -> None:
    op.drop_index(op.f("ix_model_candidates_status"), table_name="model_candidates")
    op.drop_index(op.f("ix_model_candidates_passed_gate"), table_name="model_candidates")
    op.drop_index(op.f("ix_model_candidates_created_at"), table_name="model_candidates")
    op.drop_index(op.f("ix_model_candidates_candidate_id"), table_name="model_candidates")
    op.drop_table("model_candidates")
