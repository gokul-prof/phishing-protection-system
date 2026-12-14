# Phishing Protection Mobile App (Phase 6)

Cross-platform Flutter application for Android and iOS connected to the FastAPI backend.

## Included Screens & Features
1. **Splash screen** (`SplashScreen`)
2. **Onboarding screen** (`OnboardingScreen`, persisted first-run tour + revisit from Settings)
3. **User registration** (`RegisterScreen`)
4. **User login** (`LoginScreen`)
5. **Home dashboard & Protection status** (`HomeScreen` — preference toggle, phishing block / suspicious alert status indicators, responsive activity metrics)
6. **URL check & Threat verdict** (`ScanScreen`, `VerdictCard` — risk score, advice, disclaimer, false-positive report)
7. **QR code scanner** (`QrScannerScreen` — decodes QR payloads without opening links automatically; distinguishes web links vs UPI/non-web payloads)
8. **Scan history & Threat details** (`HistoryScreen`, `showScanDetails` — filter chips, pagination, PDF report, false-positive report, delete)
9. **Security alerts** (`AlertsScreen` — unread filter, unread badge, mark as read)
10. **PDF reports** (`ReportButton`, `ReportService` — downloads `/api/reports/pdf/{scan_id}`, validates `%PDF-`, opens share sheet)
11. **User profile & Device management** (`ProfileScreen`, `DevicesScreen`)
12. **Settings, Multilingual & Theme** (`SettingsScreen` — English, Tamil, Tanglish; System, Light, Dark themes)

## Local Run & Testing (Windows PowerShell)

1. Start the FastAPI backend from `backend/`:
   ```powershell
   .\venv\Scripts\activate
   uvicorn app.main:app --reload
   ```
2. If testing on a physical Android device over USB:
   ```powershell
   adb reverse tcp:8000 tcp:8000
   ```
3. Run static analysis and Flutter tests from `mobile_app/`:
   ```powershell
   flutter pub get
   flutter analyze
   flutter test
   ```
4. Run the app (override API URL if not using `adb reverse`):
   ```powershell
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
   ```
