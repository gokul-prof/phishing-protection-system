enum AppLanguage { english, tamil, tanglish }

extension AppLanguageLabel on AppLanguage {
  String get label => switch (this) {
        AppLanguage.english => 'English',
        AppLanguage.tamil => 'தமிழ்',
        AppLanguage.tanglish => 'Tanglish',
      };
}

/// Ellaa user-facing text inga thaan. Ovvoru text-kum 3 languages: (English, Tamil, Tanglish).
/// Wording maatha venum na idha mattum edit pannunga.
class AppStrings {
  AppStrings(this.lang);

  final AppLanguage lang;

  /// Widget-a thavira code-la (ApiClient, controllers) use panna.
  static AppStrings current = AppStrings(AppLanguage.english);

  String _t(String en, String ta, String tg) => switch (lang) {
        AppLanguage.english => en,
        AppLanguage.tamil => ta,
        AppLanguage.tanglish => tg,
      };

  // ---------- Common ----------
  String get appName => _t('Phishing Protection', 'ஃபிஷிங் பாதுகாப்பு', 'Phishing Protection');
  String get tagline => _t('Browse safely', 'பாதுகாப்பாக உலாவுங்கள்', 'Paadhukaapaa browse pannunga');
  String get cancel => _t('Cancel', 'ரத்து செய்', 'Cancel');
  String get delete => _t('Delete', 'நீக்கு', 'Delete');
  String get remove => _t('Remove', 'நீக்கு', 'Remove');
  String get close => _t('Close', 'மூடு', 'Close');
  String get tryAgain => _t('Try again', 'மீண்டும் முயற்சி', 'Thirumba try pannunga');
  String get retry => _t('Retry', 'மீண்டும்', 'Retry');
  String get logOut => _t('Log out', 'வெளியேறு', 'Log out');

  // ---------- Navigation ----------
  String get navHome => _t('Home', 'முகப்பு', 'Home');
  String get navScan => _t('Scan', 'ஸ்கேன்', 'Scan');
  String get navHistory => _t('History', 'வரலாறு', 'History');
  String get navAlerts => _t('Alerts', 'எச்சரிக்கைகள்', 'Alerts');
  String get navSettings => _t('Settings', 'அமைப்புகள்', 'Settings');

  // ---------- Login / Register ----------
  String get welcomeBack => _t('Welcome back', 'மீண்டும் வருக', 'Welcome back');
  String get loginSubtitle =>
      _t('Log in to your account', 'உங்கள் கணக்கில் உள்நுழையுங்கள்', 'Ungal account-la login pannunga');
  String get email => _t('Email', 'மின்னஞ்சல்', 'Email');
  String get password => _t('Password', 'கடவுச்சொல்', 'Password');
  String get enterEmail => _t('Enter your email', 'மின்னஞ்சலை உள்ளிடுங்கள்', 'Email-a type pannunga');
  String get validEmail =>
      _t('Enter a valid email', 'சரியான மின்னஞ்சலை உள்ளிடுங்கள்', 'Sariyaana email podunga');
  String get enterPassword =>
      _t('Enter your password', 'கடவுச்சொல்லை உள்ளிடுங்கள்', 'Password-a type pannunga');
  String get logIn => _t('Log in', 'உள்நுழை', 'Log in');
  String get noAccountRegister => _t(
        "Don't have an account? Register",
        'கணக்கு இல்லையா? பதிவு செய்யுங்கள்',
        'Account illaya? Register pannunga',
      );
  String get createAccount => _t('Create account', 'கணக்கை உருவாக்கு', 'Account create pannunga');
  String get fullName => _t('Full name', 'முழு பெயர்', 'Full name');
  String get enterName => _t('Enter your name', 'பெயரை உள்ளிடுங்கள்', 'Peyar-a type pannunga');
  String get nameTooLong =>
      _t('Name is too long', 'பெயர் மிக நீளமாக உள்ளது', 'Peyar romba neelama irukku');
  String get passwordHelper => _t(
        'At least 8 characters, with letters and numbers',
        'குறைந்தது 8 எழுத்துகள், எழுத்துகளும் எண்களும் இருக்க வேண்டும்',
        'Kurainthadhu 8 characters, letters-um numbers-um irukkanum',
      );
  String get pwMin => _t('At least 8 characters', 'குறைந்தது 8 எழுத்துகள்', 'Kurainthadhu 8 characters');
  String get pwMax => _t('At most 72 characters', 'அதிகபட்சம் 72 எழுத்துகள்', 'Adhigapatcham 72 characters');
  String get pwMix => _t(
        'Use both letters and numbers',
        'எழுத்துகளும் எண்களும் பயன்படுத்துங்கள்',
        "Letters-um numbers-um use pannunga",
      );
  String get confirmPassword =>
      _t('Confirm password', 'கடவுச்சொல்லை உறுதிப்படுத்து', 'Password confirm pannunga');
  String get pwMismatch =>
      _t('Passwords do not match', 'கடவுச்சொற்கள் பொருந்தவில்லை', 'Passwords match aagala');

