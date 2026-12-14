import React, { useState } from "react";
import { NavLink, Outlet, useLocation, useNavigate } from "react-router-dom";
import {
  Activity,
  Bell,
  Cpu,
  Database,
  FileWarning,
  Globe,
  History,
  LayoutDashboard,
  LogOut,
  Menu,
  Moon,
  ScrollText,
  Search,
  Settings,
  ShieldAlert,
  Smartphone,
  Sun,
  Users,
  X,
} from "lucide-react";
import { useAuth } from "../context/AuthContext";
import { useLanguage } from "../context/LanguageContext";
import { useTheme } from "../context/ThemeContext";
import { Seal } from "./Seal";
import type { Language } from "../i18n/translations";

export const Layout: React.FC = () => {
  const { user, logout } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const { language, setLanguage, t } = useLanguage();
  const navigate = useNavigate();
  const location = useLocation();
  const [drawerOpen, setDrawerOpen] = useState(false);

  const isAdmin = user?.role === "admin";

  const handleLogout = async () => {
    await logout();
    navigate("/login");
  };

  const closeDrawer = () => setDrawerOpen(false);

  const userLinks = [
    { to: "/", label: t.navOverview, icon: <LayoutDashboard size={17} />, end: true },
    { to: "/scan", label: t.navScanner, icon: <Search size={17} /> },
    { to: "/inspector", label: "Deep & Email/SMS", icon: <Globe size={17} /> },
    { to: "/history", label: t.navHistory, icon: <History size={17} /> },
    { to: "/alerts", label: t.navAlerts, icon: <Bell size={17} /> },
    { to: "/devices", label: t.navDevices, icon: <Smartphone size={17} /> },
    { to: "/settings", label: t.navSettings, icon: <Settings size={17} /> },
  ];

  const adminLinks = [
    { to: "/admin", label: t.navAdminOverview, icon: <Activity size={17} />, end: true },
    { to: "/admin/users", label: t.navAdminUsers, icon: <Users size={17} /> },
    { to: "/admin/threats", label: t.navAdminThreats, icon: <ShieldAlert size={17} /> },
    { to: "/admin/datasets", label: t.navAdminDatasets, icon: <Database size={17} /> },
    { to: "/admin/models", label: t.navAdminModels, icon: <Cpu size={17} /> },
    { to: "/admin/false-positives", label: t.navAdminFalsePositives, icon: <FileWarning size={17} /> },
    { to: "/admin/audit-logs", label: t.navAdminAudit, icon: <ScrollText size={17} /> },
  ];

  const currentSection = [...userLinks, ...adminLinks].find((item) =>
    item.end ? location.pathname === item.to : location.pathname.startsWith(item.to)
  );

  return (
    <div className="shell">
      <div
        className={`drawer-backdrop ${drawerOpen ? "open" : ""}`}
        onClick={closeDrawer}
        aria-hidden="true"
      />

      <aside className={`sidebar ${drawerOpen ? "open" : ""}`} aria-label="Main navigation">
        <div className="sidebar-brand">
          <Seal size={38} />
          <div style={{ minWidth: 0, flex: 1 }}>
            <div className="brand-title">{t.appName}</div>
            <div className="brand-sub">Inspection console</div>
          </div>
          <button
            type="button"
            className="btn btn-sm menu-toggle"
            onClick={closeDrawer}
            aria-label="Close navigation menu"
          >
            <X size={16} />
          </button>
        </div>

        <div className="nav-section-label">{t.userConsole}</div>
        <nav className="nav-list">
          {userLinks.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              onClick={closeDrawer}
              className={({ isActive }) => `nav-link ${isActive ? "active" : ""}`}
            >
              <span className="nav-link-left">
                {item.icon}
                <span>{item.label}</span>
              </span>
            </NavLink>
          ))}
        </nav>

        {isAdmin && (
          <>
            <div className="nav-section-label">{t.adminConsole}</div>
            <nav className="nav-list">
              {adminLinks.map((item) => (
                <NavLink
                  key={item.to}
                  to={item.to}
                  end={item.end}
                  onClick={closeDrawer}
                  className={({ isActive }) => `nav-link ${isActive ? "active" : ""}`}
                >
                  <span className="nav-link-left">
                    {item.icon}
                    <span>{item.label}</span>
                  </span>
                </NavLink>
              ))}
            </nav>
          </>
        )}

        <div className="sidebar-footer">
          {user && (
            <div style={{ padding: "0 6px" }}>
              <div style={{ fontWeight: 600, fontSize: "0.88rem" }}>{user.full_name}</div>
              <div
                style={{
                  fontSize: "0.75rem",
                  color: "var(--text-secondary)",
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                }}
              >
                {user.email}
              </div>
              <div style={{ marginTop: 6 }}>
                <span className={`badge ${isAdmin ? "badge-warn" : "badge-accent"}`}>
                  Role: {user.role}
                </span>
              </div>
            </div>
          )}

          <button type="button" className="btn" onClick={handleLogout}>
            <LogOut size={15} /> {t.signOut}
          </button>
        </div>
      </aside>

      <div className="main-area">
        <header className="topbar">
          <div className="topbar-left">
            <button
              type="button"
              className="btn btn-sm menu-toggle"
              onClick={() => setDrawerOpen(true)}
              aria-label="Open navigation menu"
            >
              <Menu size={18} />
            </button>
            <span className="topbar-current">{currentSection?.label ?? t.welcomeBack}</span>
          </div>

          <div className="topbar-right">
            <select
              aria-label="Select display language"
              className="select"
              style={{ width: "auto", padding: "6px 10px", fontSize: "0.82rem" }}
              value={language}
              onChange={(e) => setLanguage(e.target.value as Language)}
            >
              <option value="en">English</option>
              <option value="ta">தமிழ்</option>
              <option value="tanglish">Tanglish</option>
            </select>

            <button
              type="button"
              className="btn btn-sm"
              onClick={toggleTheme}
              aria-label={theme === "dark" ? "Switch to light mode" : "Switch to dark mode"}
            >
              {theme === "dark" ? <Sun size={15} /> : <Moon size={15} />}
            </button>
          </div>
        </header>

        <main className="page-content">
          <Outlet />
        </main>
      </div>
    </div>
  );
};
