import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { describe, expect, it, vi } from "vitest";
import App from "../App";
import { AuthProvider } from "../context/AuthContext";
import { LanguageProvider } from "../context/LanguageContext";
import { ThemeProvider } from "../context/ThemeContext";

function mockApiFetch(role: "user" | "admin") {
  const fetchMock = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = typeof input === "string" ? input : input.toString();
    const method = (init?.method || "GET").toUpperCase();

    const json = (data: unknown, status = 200) =>
      new Response(JSON.stringify(data), {
        status,
        headers: { "Content-Type": "application/json" },
      });

    if (url.endsWith("/api/auth/profile")) {
      return json({
        id: role === "admin" ? 1 : 2,
        email: role === "admin" ? "admin@test.local" : "user@test.local",
        full_name: role === "admin" ? "Admin User" : "Standard User",
        role,
        created_at: "2026-12-13T00:00:00Z",
      });
    }

    if (url.endsWith("/api/stats/me")) {
      return json({
        total_scans: 12,
        scans_by_verdict: { legitimate: 9, suspicious: 2, phishing: 1 },
        scans_last_7_days: 6,
        unread_alerts: 1,
      });
    }

    if (url.includes("/api/stats/me/daily")) {
      return json([
        { stat_date: "2026-12-12", legitimate: 4, suspicious: 1, phishing: 0 },
        { stat_date: "2026-12-13", legitimate: 5, suspicious: 1, phishing: 1 },
      ]);
    }

    if (url.endsWith("/api/protection/status")) {
      return json({
        enabled: false,
        block_phishing: true,
        notify_suspicious: true,
        updated_at: "2026-12-13T00:00:00Z",
        device_count: 1,
        note: "Protection preference synced to mobile and browser clients.",
      });
    }

    if (url.endsWith("/api/protection/enable") && method === "POST") {
      return json({
        enabled: true,
        block_phishing: true,
        notify_suspicious: true,
        updated_at: "2026-12-13T01:00:00Z",
        device_count: 1,
        note: "Protection preference synced to mobile and browser clients.",
      });
    }

    if (url.includes("/api/alerts")) {
      return json({
        items: [
          {
            id: 10,
            scan_id: "0123456789abcdef0123456789abcdef",
            severity: "high",
            title: "Phishing link flagged",
            message: "evil-login.xyz matched suspicious domain rules",
            is_read: false,
            created_at: "2026-12-13T00:00:00Z",
          },
        ],
        total: 1,
        page: 1,
        page_size: 5,
      });
    }

    if (url.endsWith("/api/devices")) {
      return json([
        {
          device_id: "dev-1",
          name: "Pixel Phone",
          platform: "android",
          app_version: "1.0.0",
          registered_at: "2026-12-13T00:00:00Z",
          last_seen_at: "2026-12-13T00:10:00Z",
        },
      ]);
    }

    if (url.endsWith("/api/admin/statistics")) {
      return json({
        total_users: 42,
        active_users: 40,
        total_devices: 19,
        total_scans: 512,
        scans_by_verdict: { legitimate: 430, suspicious: 32, phishing: 50 },
        scans_last_24h: 28,
        total_alerts: 65,
        unread_alerts: 4,
      });
    }

    if (url.includes("/api/admin/statistics/daily")) {
      return json([
        { stat_date: "2026-12-12", legitimate: 100, suspicious: 5, phishing: 9 },
        { stat_date: "2026-12-13", legitimate: 120, suspicious: 4, phishing: 11 },
      ]);
    }

    if (url.includes("/api/admin/threats")) {
      return json({
        items: [
          {
            host: "paypal-verify-login.xyz",
            source: "model_detection",
            status: "active",
            detections: 14,
            confidence: 0.94,
            first_seen_at: "2026-12-12T00:00:00Z",
            last_seen_at: "2026-12-13T00:00:00Z",
          },
        ],
        total: 1,
        page: 1,
        page_size: 6,
      });
    }

    if (url.endsWith("/api/analyze/message") && method === "POST") {
      return json({
        channel: "sms",
        extracted_urls_count: 1,
        overall_verdict: "phishing",
        emergency_alert: true,
        social_engineering_cues: ["Requests OTP / verification code"],
        links: [
          {
            url: "http://kyc-verify-login.xyz/otp",
            host: "kyc-verify-login.xyz",
            verdict: "phishing",
            risk_score: 0.95,
            reason: "ML model",
            scan_id: "0123456789abcdef0123456789abcdef",
            is_duplicate: false,
            error: null,
          },
        ],
        safety_explanation: "Detected dangerous phishing link inside SMS message.",
        multilingual_summary: {
          en: "Detected dangerous phishing link inside SMS message.",
          ta: "அபாயம்: மோசடி இணைப்பு உள்ளது.",
          tanglish: "ABAYAM: Phishing link irukku!",
        },
        voice_alert_text: "Emergency warning! Phishing link detected.",
      });
    }

    return json({ detail: `Unhandled route: ${url}` }, 404);
  });

  vi.stubGlobal("fetch", fetchMock);
  return fetchMock;
}

