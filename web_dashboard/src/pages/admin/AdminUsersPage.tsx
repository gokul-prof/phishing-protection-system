import React, { useCallback, useEffect, useState } from "react";
import { Search } from "lucide-react";
import { api, ApiError } from "../../api/client";
import { StatusBadge } from "../../components/Badge";
import { Pagination } from "../../components/Pagination";
import { useAuth } from "../../context/AuthContext";
import type { AdminUserItem, Role } from "../../types/api";
import { formatDateTime } from "../../utils/format";

export const AdminUsersPage: React.FC = () => {
  const { user: currentUser } = useAuth();

  const [items, setItems] = useState<AdminUserItem[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const pageSize = 15;
  const [searchInput, setSearchInput] = useState("");
  const [q, setQ] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const loadUsers = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.listAdminUsers({ page, page_size: pageSize, q });
      setItems(res.items);
      setTotal(res.total);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load users");
    } finally {
      setLoading(false);
    }
  }, [page, q]);

  useEffect(() => {
    void loadUsers();
  }, [loadUsers]);

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    setQ(searchInput.trim());
  };

  const handleUpdate = async (target: AdminUserItem, patch: { is_active?: boolean; role?: Role }) => {
    setError(null);
    setNotice(null);
    try {
      const updated = await api.updateAdminUser(target.id, patch);
      setItems((prev) => prev.map((u) => (u.id === updated.id ? updated : u)));
      setNotice(`Updated account ${updated.email}`);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to update user");
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>User Management</h1>
          <p>Search registered accounts, update active status, and assign role permissions.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}
      {notice && <div className="notice notice-safe">{notice}</div>}

      <div className="card">
        <form onSubmit={handleSearch} className="toolbar">
          <input
            type="text"
            className="input toolbar-grow"
            placeholder="Search by email..."
            value={searchInput}
            onChange={(e) => setSearchInput(e.target.value)}
            aria-label="Search users by email"
          />
          <button type="submit" className="btn btn-primary">
            <Search size={15} /> Search
          </button>
        </form>

        {loading ? (
          <div className="empty-state">Loading users...</div>
        ) : items.length === 0 ? (
          <div className="empty-state">No users matched that search.</div>
        ) : (
          <>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>ID</th>
                    <th>Name & Email</th>
                    <th>Role</th>
                    <th>Status</th>
                    <th>Created</th>
                    <th>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map((u) => {
                    const isSelf = currentUser?.id === u.id;
                    return (
                      <tr key={u.id}>
                        <td className="mono">#{u.id}</td>
                        <td>
                          <div style={{ fontWeight: 600 }}>
                            {u.full_name} {isSelf && <span className="badge badge-accent">You</span>}
                          </div>
                          <div className="mono" style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                            {u.email}
                          </div>
                        </td>
                        <td>
                          <StatusBadge status={u.role} />
                        </td>
                        <td>
                          <StatusBadge status={u.is_active ? "active" : "disabled"} />
                        </td>
                        <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                          {formatDateTime(u.created_at)}
                        </td>
                        <td>
                          <div className="row-actions">
                            <button
                              type="button"
                              className={`btn btn-sm ${u.is_active ? "btn-danger" : "btn-safe"}`}
                              disabled={isSelf && u.is_active}
                              onClick={() => void handleUpdate(u, { is_active: !u.is_active })}
                            >
                              {u.is_active ? "Disable" : "Activate"}
                            </button>
                            <button
                              type="button"
                              className="btn btn-sm"
                              disabled={isSelf && u.role === "admin"}
                              onClick={() =>
                                void handleUpdate(u, { role: u.role === "admin" ? "user" : "admin" })
                              }
                            >
                              {u.role === "admin" ? "Make User" : "Make Admin"}
                            </button>
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
            <Pagination page={page} pageSize={pageSize} total={total} onPageChange={setPage} />
          </>
        )}
      </div>
    </>
  );
};