  // ---------- Home ----------
  String helloUser(String name) => _t('Hello, $name', 'வணக்கம், $name', 'Vanakkam, $name');
  String get protectionPreference =>
      _t('Protection preference', 'பாதுகாப்பு விருப்பம்', 'Protection preference');
  String get prefOn => _t('Preference: ON', 'விருப்பம்: இயக்கத்தில்', 'Preference: ON');
  String get prefOff => _t('Preference: OFF', 'விருப்பம்: நிறுத்தம்', 'Preference: OFF');
  String get protectionNote => _t(
        'This saves your choice on your account. Automatic protection on this phone is not active yet. It will be added in a later update.',
        'இது உங்கள் தேர்வை கணக்கில் சேமிக்கிறது. இந்த போனில் தானியங்கி பாதுகாப்பு இன்னும் செயல்படவில்லை. அது பிந்தைய புதுப்பிப்பில் சேர்க்கப்படும்.',
        'Idhu ungal choice-a account-la save pannum. Indha phone-la automatic protection innum active illa. Adhu apram update-la serkkappadum.',
      );
  String devicesOnAccount(int n) => _t(
        'Devices on your account: $n',
        'உங்கள் கணக்கில் உள்ள சாதனங்கள்: $n',
        'Ungal account-la irukkura devices: $n',
      );
  String get yourActivity => _t('Your activity', 'உங்கள் செயல்பாடு', 'Ungal activity');
  String get linksChecked => _t('Links checked', 'சோதித்த இணைப்புகள்', 'Check panna links');
  String get dangerous => _t('Dangerous', 'ஆபத்தானது', 'Aabathaanadhu');
  String get suspicious => _t('Suspicious', 'சந்தேகத்திற்குரியது', 'Sandhegamaanadhu');
  String get safe => _t('Safe', 'பாதுகாப்பானது', 'Paadhukaappaanadhu');
  String get last7Days => _t('Last 7 days', 'கடந்த 7 நாட்கள்', 'Kadandha 7 naal');
  String get unreadAlerts => _t('Unread alerts', 'படிக்காத எச்சரிக்கைகள்', 'Padikkaadha alerts');

  // ---------- Scan ----------
  String get scanTitle => _t('Scan a link', 'இணைப்பை ஸ்கேன் செய்', 'Link-a scan pannunga');
  String get scanIntro => _t(
        'Paste a link you received by SMS, email or chat, or scan a QR code, before you open it.',
        'SMS, மின்னஞ்சல் அல்லது சாட்டில் வந்த இணைப்பை திறப்பதற்கு முன் ஒட்டுங்கள் அல்லது QR குறியீட்டை ஸ்கேன் செய்யுங்கள்.',
        'SMS, email, chat-la vandha link-a open pannaadhu munnaadi paste pannunga, illa QR code scan pannunga.',
      );
  String get linkLabel => _t('Link (URL)', 'இணைப்பு (URL)', 'Link (URL)');
  String get enterLink => _t(
        'Enter or paste a link',
        'இணைப்பை உள்ளிடவும் அல்லது ஒட்டவும்',
        'Link-a type pannunga illa paste pannunga',
      );
  String get linkLength =>
      _t('Link length is not valid', 'இணைப்பின் நீளம் சரியில்லை', 'Link length sariyillai');
  String get noSpaces => _t(
        'A link cannot contain spaces',
        'இணைப்பில் இடைவெளி இருக்கக்கூடாது',
        'Link-la space irukka koodadhu',
      );
  String get paste => _t('Paste', 'ஒட்டு', 'Paste');
  String get checkLink => _t('Check link', 'இணைப்பைச் சோதி', 'Link-a check pannunga');
  String get checking => _t('Checking...', 'சோதிக்கிறது...', 'Check aaguthu...');
  String get scanQr => _t('Scan QR code', 'QR குறியீட்டை ஸ்கேன் செய்', 'QR code scan pannunga');
  String get invalidLink => _t(
        'Please enter a valid link, for example https://example.com',
        'சரியான இணைப்பை உள்ளிடுங்கள், உதாரணம்: https://example.com',
        'Sariyaana link podunga, example: https://example.com',
      );
  String get reportSent => _t(
        'Thanks! Your report was sent for review.',
        'நன்றி! உங்கள் புகார் மதிப்பாய்வுக்கு அனுப்பப்பட்டது.',
        'Nandri! Ungal report review-ku anuppappattadhu.',
      );
  String get reportTitle =>
      _t('Report as safe', 'பாதுகாப்பானது என புகார் செய்', 'Safe-nu report pannunga');
  String get reportBody => _t(
        'Our team will review this website. Only report sites you are sure are safe.',
        'எங்கள் குழு இந்த இணையதளத்தை மதிப்பாய்வு செய்யும். நீங்கள் உறுதியாக பாதுகாப்பானது என நம்பும் தளங்களை மட்டும் புகார் செய்யுங்கள்.',
        'Engal team indha website-a review pannum. Neenga confident-aa safe nu nambura sites-a mattum report pannunga.',
      );
  String get commentOptional =>
      _t('Comment (optional)', 'கருத்து (விருப்பம்)', 'Comment (optional)');
  String get sendReport => _t('Send report', 'புகார் அனுப்பு', 'Report anuppunga');
  String get qrPayment => _t(
        'This is a payment (UPI) QR code, not a web link. Check the payee name carefully before you pay.',
        'இது கட்டண (UPI) QR குறியீடு, இணைய இணைப்பு அல்ல. பணம் செலுத்தும் முன் பெறுநர் பெயரை கவனமாக சரிபார்க்கவும்.',
        'Idhu payment (UPI) QR code, web link illa. Pay pannum munnaadi payee peyar-a nalla check pannunga.',
      );
  String get qrNotLink => _t(
        'This QR code does not contain a web link.',
        'இந்த QR குறியீட்டில் இணைய இணைப்பு இல்லை.',
        'Indha QR code-la web link illa.',
      );
  String get flashlight => _t('Flashlight', 'டார்ச்', 'Flashlight');
  String get qrHint => _t(
        'Point the camera at a QR code. The link will not be opened, it will only be checked.',
        'கேமராவை QR குறியீட்டை நோக்கி வைக்கவும். இணைப்பு திறக்கப்படாது, சோதிக்கப்படும் மட்டுமே.',
        'Camera-va QR code-ku munnaadi vainga. Link open aagaadhu, check mattum aagum.',
      );

