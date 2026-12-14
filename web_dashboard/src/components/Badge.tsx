import React from "react";
import { AlertTriangle, CheckCircle2, ShieldAlert } from "lucide-react";
import { verdictLabel } from "../utils/format";

export const VerdictBadge: React.FC<{ verdict: string }> = ({ verdict }) => {
  if (verdict === "phishing") {
    return (
      <span className="badge badge-danger">
        <ShieldAlert size={13} aria-hidden="true" />
        {verdictLabel(verdict)}
      </span>
    );
  }
  if (verdict === "suspicious") {
    return (
      <span className="badge badge-warn">
        <AlertTriangle size={13} aria-hidden="true" />
        {verdictLabel(verdict)}
      </span>
    );
  }
  return (
    <span className="badge badge-safe">
      <CheckCircle2 size={13} aria-hidden="true" />
      {verdictLabel(verdict)}
    </span>
  );
};

export const StatusBadge: React.FC<{ status: string }> = ({ status }) => {
  const s = status.toLowerCase();
  const cls =
    s === "active" || s === "approved" || s === "serving" || s === "online"
      ? "badge-safe"
      : s === "pending" || s === "expired" || s === "admin"
        ? "badge-warn"
        : s === "rejected" || s === "disabled" || s === "phishing"
          ? "badge-danger"
          : s === "false_positive"
            ? "badge-accent"
            : "badge-neutral";

  return <span className={`badge ${cls}`}>{status.replace(/_/g, " ")}</span>;
};
