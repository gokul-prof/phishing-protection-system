import React, { createContext, useCallback, useContext, useEffect, useRef, useState } from "react";
import { api, configureApiClient } from "../api/client";
import type { User } from "../types/api";

const TOKEN_STORAGE_KEY = "pg_auth_token";

interface AuthContextValue {
  token: string | null;
  user: User | null;
  loading: boolean;
  login: (email: string, password: string) => Promise<User>;
  register: (email: string, fullName: string, password: string) => Promise<User>;
  logout: () => Promise<void>;
  refreshProfile: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [token, setToken] = useState<string | null>(() => {
    try {
      return localStorage.getItem(TOKEN_STORAGE_KEY);
    } catch {
      return null;
    }
  });
  const tokenRef = useRef<string | null>(token);
  tokenRef.current = token;

  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState<boolean>(Boolean(token));

  const clearSession = useCallback(() => {
    tokenRef.current = null;
    setToken(null);
    setUser(null);
    try {
      localStorage.removeItem(TOKEN_STORAGE_KEY);
    } catch {
      // ignore storage failure
    }
  }, []);

  useEffect(() => {
    configureApiClient(() => tokenRef.current, clearSession);
  }, [clearSession]);

  const refreshProfile = useCallback(async () => {
    if (!tokenRef.current) {
      setUser(null);
      setLoading(false);
      return;
    }
    setLoading(true);
    try {
      const profile = await api.getProfile();
      setUser(profile);
    } catch {
      clearSession();
    } finally {
      setLoading(false);
    }
  }, [clearSession]);

  useEffect(() => {
    if (token) {
      void refreshProfile();
    } else {
      setLoading(false);
    }
  }, [token, refreshProfile]);

  const login = useCallback(async (email: string, password: string): Promise<User> => {
    const res = await api.login(email, password);
    tokenRef.current = res.access_token;
    setToken(res.access_token);
    try {
      localStorage.setItem(TOKEN_STORAGE_KEY, res.access_token);
    } catch {
      // ignore storage failure
    }
    const profile = await api.getProfile();
    setUser(profile);
    return profile;
  }, []);

  const register = useCallback(
    async (email: string, fullName: string, password: string): Promise<User> => {
      return await api.register(email, fullName, password);
    },
    []
  );

  const logout = useCallback(async () => {
    try {
      if (tokenRef.current) {
        await api.logout();
      }
    } catch {
      // Ignore network/revoked error during logout
    } finally {
      clearSession();
    }
  }, [clearSession]);

  return (
    <AuthContext.Provider
      value={{
        token,
        user,
        loading,
        login,
        register,
        logout,
        refreshProfile,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
};

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) {
    throw new Error("useAuth must be used inside AuthProvider");
  }
  return ctx;
}