  // ---------- Verdict card ----------
  String get verdictPhishingTitle => _t(
        'Dangerous: possible phishing',
        'ஆபத்து: ஃபிஷிங் ஆக இருக்கலாம்',
        'Aabathu: phishing-aa irukkalaam',
      );
  String get advicePhishing => _t(
        'Do not open this link and do not enter any password, card or personal details.',
        'இந்த இணைப்பை திறக்காதீர்கள்; கடவுச்சொல், கார்டு அல்லது தனிப்பட்ட விவரங்களை உள்ளிடாதீர்கள்.',
        'Indha link-a open pannaadheenga, password, card, personal details edhuvum podaadheenga.',
      );
  String get verdictSuspiciousTitle =>
      _t('Suspicious link', 'சந்தேகத்திற்குரிய இணைப்பு', 'Sandhegamaana link');
  String get adviceSuspicious => _t(
        'Be careful. Open the service from its official app or a bookmark you trust instead of this link.',
        'கவனமாக இருங்கள். இந்த இணைப்புக்கு பதிலாக அந்த சேவையின் அதிகாரப்பூர்வ செயலி அல்லது நம்பகமான புக்மார்க் மூலம் திறக்கவும்.',
        'Careful-aa irunga. Indha link-ku bathila official app illa nambura bookmark vazhiyaa open pannunga.',
      );
  String get verdictSafeTitle => _t(
        'No warning signs found',
        'எச்சரிக்கை அறிகுறிகள் இல்லை',
        'Warning signs edhuvum illa',
      );
  String get adviceSafe => _t(
        'This is not a guarantee of safety. Always check the address before entering sensitive data.',
        'இது பாதுகாப்பு உத்தரவாதம் அல்ல. முக்கியமான தகவல்களை உள்ளிடும் முன் முகவரியை எப்போதும் சரிபார்க்கவும்.',
        'Idhu safety guarantee illa. Mukkiyamaana data podarathukku munnaadi address-a eppovum check pannunga.',
      );
  String get website => _t('Website', 'இணையதளம்', 'Website');
  String get howDecided => _t('How we decided', 'எப்படி முடிவு செய்தோம்', 'Epdi mudivu pannom');
  String get reasonModel =>
      _t('Analysis of the link text', 'இணைப்பு உரையின் பகுப்பாய்வு', 'Link text-oda analysis');
  String get reasonAdmin => _t(
        'Reviewed by our team: reported safe',
        'எங்கள் குழு மதிப்பாய்வு செய்தது: பாதுகாப்பானது',
        'Engal team review pannadhu: safe',
      );
  String get reasonAllowlist =>
      _t('Well-known website', 'நன்கு அறியப்பட்ட இணையதளம்', 'Theriyapatta website');
  String riskScore(String score) =>
      _t('Risk score: $score', 'ஆபத்து மதிப்பெண்: $score', 'Risk score: $score');
  String get riskScoreLabel => _t('Risk score', 'ஆபத்து மதிப்பெண்', 'Risk score');
  String get reportSafeButton =>
      _t('This is a safe site (report)', 'இது பாதுகாப்பான தளம் (புகார்)', 'Idhu safe site (report)');
  String get disclaimer => _t(
        'The result is an estimate from the link text only. It is not a guarantee that a site is safe or dangerous.',
        'இந்த முடிவு இணைப்பு உரையை மட்டும் வைத்த மதிப்பீடு. ஒரு தளம் பாதுகாப்பானது அல்லது ஆபத்தானது என்பதற்கான உத்தரவாதம் அல்ல.',
        'Idhu link text-a vechi pannina estimate mattum. Site safe-aa illa dangerous-aa nu guarantee illa.',
      );

