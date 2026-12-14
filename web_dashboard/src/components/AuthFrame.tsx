import React from "react";
import { Seal } from "./Seal";

interface AuthFrameProps {
  title: string;
  subtitle: string;
  children: React.ReactNode;
  footer: React.ReactNode;
}

/**
 * Shared chrome for sign-in and registration: the credential column on paper,
 * and one inspected specimen on the right. The specimen is labelled so nobody
 * mistakes the example verdict for their own result.
 */
export const AuthFrame: React.FC<AuthFrameProps> = ({ title, subtitle, children, footer }) => (
  <div className="auth-page">
    <div className="auth-pane">
      <div className="auth-brand">
        <Seal size={40} />
        <div>
          <div className="auth-wordmark">PhishGuard</div>
          <div className="brand-sub">Inspection console</div>
        </div>
      </div>

      <div>
        <h1 className="auth-heading">{title}</h1>
        <p className="auth-sub">{subtitle}</p>
      </div>

      {children}

      <div className="auth-foot">{footer}</div>
    </div>

    <aside className="specimen" aria-label="Sample inspection result">
      <span className="specimen-id">Specimen 0417</span>

      <p className="specimen-url">
        hxxps://paypa<mark className="glyph-tell">1</mark>-secure.app/session/verify
      </p>

      <p className="specimen-note">
        The last character of the host is a digit one, not a lowercase L. The domain behind it
        registered nine days ago, and the page asks for a one-time code.
      </p>

      <span className="stamp">Phishing</span>

      <p className="specimen-note specimen-caption">
        PhishGuard reads the address, the message and the page itself. This is what a verdict
        looks like.
      </p>
    </aside>
  </div>
);
