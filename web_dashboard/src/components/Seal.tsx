import React from "react";

/**
 * Brand seal, drawn as a security-print mark: two rings and a check on a shield.
 * Inherits `color` so it can sit on paper or on the inked rail.
 */
export const Seal: React.FC<{ size?: number }> = ({ size = 38 }) => (
  <svg
    className="seal"
    width={size}
    height={size}
    viewBox="0 0 40 40"
    role="img"
    aria-label="PhishGuard"
    focusable="false"
  >
    <circle cx="20" cy="20" r="18.6" fill="none" stroke="currentColor" strokeWidth="1" />
    <circle
      cx="20"
      cy="20"
      r="14.1"
      fill="none"
      stroke="currentColor"
      strokeWidth="0.7"
      strokeDasharray="1.4 2.2"
    />
    <path
      d="M20 8.4 27 11.8v7.4c0 4.4-2.9 7.8-7 9.3-4.1-1.5-7-4.9-7-9.3v-7.4Z"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.3"
      strokeLinejoin="round"
    />
    <path
      d="m16.5 19.4 2.4 2.4 4.7-5"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.6"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);