  // ---------- History ----------
  String get historyTitle => _t('History', 'வரலாறு', 'History');
  String get filterAll => _t('All', 'அனைத்தும்', 'All');
  String get noScansTitle => _t('No scans yet', 'இன்னும் ஸ்கேன் இல்லை', 'Innum scans illa');
  String get noScansMsg => _t(
        'Links you check will appear here.',
        'நீங்கள் சோதிக்கும் இணைப்புகள் இங்கே தோன்றும்.',
        'Neenga check panna links inga varum.',
      );
  String get noResultsTitle => _t('No results', 'முடிவுகள் இல்லை', 'Results illa');
  String get noResultsMsg => _t(
        'No scans match this filter.',
        'இந்த வடிகட்டிக்கு பொருந்தும் ஸ்கேன் இல்லை.',
        'Indha filter-ku match aagura scans illa.',
      );
  String get detailsLink => _t(
        'Link (query part not stored)',
        'இணைப்பு (query பகுதி சேமிக்கப்படவில்லை)',
        'Link (query part save aagala)',
      );
  String get checkedAt => _t('Checked', 'சோதித்த நேரம்', 'Check panna neram');
  String get deleteScanTitle =>
      _t('Delete this scan?', 'இந்த ஸ்கேனை நீக்கவா?', 'Indha scan-a delete pannalaama?');
  String get deleteScanBody => _t(
        'It will be removed from your history.',
        'இது உங்கள் வரலாற்றிலிருந்து நீக்கப்படும்.',
        'Idhu ungal history-la irundhu neekkappadum.',
      );
  String get scanDeleted => _t('Scan deleted', 'ஸ்கேன் நீக்கப்பட்டது', 'Scan delete aachu');

  // ---------- Alerts ----------
  String get alertsTitle => _t('Alerts', 'எச்சரிக்கைகள்', 'Alerts');
  String get unreadOnly => _t('Unread only', 'படிக்காதவை மட்டும்', 'Padikkaadhavai mattum');
  String get noUnreadTitle =>
      _t('No unread alerts', 'படிக்காத எச்சரிக்கை இல்லை', 'Padikkaadha alerts illa');
  String get noUnreadMsg => _t(
        'You have read all your alerts.',
        'அனைத்து எச்சரிக்கைகளையும் படித்துவிட்டீர்கள்.',
        'Ellaa alerts-um padichiteenga.',
      );
  String get noAlertsTitle => _t('No alerts', 'எச்சரிக்கை இல்லை', 'Alerts illa');
  String get noAlertsMsg => _t(
        'Warnings about dangerous websites will appear here.',
        'ஆபத்தான இணையதளங்கள் பற்றிய எச்சரிக்கைகள் இங்கே தோன்றும்.',
        'Aabathaana websites pathi warnings inga varum.',
      );
  String get alertPhishingTitle => _t(
        'Phishing website detected',
        'ஃபிஷிங் இணையதளம் கண்டறியப்பட்டது',
        'Phishing website kandupidikkappattadhu',
      );
  String get alertSuspiciousTitle =>
      _t('Suspicious website', 'சந்தேகத்திற்குரிய இணையதளம்', 'Sandhegamaana website');
  String alertPhishingMsg(String host) => _t(
        '$host looks like a phishing site. Do not enter any personal information.',
        '$host ஃபிஷிங் தளம் போல் தெரிகிறது. தனிப்பட்ட தகவல்களை உள்ளிடாதீர்கள்.',
        '$host phishing site maadhiri theriyudhu. Personal information edhuvum podaadheenga.',
      );
  String alertSuspiciousMsg(String host) => _t(
        '$host looks suspicious. Be careful before you continue.',
        '$host சந்தேகத்திற்குரியதாக தெரிகிறது. தொடரும் முன் கவனமாக இருங்கள்.',
        '$host sandhegamaa theriyudhu. Thodarum munnaadi careful-aa irunga.',
      );

  // ---------- Settings ----------
  String get settingsTitle => _t('Settings', 'அமைப்புகள்', 'Settings');
  String get account => _t('Account', 'கணக்கு', 'Account');
  String get myDevices => _t('My devices', 'என் சாதனங்கள்', 'En devices');
  String get appearance => _t('Appearance', 'தோற்றம்', 'Appearance');
  String get themeSystem => _t('System', 'இயல்பு', 'System');
  String get themeLight => _t('Light', 'ஒளி', 'Light');
  String get themeDark => _t('Dark', 'இருள்', 'Dark');
  String get language => _t('Language', 'மொழி', 'Language');
  String get languageNote => _t(
        'Some messages from the server may still appear in English.',
        'சேவையகத்திலிருந்து வரும் சில செய்திகள் ஆங்கிலத்திலேயே இருக்கலாம்.',
        'Server-la irundhu varra sila messages English-la irukkalaam.',
      );
  String get logOutTitle => _t('Log out?', 'வெளியேறவா?', 'Log out pannalaama?');
  String get logOutBody => _t(
        'You will need to log in again.',
        'நீங்கள் மீண்டும் உள்நுழைய வேண்டும்.',
        'Neenga thirumba login pannanum.',
      );

