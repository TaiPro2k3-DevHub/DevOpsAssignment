from pydantic import BaseModel


class HealthResponse(BaseModel):
    status: str
    service: str
    memory_mb: str


class DbCheckResponse(BaseModel):
    connected: bool
    source: str
    host: str
    database: str
    postgres_version: str


class InternetCheckResponse(BaseModel):
    reachable: bool
    public_ip: str
    target_url: str


class ItemCreate(BaseModel):
    name: str
    description: str | None = None


class ItemResponse(BaseModel):
    id: int
    name: str
    description: str | None = None
