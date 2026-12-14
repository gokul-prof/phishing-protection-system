export type Language = "en" | "ta" | "tanglish";

export interface TranslationPack {
  appName: string;
  userConsole: string;
  adminConsole: string;
  navOverview: string;
  navScanner: string;
  navHistory: string;
  navAlerts: string;
  navDevices: string;
  navSettings: string;
  navAdminOverview: string;
  navAdminUsers: string;
  navAdminThreats: string;
  navAdminDatasets: string;
  navAdminModels: string;
  navAdminFalsePositives: string;
  navAdminAudit: string;
  signOut: string;
  welcomeBack: string;
  protectionActive: string;
  protectionPaused: string;
  enableProtection: string;
  disableProtection: string;
  securityPostureTitle: string;
  securityPostureDisclaimer: string;
  mlScoreDisclaimer: string;
  quickCheckTitle: string;
  checkUrlButton: string;
  checking: string;
  recentAlertsTitle: string;
  threatStatsTitle: string;
  platformLimitationsNote: string;
}

export const TRANSLATIONS: Record<Language, TranslationPack> = {
  en: {
    appName: "PhishGuard AI",
    userConsole: "User Security",
    adminConsole: "Admin Console",
    navOverview: "Overview",
    navScanner: "URL Scanner",
    navHistory: "Scan History",
    navAlerts: "Security Alerts",
    navDevices: "Devices & Reports",
    navSettings: "Settings",
    navAdminOverview: "Admin Overview",
    navAdminUsers: "Users",
    navAdminThreats: "Threat Database",
    navAdminDatasets: "Datasets & EDA",
    navAdminModels: "Model Versions",
    navAdminFalsePositives: "False Positives",
    navAdminAudit: "Audit Logs",
    signOut: "Sign out",
    welcomeBack: "Security Command Center",
    protectionActive: "Background Protection Enabled",
    protectionPaused: "Background Protection Paused",
    enableProtection: "Enable Protection",
    disableProtection: "Pause Protection",
    securityPostureTitle: "Account Security Score",
    securityPostureDisclaimer:
      "Reflects account configuration, registered devices, and alert triage — not a guarantee any individual site is safe.",
    mlScoreDisclaimer:
      "Probability is estimated from URL patterns and threat feeds only. Never treat a risk score as an absolute guarantee.",
    quickCheckTitle: "Quick URL Threat Check",
    checkUrlButton: "Analyze URL",
    checking: "Analyzing...",
    recentAlertsTitle: "Recent Security Alerts",
    threatStatsTitle: "Threat & Scan Statistics",
    platformLimitationsNote:
      "Android VPNService inspects DNS/domains without HTTPS MITM. iOS protects Safari via Web Extensions & Content Blocker APIs.",
  },
  ta: {
    appName: "PhishGuard AI",
    userConsole: "பயனர் பாதுகாப்பு",
    adminConsole: "நிர்வாகப் பலகை",
    navOverview: "மேலோட்டம்",
    navScanner: "URL சோதனை",
    navHistory: "சோதனை வரலாறு",
    navAlerts: "எச்சரிக்கைகள்",
    navDevices: "சாதனங்கள் & அறிக்கை",
    navSettings: "அமைப்புகள்",
    navAdminOverview: "நிர்வாக மேலோட்டம்",
    navAdminUsers: "பயனர்கள்",
    navAdminThreats: "அச்சுறுத்தல் தளம்",
    navAdminDatasets: "தரவுத்தொகுப்பு & EDA",
    navAdminModels: "மாடல் பதிப்புகள்",
    navAdminFalsePositives: "தவறான புகார்கள்",
    navAdminAudit: "தணிக்கை பதிவுகள்",
    signOut: "வெளியேறு",
    welcomeBack: "பாதுகாப்பு கட்டுப்பாட்டு மையம்",
    protectionActive: "பின்னணி பாதுகாப்பு இயக்கத்தில் உள்ளது",
    protectionPaused: "பின்னணி பாதுகாப்பு நிறுத்தப்பட்டுள்ளது",
    enableProtection: "பாதுகாப்பை இயக்கு",
    disableProtection: "பாதுகாப்பை நிறுத்து",
    securityPostureTitle: "கணக்கு பாதுகாப்பு மதிப்பெண்",
    securityPostureDisclaimer:
      "இது உங்கள் பாதுகாப்பு அமைப்புகள் மற்றும் சாதன நிலையை மட்டுமே காட்டுகிறது; எந்த தளமும் 100% பாதுகாப்பானது என்பதற்கான உத்தரவாதம் அல்ல.",
    mlScoreDisclaimer:
      "இந்த மதிப்பெண் URL அமைப்பு அடிப்படையிலான மதிப்பீடு மட்டுமே. முழுமையான பாதுகாப்பு உத்தரவாதம் அல்ல.",
    quickCheckTitle: "விரைவு URL சோதனை",
    checkUrlButton: "சரிபார்",
    checking: "சோதிக்கிறது...",
    recentAlertsTitle: "சமீபத்திய பாதுகாப்பு எச்சரிக்கைகள்",
    threatStatsTitle: "சோதனை புள்ளிவிவரங்கள்",
    platformLimitationsNote:
      "Android VPNService HTTPS உள்ளடக்கத்தை உடைக்காமல் DNS/domain அளவில் பாதுகாக்கிறது. iOS Safari-ல் Web Extension மூலம் பாதுகாக்கிறது.",
  },
  tanglish: {
    appName: "PhishGuard AI",
    userConsole: "User Security",
    adminConsole: "Admin Panel",
    navOverview: "Overview",
    navScanner: "URL Check",
    navHistory: "Scan History",
    navAlerts: "Alerts",
    navDevices: "Devices & PDF",
    navSettings: "Settings",
    navAdminOverview: "Admin Overview",
    navAdminUsers: "Users Management",
    navAdminThreats: "Threat List",
    navAdminDatasets: "Datasets & EDA",
    navAdminModels: "ML Models",
    navAdminFalsePositives: "FP Review",
    navAdminAudit: "Audit Logs",
    signOut: "Logout",
    welcomeBack: "Ungal Security Dashboard",
    protectionActive: "Background Protection On-la irukku",
    protectionPaused: "Background Protection Off-la irukku",
    enableProtection: "Protection On Pannu",
    disableProtection: "Protection Pause Pannu",
    securityPostureTitle: "Ungal Security Score",
    securityPostureDisclaimer:
      "Idhu account protection settings & alerts-a base pannina score — endha site-um 100% safe nu guarantee illa.",
    mlScoreDisclaimer:
      "Model score URL pattern mattum paathu sollura estimate dhaan, full safety guarantee illa.",
    quickCheckTitle: "Udane Link Check Pannunga",
    checkUrlButton: "Check Link",
    checking: "Check aagudhu...",
    recentAlertsTitle: "Pudhu Security Alerts",
    threatStatsTitle: "Scan & Threat Counts",
    platformLimitationsNote:
      "Android-la VPNService DNS/domain level-la protect pannum (HTTPS decrypt pannaadhu). iOS-la Safari Extension moolama protect pannum.",
  },
};