  // ---------- Devices ----------
  String get noDevicesTitle => _t('No devices', 'சாதனங்கள் இல்லை', 'Devices illa');
  String get noDevicesMsg => _t(
        'Devices you use with this account will appear here.',
        'இந்த கணக்குடன் பயன்படுத்தும் சாதனங்கள் இங்கே தோன்றும்.',
        'Indha account-oda use panra devices inga varum.',
      );
  String get removeDeviceTitle => _t(
        'Remove this device?',
        'இந்த சாதனத்தை நீக்கவா?',
        'Indha device-a remove pannalaama?',
      );
  String removeDeviceBody(String name) => _t(
        '"$name" will be removed from your account.',
        '"$name" உங்கள் கணக்கிலிருந்து நீக்கப்படும்.',
        '"$name" ungal account-la irundhu remove aagum.',
      );
  String get deviceRemoved => _t('Device removed', 'சாதனம் நீக்கப்பட்டது', 'Device remove aachu');
  String get thisPhone => _t('This phone', 'இந்த போன்', 'Indha phone');
  String addedOn(String date) =>
      _t('Added $date', 'சேர்க்கப்பட்டது: $date', 'Serkkappattadhu: $date');

  // ---------- Time ----------
  String get justNow => _t('just now', 'இப்போது', 'ippo thaan');
  String minAgo(int n) => _t('$n min ago', '$n நிமிடம் முன்பு', '$n min munnaadi');
  String hourAgo(int n) => _t('$n h ago', '$n மணி நேரம் முன்பு', '$n h munnaadi');
  String dayAgo(int n) => _t('$n d ago', '$n நாள் முன்பு', '$n naal munnaadi');

  // ---------- Errors (app-la irundhu varradhu) ----------
  String get errUnreachable => _t(
        'Cannot reach the server. Check the USB connection and that the backend is running.',
        'சேவையகத்தை அடைய முடியவில்லை. USB இணைப்பையும் பின்தளம் இயங்குகிறதா என்பதையும் சரிபார்க்கவும்.',
        'Server-a reach panna mudiyala. USB connection-um backend run aagudhaanu check pannunga.',
      );
  String get errTimeout => _t(
        'The server took too long to respond. Please try again.',
        'சேவையகம் பதிலளிக்க அதிக நேரம் எடுத்தது. மீண்டும் முயற்சிக்கவும்.',
        'Server respond panna romba neram aachu. Thirumba try pannunga.',
      );
  String errGeneric(int code) => _t(
        'Something went wrong ($code).',
        'ஏதோ தவறு நடந்தது ($code).',
        'Edho thappaagiduchu ($code).',
      );

  // ---------- PDF report ----------
  String get pdfReport => _t('PDF report', 'PDF அறிக்கை', 'PDF report');
  String get pdfPreparing => _t('Preparing...', 'தயாராகிறது...', 'Ready aaguthu...');
  String get reportShareTitle =>
      _t('Phishing scan report', 'ஃபிஷிங் ஸ்கேன் அறிக்கை', 'Phishing scan report');
  String get reportFileError => _t(
        'Could not save the report on this phone.',
        'இந்த போனில் அறிக்கையை சேமிக்க முடியவில்லை.',
        'Indha phone-la report-a save panna mudiyala.',
      );
  String get reportInvalidPdf => _t(
        'Received an invalid PDF report from the server.',
        'சேவையகத்திலிருந்து தவறான PDF அறிக்கை கிடைத்தது.',
        'Server-la irundhu sariyillaadha PDF report vandhadhu.',
      );

