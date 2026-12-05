import logging
from http import HTTPStatus
from pathlib import Path
from fastapi import FastAPI, Request

DATA_FILE = Path(__file__).parent / "readers.txt"

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger("readers_api")
app = FastAPI(title="Readers API")


@app.middleware("http")
async def log_requests(request: Request, call_next):
    logger.info("Request: %s %s", request.method, request.url.path)
    response = await call_next(request)
    logger.info("Response: %s %s", response.status_code, HTTPStatus(response.status_code).phrase)
    return response


@app.get("/api/readers")
def get_readers():
    with open(DATA_FILE, encoding="utf-8") as f:
        return [line.strip() for line in f if line.strip()]


@app.get("/health")
def health():
    return {"status": "healthy"}
