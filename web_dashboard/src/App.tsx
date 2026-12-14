import React from "react";
import { Navigate, Route, Routes } from "react-router-dom";
import { Layout } from "./components/Layout";
import { ProtectedRoute } from "./components/ProtectedRoute";
import { AlertsPage } from "./pages/AlertsPage";
import { DevicesReportsPage } from "./pages/DevicesReportsPage";
import { HistoryPage } from "./pages/HistoryPage";
import { InspectorPage } from "./pages/InspectorPage";
import { LoginPage } from "./pages/LoginPage";
import { RegisterPage } from "./pages/RegisterPage";
import { ScannerPage } from "./pages/ScannerPage";
import { SettingsPage } from "./pages/SettingsPage";
import { UserOverviewPage } from "./pages/UserOverviewPage";
import { AdminAuditLogsPage } from "./pages/admin/AdminAuditLogsPage";
import { AdminDatasetsPage } from "./pages/admin/AdminDatasetsPage";
import { AdminFalsePositivesPage } from "./pages/admin/AdminFalsePositivesPage";
import { AdminModelsPage } from "./pages/admin/AdminModelsPage";
import { AdminOverviewPage } from "./pages/admin/AdminOverviewPage";
import { AdminThreatsPage } from "./pages/admin/AdminThreatsPage";
import { AdminUsersPage } from "./pages/admin/AdminUsersPage";

export const App: React.FC = () => {
  return (
    <Routes>
      <Route path="/login" element={<LoginPage />} />
      <Route path="/register" element={<RegisterPage />} />

      <Route element={<ProtectedRoute />}>
        <Route element={<Layout />}>
          <Route path="/" element={<UserOverviewPage />} />
          <Route path="/scan" element={<ScannerPage />} />
          <Route path="/inspector" element={<InspectorPage />} />
          <Route path="/history" element={<HistoryPage />} />
          <Route path="/alerts" element={<AlertsPage />} />
          <Route path="/devices" element={<DevicesReportsPage />} />
          <Route path="/settings" element={<SettingsPage />} />

          <Route element={<ProtectedRoute requireAdmin />}>
            <Route path="/admin" element={<AdminOverviewPage />} />
            <Route path="/admin/users" element={<AdminUsersPage />} />
            <Route path="/admin/threats" element={<AdminThreatsPage />} />
            <Route path="/admin/datasets" element={<AdminDatasetsPage />} />
            <Route path="/admin/models" element={<AdminModelsPage />} />
            <Route path="/admin/false-positives" element={<AdminFalsePositivesPage />} />
            <Route path="/admin/audit-logs" element={<AdminAuditLogsPage />} />
          </Route>
        </Route>
      </Route>

      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
};

export default App;