  // ---------- Onboarding ----------
  String get onboardingSkip => _t('Skip', 'தவிர்', 'Skip');
  String get onboardingNext => _t('Next', 'அடுத்து', 'Next');
  String get onboardingBack => _t('Back', 'பின்', 'Back');
  String get onboardingGetStarted => _t('Get started', 'தொடங்கவும்', 'Start pannunga');
  String get onboardingTitle1 => _t(
        'Check links & QR codes first',
        'இணைப்புகள் & QR குறியீடுகளை முன் சோதிக்கவும்',
        'Links & QR codes-a munnaadiye check pannunga',
      );
  String get onboardingBody1 => _t(
        'Paste links from SMS, email, or chat, or scan a QR code before opening it.',
        'SMS, மின்னஞ்சல் அல்லது சாட்டில் வரும் இணைப்புகளை திறப்பதற்கு முன் சோதிக்கவும்.',
        'SMS, email, chat links illa QR code-a open panrathukku munnaadi check pannunga.',
      );
  String get onboardingTitle2 => _t(
        'AI verdicts, alerts & PDF reports',
        'AI முடிவுகள், எச்சரிக்கைகள் & PDF அறிக்கை',
        'AI verdicts, alerts & PDF reports',
      );
  String get onboardingBody2 => _t(
        'See clear phishing warnings, manage security alerts, and share downloadable PDF scan reports.',
        'தெளிவான ஃபிஷிங் எச்சரிக்கைகள், வரலாறு மற்றும் PDF அறிக்கைகளைப் பெறுங்கள்.',
        'Clear phishing warnings, alerts, history matrum PDF reports-a share pannunga.',
      );
  String get onboardingTitle3 => _t(
        'Privacy-first protection',
        'தனியுரிமை முதன்மை பாதுகாப்பு',
        'Privacy-first protection',
      );
  String get onboardingBody3 => _t(
        'Checks inspect link text only without opening unsafe sites or intercepting HTTPS traffic. Device-level protection is added in platform modules.',
        'பாதுகாப்பற்ற தளங்களை திறக்காமலும் HTTPS போக்குவரத்தை இடைமறிக்காமலும் இணைப்பு உரை மட்டுமே சோதிக்கப்படுகிறது.',
        'Unsafe sites-a open pannaama, HTTPS intercept pannaama link text mattum check aagum. Phone protection adutha update-la varum.',
      );

  // ---------- Profile & Protection Status ----------
  String get profileTitle => _t('User profile', 'பயனர் சுயவிவரம்', 'User profile');
  String get roleLabel => _t('Account role', 'கணக்கு பங்கு', 'Account role');
  String get roleAdmin => _t('Administrator', 'நிர்வாகி', 'Admin');
  String get roleUser => _t('Standard user', 'பயனர்', 'User');
  String get userIdLabel => _t('User ID', 'பயனர் எண்', 'User ID');
  String get appTour => _t('App overview', 'செயலி வழிகாட்டி', 'App overview');
  String get blockPhishingLabel =>
      _t('Block known phishing', 'தெரிந்த ஃபிஷிங் தடுப்பு', 'Known phishing block');
  String get notifySuspiciousLabel => _t(
        'Alert on suspicious links',
        'சந்தேக இணைப்பு எச்சரிக்கை',
        'Suspicious link alert',
      );
  String get enabledWord => _t('On', 'இயக்கம்', 'On');
  String get disabledWord => _t('Off', 'நிறுத்தம்', 'Off');

