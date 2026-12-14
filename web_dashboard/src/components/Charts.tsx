import React, { useState } from "react";
import type { DailyStat, ModelBenchmarkRow } from "../types/api";
import { formatPercent, formatShortDate } from "../utils/format";

interface VerdictDonutProps {
  legitimate: number;
  suspicious: number;
  phishing: number;
  title?: string;
}

export const VerdictDonutChart: React.FC<VerdictDonutProps> = ({
  legitimate,
  suspicious,
  phishing,
}) => {
  const total = legitimate + suspicious + phishing;
  const radius = 52;
  const circumference = 2 * Math.PI * radius;

  const segments = [
    { key: "legitimate", label: "Safe", value: legitimate, color: "var(--safe)" },
    { key: "suspicious", label: "Suspicious", value: suspicious, color: "var(--warn)" },
    { key: "phishing", label: "Phishing", value: phishing, color: "var(--danger)" },
  ];

  let offset = 0;

  return (
    <div style={{ display: "flex", alignItems: "center", gap: 22, flexWrap: "wrap" }}>
      <svg
        width="144"
        height="144"
        viewBox="0 0 144 144"
        role="img"
        aria-label={`Scan verdict breakdown across ${total} total scans`}
      >
        <circle
          cx="72"
          cy="72"
          r={radius}
          fill="none"
          stroke="var(--bg-subtle)"
          strokeWidth="16"
        />
        {total > 0 &&
          segments.map((seg) => {
            if (seg.value <= 0) return null;
            const dash = (seg.value / total) * circumference;
            const dashArray = `${dash} ${circumference - dash}`;
            const currentOffset = offset;
            offset += dash;
            return (
              <circle
                key={seg.key}
                cx="72"
                cy="72"
                r={radius}
                fill="none"
                stroke={seg.color}
                strokeWidth="16"
                strokeDasharray={dashArray}
                strokeDashoffset={-currentOffset}
                transform="rotate(-90 72 72)"
              />
            );
          })}
        <text
          x="72"
          y="68"
          textAnchor="middle"
          fill="var(--text-primary)"
          fontSize="20"
          fontWeight="700"
        >
          {total}
        </text>
        <text
          x="72"
          y="86"
          textAnchor="middle"
          fill="var(--text-muted)"
          fontSize="11"
        >
          scans
        </text>
      </svg>

      <div style={{ display: "flex", flexDirection: "column", gap: 8, flex: 1, minWidth: 140 }}>
        {segments.map((seg) => {
          const pct = total > 0 ? Math.round((seg.value / total) * 100) : 0;
          return (
            <div
              key={seg.key}
              style={{ display: "flex", alignItems: "center", justifyContent: "space-between", fontSize: "0.86rem" }}
            >
              <span style={{ display: "inline-flex", alignItems: "center", gap: 8 }}>
                <span
                  style={{
                    width: 10,
                    height: 10,
                    borderRadius: "50%",
                    background: seg.color,
                    display: "inline-block",
                  }}
                />
                {seg.label}
              </span>
              <span className="mono" style={{ color: "var(--text-secondary)" }}>
                {seg.value} ({pct}%)
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
};

interface DailyTrendProps {
  data: DailyStat[];
  emptyText?: string;
}

export const DailyTrendChart: React.FC<DailyTrendProps> = ({ data, emptyText }) => {
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);

  if (!data.length) {
    return (
      <div className="empty-state" style={{ padding: "24px 12px" }}>
        {emptyText || "No daily activity recorded yet."}
      </div>
    );
  }

  const maxTotal = Math.max(
    1,
    ...data.map((d) => d.legitimate + d.suspicious + d.phishing)
  );
  const width = 560;
  const height = 190;
  const padLeft = 28;
  const padRight = 10;
  const padTop = 14;
  const padBottom = 28;
  const chartW = width - padLeft - padRight;
  const chartH = height - padTop - padBottom;
  const step = chartW / data.length;
  const barW = Math.min(26, Math.max(8, step * 0.56));

  const hovered = hoveredIdx !== null ? data[hoveredIdx] : null;

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
      <div style={{ width: "100%", overflowX: "auto" }}>
        <svg
          viewBox={`0 0 ${width} ${height}`}
          style={{ width: "100%", minWidth: 320, height: "auto", display: "block" }}
          role="img"
          aria-label="Daily detection volume chart"
        >
          {[0, 0.5, 1].map((frac) => {
            const y = padTop + chartH * (1 - frac);
            const labelVal = Math.round(maxTotal * frac);
            return (
              <g key={frac}>
                <line
                  x1={padLeft}
                  y1={y}
                  x2={width - padRight}
                  y2={y}
                  stroke="var(--border-color)"
                  strokeDasharray={frac > 0 ? "3 3" : undefined}
                />
                <text
                  x={padLeft - 5}
                  y={y + 4}
                  textAnchor="end"
                  fill="var(--text-muted)"
                  fontSize="10"
                >
                  {labelVal}
                </text>
              </g>
            );
          })}

          {data.map((row, idx) => {
            const x = padLeft + idx * step + (step - barW) / 2;
            const legitH = (row.legitimate / maxTotal) * chartH;
            const suspH = (row.suspicious / maxTotal) * chartH;
            const phishH = (row.phishing / maxTotal) * chartH;
            const yLegit = padTop + chartH - legitH;
            const ySusp = yLegit - suspH;
            const yPhish = ySusp - phishH;
            const showTick = data.length <= 10 || idx % Math.ceil(data.length / 7) === 0 || idx === data.length - 1;

            return (
              <g
                key={row.stat_date}
                onMouseEnter={() => setHoveredIdx(idx)}
                onMouseLeave={() => setHoveredIdx(null)}
                style={{ cursor: "pointer" }}
              >
                {legitH > 0 && (
                  <rect x={x} y={yLegit} width={barW} height={legitH} rx={2} fill="var(--safe)" />
                )}
                {suspH > 0 && (
                  <rect x={x} y={ySusp} width={barW} height={suspH} rx={2} fill="var(--warn)" />
                )}
                {phishH > 0 && (
                  <rect x={x} y={yPhish} width={barW} height={phishH} rx={2} fill="var(--danger)" />
                )}
                {showTick && (
                  <text
                    x={x + barW / 2}
                    y={height - 8}
                    textAnchor="middle"
                    fill="var(--text-muted)"
                    fontSize="10"
                  >
                    {formatShortDate(row.stat_date)}
                  </text>
                )}
              </g>
            );
          })}
        </svg>
      </div>

      <div
        style={{
          display: "flex",
          justifyContent: "space-between",
          alignItems: "center",
          flexWrap: "wrap",
          gap: 10,
          fontSize: "0.78rem",
          color: "var(--text-secondary)",
        }}
      >
        <div style={{ display: "flex", gap: 14 }}>
          <span>
            <strong style={{ color: "var(--safe)" }}>■</strong> Safe
          </span>
          <span>
            <strong style={{ color: "var(--warn)" }}>■</strong> Suspicious
          </span>
          <span>
            <strong style={{ color: "var(--danger)" }}>■</strong> Phishing
          </span>
        </div>
        {hovered ? (
          <span className="mono">
            {hovered.stat_date}: {hovered.legitimate} safe · {hovered.suspicious} suspicious · {hovered.phishing} phishing
          </span>
        ) : (
          <span>Hover bars for daily totals</span>
        )}
      </div>
    </div>
  );
};

type MetricKey = "f1" | "roc_auc" | "accuracy" | "precision" | "recall" | "fpr";

export const BenchmarkBarChart: React.FC<{
  rows: ModelBenchmarkRow[];
  metric: MetricKey;
}> = ({ rows, metric }) => {
  if (!rows.length) return null;

  return (
    <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
      {rows.map((row) => {
        const val = row[metric];
        const widthPct = Math.max(2, Math.min(100, val * 100));
        const fill =
          metric === "fpr"
            ? val <= 0.11
              ? "var(--safe)"
              : "var(--warn)"
            : row.model === "XGBoost"
              ? "var(--accent)"
              : "var(--cyan)";
        return (
          <div key={row.model} className="factor-row">
            <div className="factor-head">
              <span style={{ fontWeight: row.model === "XGBoost" ? 700 : 500 }}>{row.model}</span>
              <span className="mono">{formatPercent(val)}</span>
            </div>
            <div className="progress-track">
              <div className="progress-fill" style={{ width: `${widthPct}%`, background: fill }} />
            </div>
          </div>
        );
      })}
    </div>
  );
};
