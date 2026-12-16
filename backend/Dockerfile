FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

RUN useradd --create-home --shell /bin/bash appuser

COPY requirements-ml.txt requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app
COPY certs ./certs
COPY ml_artifacts ./ml_artifacts
COPY migrations ./migrations
COPY alembic.ini ./

RUN chown -R appuser:appuser /app
USER appuser

EXPOSE 10000

CMD ["sh", "-c", "alembic upgrade head && uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-10000}"]