  // ---------- Phase 7: Android Automatic Protection ----------
  String get androidProtectionTitle => _t(
        'Automatic Protection',
        'தானியங்கி பாதுகாப்பு',
        'Automatic Protection',
      );
  String get openProtectionDetails => _t(
        'Protection details & history',
        'பாதுகாப்பு விவரங்கள் & வரலாறு',
        'Protection details & history',
      );
  String get startProtection => _t(
        'Turn on protection',
        'பாதுகாப்பை இயக்கு',
        'Protection on pannunga',
      );
  String get stopProtection => _t(
        'Turn off protection',
        'பாதுகாப்பை நிறுத்து',
        'Protection off pannunga',
      );
  String get vpnStatusActive => _t('Active (DNS VPN)', 'செயலில் (DNS VPN)', 'Active (DNS VPN)');
  String get vpnStatusConnecting => _t('Connecting...', 'இணைக்கிறது...', 'Connect aaguthu...');
  String get vpnStatusStopped => _t('Off', 'நிறுத்தம்', 'Off');
  String get vpnStatusError => _t('Error', 'பிழை', 'Error');
  String get vpnUnsupported => _t(
        'Android VPN protection is only available on Android devices.',
        'Android VPN பாதுகாப்பு Android சாதனங்களில் மட்டுமே கிடைக்கும்.',
        'Android VPN protection Android phones-la mattum thaan irukkum.',
      );
  String get vpnConsentTitle => _t(
        'Allow local DNS protection?',
        'உள்ளூர் DNS பாதுகாப்பை அனுமதிக்கவா?',
        'Local DNS protection allow pannalaama?',
      );
  String get vpnConsentBody => _t(
        'Android will ask you to allow a local VPN connection. This app only checks DNS domain lookups locally to block known phishing domains. It never intercepts HTTPS traffic or reads private app contents.',
        'உள்ளூர் VPN இணைப்பை அனுமதிக்க Android கேட்கும். இந்த செயலி தெரிந்த ஃபிஷிங் டொமைன்களை தடுக்க DNS டொமைன் பெயர்களை மட்டுமே சோதிக்கும். HTTPS போக்குவரத்து அல்லது தனிப்பட்ட தரவை ஒருபோதும் இடைமறிக்காது.',
        'Local VPN allow panna Android prompt varum. Idhu phishing domains-a block panna DNS domain names mattum local-aa check pannum. HTTPS data illa private app content-a intercept pannaadhu.',
      );
  String get vpnConsentAllow => _t('Continue', 'தொடரவும்', 'Continue');
  String get vpnConsentDeclined => _t(
        'VPN permission was declined. Automatic protection was not started.',
        'VPN அனுமதி மறுக்கப்பட்டது. தானியங்கி பாதுகாப்பு தொடங்கப்படவில்லை.',
        'VPN permission decline aachu. Automatic protection start aagala.',
      );
  String get notifPermMissing => _t(
        'Notification permission is off. Enable notifications in Android Settings to see real-time phishing alerts.',
        'அறிவிப்பு அனுமதி நிறுத்தப்பட்டுள்ளது. உடனடி எச்சரிக்கைகளைப் பெற அமைப்புகளில் அறிவிப்புகளை இயக்கவும்.',
        'Notification permission off-la irukku. Live alerts paakka Settings-la notifications on pannunga.',
      );
  String get privateDnsWarningTitle => _t(
        'Private DNS (DNS-over-TLS) is active',
        'Private DNS (DNS-over-TLS) இயக்கத்தில் உள்ளது',
        'Private DNS (DNS-over-TLS) active-aa irukku',
      );
  String privateDnsWarningBody(String? server) => _t(
        'Android Private DNS${server != null && server.isNotEmpty ? " ($server)" : ""} sends encrypted DNS over port 853 and bypasses local VPN DNS filtering. Set Private DNS to Off in Android Network Settings for DNS protection, or use the Link/QR Scanner for full URLs.',
        'Android Private DNS${server != null && server.isNotEmpty ? " ($server)" : ""} உள்ளூர் VPN DNS வடிகட்டலைத் தவிர்க்கிறது. DNS பாதுகாப்பிற்கு நெட்வொர்க் அமைப்புகளில் Private DNS ஐ நிறுத்தவும்.',
        'Android Private DNS${server != null && server.isNotEmpty ? " ($server)" : ""} VPN DNS filter-a bypass pannum. DNS protection venumna Android Settings-la Private DNS off pannunga, illana full URL-ku Link/QR Scanner use pannunga.',
      );
  String get dnsQueriesChecked => _t('DNS checked', 'சோதித்த DNS', 'DNS checked');
  String get domainsBlocked => _t('Blocked', 'தடுக்கப்பட்டது', 'Blocked');
  String get suspiciousWarned => _t('Warned', 'எச்சரிக்கப்பட்டது', 'Warned');
  String get threatFeedTitle => _t('Threat blocklist', 'அச்சுறுத்தல் பட்டியல்', 'Threat blocklist');
  String cachedDomainsCount(int count) => _t(
        '$count phishing domains cached locally',
        '$count ஃபிஷிங் டொமைன்கள் சேமிப்பில் உள்ளன',
        '$count phishing domains phone-la save aagi irukku',
      );
  String lastSyncedLabel(String time) => _t(
        'Last updated: $time',
        'கடைசி புதுப்பிப்பு: $time',
        'Last update: $time',
      );
  String get neverSynced => _t('Not synced yet', 'இன்னும் ஒத்திசைக்கவில்லை', 'Innum sync aagala');
  String get syncNow => _t('Update threat list', 'பட்டியலைப் புதுப்பி', 'Threat list update pannu');
  String get syncingNow => _t('Updating...', 'புதுப்பிக்கிறது...', 'Update aaguthu...');
  String get syncSuccess => _t(
        'Threat blocklist updated.',
        'அச்சுறுத்தல் பட்டியல் புதுப்பிக்கப்பட்டது.',
        'Threat blocklist update aachu.',
      );
  String get protectionScopeTitle => _t(
        'DNS protection vs. full URL checks',
        'DNS பாதுகாப்பு vs. முழு URL சோதனை',
        'DNS protection vs. full URL check',
      );
  String get protectionScopeBody => _t(
        'Android VPN mode inspects domain names only (without HTTPS MITM). Full URL paths and webpage login forms require pasting a link/QR code here or using the desktop browser extension.',
        'Android VPN முறை டொமைன் பெயர்களை மட்டுமே சோதிக்கும் (HTTPS இடைமறிப்பு இல்லை). முழு URL பாதைகளுக்கு இணைப்பு/QR ஸ்கேனர் அல்லது உலாவி நீட்டிப்பைப் பயன்படுத்தவும்.',
        'Android VPN domain names mattum check pannum (HTTPS intercept pannaadhu). Full URL paths & page checks-ku inga Link/QR scanner illa Browser Extension use pannunga.',
      );
  String get protectionHistoryTitle => _t(
        'On-device protection history',
        'சாதன பாதுகாப்பு வரலாறு',
        'Phone protection history',
      );
  String get clearHistory => _t('Clear', 'அழி', 'Clear');
  String get noProtectionEvents => _t(
        'No blocked or suspicious domains recorded on this device yet.',
        'இந்த சாதனத்தில் தடுக்கப்பட்ட அல்லது சந்தேக டொமைன்கள் இன்னும் இல்லை.',
        'Indha phone-la blocked illa suspicious domains innum record aagala.',
      );
  String get actionBlocked => _t('Blocked', 'தடுக்கப்பட்டது', 'Blocked');
  String get actionWarned => _t('Warned', 'எச்சரிக்கை', 'Warned');
  String get checkFullUrl => _t('Check URL', 'URL சோதி', 'URL check');
  String get historyTabScans => _t('Link scans', 'இணைப்பு சோதனை', 'Link scans');
  String get historyTabAutoProtection => _t(
        'Auto protection',
        'தானியங்கி பாதுகாப்பு',
        'Auto protection',
      );
  String get autoHistorySubtitle => _t(
        'Domains blocked or flagged by background DNS protection on this phone.',
        'இந்த போனில் பின்னணி DNS பாதுகாப்பால் தடுக்கப்பட்ட அல்லது எச்சரிக்கப்பட்ட டொமைன்கள்.',
        'Indha phone-la background DNS protection block/warn panna domains.',
      );

