# AI-Based Phishing Website Detection & Automatic Protection System

## Folders
- backend/ - FastAPI backend
- ml/ - dataset + model training
- mobile_app/ - Flutter app (Phase 6)
- android_protection/ - Kotlin VPNService (Phase 7)
- ios_protection/ - Safari extension (Phase 8)
- web_dashboard/ - React + TypeScript (Phase 9)
- browser_extension/ - Chrome/Edge MV3
- docs/, deployment/

## Run backend (Windows)
    cd backend
    python -m venv venv
    venv\Scripts\activate
    pip install -r requirements.txt
    uvicorn app.main:app --reload

Swagger: http://127.0.0.1:8000/docs
Health:  http://127.0.0.1:8000/api/health

## Test
    pytest
