import json
import os
import urllib.request

from fastapi import FastAPI, HTTPException
from mangum import Mangum

from models import (
    DbCheckResponse,
    HealthResponse,
    InternetCheckResponse,
    ItemCreate,
    ItemResponse,
)
from services import DatabaseConfigLoader, PostgresRepository

app = FastAPI(title="F8 DevOps Lambda API", version="1.0.0")
config_loader = DatabaseConfigLoader()
db_repo = PostgresRepository(config_loader)


@app.get("/", response_model=HealthResponse)
@app.get("/health", response_model=HealthResponse)
def health() -> HealthResponse:
    return HealthResponse(
        status="ok",
        service="f8-api-lambda",
        memory_mb=os.getenv("AWS_LAMBDA_FUNCTION_MEMORY_SIZE", "1024"),
    )


@app.get("/db-test", response_model=DbCheckResponse)
def db_test() -> DbCheckResponse:
    try:
        info = db_repo.check_version()
        return DbCheckResponse(connected=True, **info)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"DB connection failed: {exc}") from exc


@app.get("/items", response_model=list[ItemResponse])
def list_items() -> list[ItemResponse]:
    try:
        return [ItemResponse(**row) for row in db_repo.ensure_table_and_list()]
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Query failed: {exc}") from exc


@app.post("/items", response_model=ItemResponse)
def create_item(payload: ItemCreate) -> ItemResponse:
    try:
        db_repo.ensure_table_and_list()
        return ItemResponse(**db_repo.create_item(payload.name, payload.description))
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Insert failed: {exc}") from exc


@app.get("/internet", response_model=InternetCheckResponse)
def internet_check() -> InternetCheckResponse:
    target_url = "https://api64.ipify.org?format=json"
    try:
        req = urllib.request.Request(target_url, headers={"User-Agent": "f8-lambda/1.0"})
        with urllib.request.urlopen(req, timeout=5) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        return InternetCheckResponse(
            reachable=True,
            public_ip=data.get("ip", "unknown"),
            target_url=target_url,
        )
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Internet access failed: {exc}") from exc


handler = Mangum(app, lifespan="off")