function renderWithApp(initialPath: string) {
  localStorage.setItem("pg_auth_token", "test-jwt-token");
  return render(
    <MemoryRouter initialEntries={[initialPath]}>
      <ThemeProvider>
        <LanguageProvider>
          <AuthProvider>
            <App />
          </AuthProvider>
        </LanguageProvider>
      </ThemeProvider>
    </MemoryRouter>
  );
}

describe("Web Dashboard RBAC and Flows", () => {
  it("hides admin routes and redirects normal users away from /admin", async () => {
    const fetchMock = mockApiFetch("user");
    renderWithApp("/admin/users");

    await waitFor(() => {
      expect(screen.getByText("Account Security Score")).toBeInTheDocument();
    });

    expect(screen.queryByText("Admin Overview")).not.toBeInTheDocument();
    expect(fetchMock.mock.calls.some(([u]) => String(u).includes("/api/admin"))).toBe(false);
  });

  it("allows enabling background protection and switching language", async () => {
    mockApiFetch("user");
    const user = userEvent.setup();
    renderWithApp("/");

    await waitFor(() => {
      expect(screen.getByText("Background Protection Paused")).toBeInTheDocument();
    });

    await user.click(screen.getByRole("button", { name: /Enable Protection/i }));
    await waitFor(() => {
      expect(screen.getByText("Background Protection Enabled")).toBeInTheDocument();
    });

    await user.selectOptions(screen.getByLabelText("Select display language"), "tanglish");
    expect(screen.getByText("Ungal Security Score")).toBeInTheDocument();
  });

  it("renders Admin Overview telemetry and recent threats for admin accounts", async () => {
    mockApiFetch("admin");
    renderWithApp("/admin");

    await waitFor(() => {
      expect(screen.getByText("Admin Console Overview")).toBeInTheDocument();
    });

    expect(screen.getByText("42")).toBeInTheDocument();
    expect(screen.getByText("19")).toBeInTheDocument();
    expect(screen.getByText("50")).toBeInTheDocument();
    expect(screen.getByText("430")).toBeInTheDocument();
    expect(screen.getByText("paypal-verify-login.xyz")).toBeInTheDocument();
  });

  it("scans Email/SMS message links and displays emergency warning & cues", async () => {
    mockApiFetch("user");
    const user = userEvent.setup();
    renderWithApp("/inspector");

    await waitFor(() => {
      expect(screen.getByText("Email & SMS Link Checker")).toBeInTheDocument();
    });

    await user.type(
      screen.getByLabelText("Message content"),
      "Urgent verify OTP at http://kyc-verify-login.xyz/otp"
    );
    await user.click(screen.getByRole("button", { name: /Scan Message Links/i }));

    await waitFor(() => {
      expect(screen.getByText(/EMERGENCY: Phishing link detected inside SMS message/i)).toBeInTheDocument();
    });
    expect(screen.getByText("Requests OTP / verification code")).toBeInTheDocument();
    expect(screen.getByText("kyc-verify-login.xyz")).toBeInTheDocument();
  });
});