  // ---------- Phase 8: iOS Safari Automatic Protection ----------
  String get iosProtectionTitle => _t(
        'Safari Protection',
        'Safari பாதுகாப்பு',
        'Safari Protection',
      );
  String get iosUnsupported => _t(
        'Safari Content Blocker & Web Extension controls are only available on iPhone and iPad.',
        'Safari Content Blocker மற்றும் Web Extension அமைப்புகள் iPhone மற்றும் iPad இல் மட்டுமே கிடைக்கும்.',
        'Safari Content Blocker & Web Extension controls iPhone matrum iPad-la mattum irukkum.',
      );
  String get iosStatusActive => _t('Active in Safari', 'Safari இல் செயலில்', 'Safari-la Active');
  String get iosStatusPaused => _t('Paused', 'நிறுத்தப்பட்டது', 'Paused');
  String get contentBlockerEnabled => _t(
        'Content Blocker: Enabled',
        'Content Blocker: இயக்கப்பட்டது',
        'Content Blocker: Enabled',
      );
  String get contentBlockerDisabled => _t(
        'Content Blocker: Disabled in iOS Settings',
        'Content Blocker: iOS அமைப்புகளில் நிறுத்தப்பட்டுள்ளது',
        'Content Blocker: iOS Settings-la off-la irukku',
      );
  String get safariChecked => _t('Safari checked', 'Safari சோதனைகள்', 'Safari checked');
  String get iosEnableStepsTitle => _t(
        'How to enable Safari extensions',
        'Safari நீட்டிப்புகளை எவ்வாறு இயக்குவது',
        'Safari extensions epdi on panradhu',
      );
  String get iosEnableStepsBody => _t(
        '1. Open iPhone/iPad Settings -> Safari -> Extensions.\n'
        '2. Turn on Phishing Blocker (Content Blocker).\n'
        '3. Turn on Phishing Protection (Safari Web Extension) and allow All Websites.',
        '1. iPhone/iPad Settings -> Safari -> Extensions திறக்கவும்.\n'
        '2. Phishing Blocker (Content Blocker) இயக்கவும்.\n'
        '3. Phishing Protection (Safari Web Extension) இயக்கி All Websites அனுமதிக்கவும்.',
        '1. iPhone/iPad Settings -> Safari -> Extensions open pannunga.\n'
        '2. Phishing Blocker (Content Blocker) on pannunga.\n'
        '3. Phishing Protection (Safari Web Extension) on panni All Websites allow pannunga.',
      );
  String get openIosSettings => _t('Open Settings', 'அமைப்புகளைத் திற', 'Settings open pannu');
  String get iosPlatformLimitsTitle => _t(
        'Apple iOS platform limits',
        'Apple iOS தள வரம்புகள்',
        'Apple iOS platform limits',
      );
  String get iosPlatformLimitsBody => _t(
        'Due to iOS security boundaries, automatic protection applies only inside Safari (via Content Blocker and Safari Web Extension). Other iOS apps and non-Safari browsers cannot be monitored automatically; paste links or scan QR codes in this app to check them.',
        'iOS பாதுகாப்பு வரம்புகளால், தானியங்கி பாதுகாப்பு Safari உலாவியில் மட்டுமே செயல்படும். பிற செயலிகளைத் தானாகக் கண்காணிக்க முடியாது; அவற்றின் இணைப்புகளை இந்த செயலியில் ஒட்டி அல்லது QR மூலம் சோதிக்கவும்.',
        'iOS security rules naala, automatic protection Safari browser-la mattum thaan work aagum. Vera apps/browsers-a monitor panna mudiyadhu; andha links-a indha app-la paste panni illa QR scan panni check pannunga.',
      );
  String get safariHistorySubtitle => _t(
        'Domains blocked or flagged while browsing in Safari on this device.',
        'இந்த சாதனத்தில் Safari இல் உலாவும்போது தடுக்கப்பட்ட அல்லது எச்சரிக்கப்பட்ட டொமைன்கள்.',
        'Indha iPhone/iPad-la Safari-la browse pannumbodhu block/warn panna domains.',
      );
}
