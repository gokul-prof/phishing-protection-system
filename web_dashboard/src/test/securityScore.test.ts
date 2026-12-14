import { describe, expect, it } from "vitest";
import { calculateSecurityPosture } from "../utils/securityScore";
import type { MyStats, ProtectionStatus } from "../types/api";

const enabledProtection: ProtectionStatus = {
  enabled: true,
  block_phishing: true,
  notify_suspicious: true,
  updated_at: "2026-12-13T00:00:00Z",
  device_count: 1,
  note: "Protection preference note",
};

const cleanStats: MyStats = {
  total_scans: 5,
  scans_by_verdict: { legitimate: 5, suspicious: 0, phishing: 0 },
  scans_last_7_days: 5,
  unread_alerts: 0,
};

describe("calculateSecurityPosture", () => {
  it("scores 100/Strong when protection, blocking, device, and alert hygiene are healthy", () => {
    const posture = calculateSecurityPosture(enabledProtection, cleanStats, 1);
    expect(posture.score).toBe(100);
    expect(posture.label).toBe("Strong");
  });

  it("drops score clearly when protection is paused, zero devices, and unread alerts exist", () => {
    const posture = calculateSecurityPosture(
      { ...enabledProtection, enabled: false, block_phishing: false },
      { ...cleanStats, unread_alerts: 4, scans_by_verdict: { legitimate: 2, suspicious: 0, phishing: 3 } },
      0
    );
    expect(posture.score).toBeLessThan(35);
    expect(posture.label).toBe("Needs Attention");
  });
});
