import type { MyStats, ProtectionStatus } from "../types/api";

export interface SecurityFactor {
  id: string;
  label: string;
  points: number;
  maxPoints: number;
  healthy: boolean;
  detail: string;
}

export interface SecurityPosture {
  score: number;
  label: "Strong" | "Moderate" | "Needs Attention";
  factors: SecurityFactor[];
}

export function calculateSecurityPosture(
  protection: ProtectionStatus | null,
  stats: MyStats | null,
  deviceCount: number
): SecurityPosture {
  const enabled = Boolean(protection?.enabled);
  const blockPhishing = Boolean(protection?.block_phishing);
  const notifySuspicious = Boolean(protection?.notify_suspicious);
  const unreadAlerts = stats?.unread_alerts ?? 0;
  const totalScans = stats?.total_scans ?? 0;
  const phishingCount = stats?.scans_by_verdict?.phishing ?? 0;

  const factors: SecurityFactor[] = [
    {
      id: "protection",
      label: "Background Protection",
      points: enabled ? 35 : 0,
      maxPoints: 35,
      healthy: enabled,
      detail: enabled ? "Protection preference enabled" : "Enable background protection on your devices",
    },
    {
      id: "block_known",
      label: "Known Threat Blocking",
      points: blockPhishing ? 15 : 0,
      maxPoints: 15,
      healthy: blockPhishing,
      detail: blockPhishing ? "Blocking confirmed malicious hosts" : "Enable blocking for known phishing hosts",
    },
    {
      id: "warn_suspicious",
      label: "Suspicious Link Alerts",
      points: notifySuspicious ? 10 : 0,
      maxPoints: 10,
      healthy: notifySuspicious,
      detail: notifySuspicious ? "Notifications enabled for risky links" : "Turn on alerts for suspicious destinations",
    },
    {
      id: "devices",
      label: "Protected Devices",
      points: deviceCount > 0 ? 15 : 0,
      maxPoints: 15,
      healthy: deviceCount > 0,
      detail:
        deviceCount > 0
          ? `${deviceCount} device${deviceCount === 1 ? "" : "s"} registered`
          : "Register a mobile or browser device",
    },
    {
      id: "alerts",
      label: "Alert Triage",
      points: Math.max(0, 15 - unreadAlerts * 3),
      maxPoints: 15,
      healthy: unreadAlerts === 0,
      detail: unreadAlerts === 0 ? "All security alerts reviewed" : `${unreadAlerts} unread alert(s) pending review`,
    },
    {
      id: "exposure",
      label: "URL Hygiene",
      points: totalScans === 0 ? 10 : Math.max(4, Math.round(10 * (1 - Math.min(0.6, phishingCount / Math.max(1, totalScans))))),
      maxPoints: 10,
      healthy: phishingCount === 0 || (totalScans > 0 && phishingCount / totalScans < 0.25),
      detail:
        totalScans === 0
          ? "No malicious exposure recorded yet"
          : `${phishingCount} phishing detection(s) across ${totalScans} scan(s)`,
    },
  ];

  const score = Math.min(
    100,
    Math.max(
      0,
      factors.reduce((sum, f) => sum + f.points, 0)
    )
  );
  const label: SecurityPosture["label"] =
    score >= 80 ? "Strong" : score >= 55 ? "Moderate" : "Needs Attention";

  return { score, label, factors };
}
