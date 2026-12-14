const VOICE_STORAGE_KEY = "pg_voice_alerts_enabled";

export function isVoiceAlertsEnabled(): boolean {
  try {
    return localStorage.getItem(VOICE_STORAGE_KEY) !== "false";
  } catch {
    return true;
  }
}

export function setVoiceAlertsEnabled(enabled: boolean): void {
  try {
    localStorage.setItem(VOICE_STORAGE_KEY, String(enabled));
  } catch {
    // ignore storage errors
  }
}

export function speakSecurityWarning(text: string | null | undefined, force = false): void {
  if (!text) return;
  if (!force && !isVoiceAlertsEnabled()) return;
  if (typeof window === "undefined" || !("speechSynthesis" in window)) return;

  try {
    window.speechSynthesis.cancel();
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.rate = 0.98;
    utterance.pitch = 1.0;
    window.speechSynthesis.speak(utterance);
  } catch {
    // Ignore browser speech synthesis failures cleanly
  }
}
