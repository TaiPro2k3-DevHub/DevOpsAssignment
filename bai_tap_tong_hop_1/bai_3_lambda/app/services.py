import os
from functools import lru_cache

import boto3
import psycopg2
from psycopg2.extras import RealDictCursor


class DatabaseConfigLoader:
    """Loads DB connection parameters from SSM Parameter Store (via IPv6 dual-stack) or ENV."""

    def __init__(self) -> None:
        self.region = os.getenv("AWS_REGION", "ap-southeast-2")
        self.ssm_prefix = os.getenv("SSM_PREFIX", "/f8/db")
        self.ssm_endpoint = os.getenv(
            "AWS_SSM_ENDPOINT",
            f"https://ssm.{self.region}.api.aws",
        )

    @lru_cache(maxsize=1)
    def load(self) -> dict[str, str]:
        if os.getenv("USE_SSM", "true").lower() == "true":
            try:
                client = boto3.client(
                    "ssm",
                    region_name=self.region,
                    endpoint_url=self.ssm_endpoint,
                )
                resp = client.get_parameters_by_path(
                    Path=self.ssm_prefix,
                    WithDecryption=True,
                )
                params = {
                    p["Name"].rsplit("/", 1)[-1]: p["Value"]
                    for p in resp.get("Parameters", [])
                }
                if {"host", "port", "name", "user", "password"}.issubset(params):
                    params["source"] = f"ssm:{self.ssm_prefix}"
                    return params
            except Exception as exc:
                print(f"SSM fallback to ENV due to: {exc}")

        return {
            "host": os.environ["DB_HOST"],
            "port": os.getenv("DB_PORT", "5432"),
            "name": os.getenv("DB_NAME", "f8db"),
            "user": os.getenv("DB_USER", "postgres"),
            "password": os.environ["DB_PASS"],
            "source": "env",
        }


class PostgresRepository:
    """Handles PostgreSQL queries against RDS / RDS Proxy."""

    def __init__(self, loader: DatabaseConfigLoader) -> None:
        self.loader = loader

    def _connect(self):
        cfg = self.loader.load()
        conn = psycopg2.connect(
            host=cfg["host"],
            port=int(cfg["port"]),
            dbname=cfg["name"],
            user=cfg["user"],
            password=cfg["password"],
            connect_timeout=5,
        )
        return conn, cfg

    def check_version(self) -> dict[str, str]:
        conn, cfg = self._connect()
        try:
            with conn.cursor() as cur:
                cur.execute("SELECT version();")
                version = cur.fetchone()[0]
            return {
                "source": cfg["source"],
                "host": cfg["host"],
                "database": cfg["name"],
                "postgres_version": version,
            }
        finally:
            conn.close()

    def ensure_table_and_list(self) -> list[dict]:
        conn, _ = self._connect()
        try:
            with conn.cursor(cursor_factory=RealDictCursor) as cur:
                cur.execute(
                    """
                    CREATE TABLE IF NOT EXISTS items (
                        id SERIAL PRIMARY KEY,
                        name VARCHAR(120) NOT NULL,
                        description TEXT
                    );
                    """
                )
                conn.commit()
                cur.execute("SELECT id, name, description FROM items ORDER BY id DESC LIMIT 50;")
                return [dict(row) for row in cur.fetchall()]
        finally:
            conn.close()

    def create_item(self, name: str, description: str | None) -> dict:
        conn, _ = self._connect()
        try:
            with conn.cursor(cursor_factory=RealDictCursor) as cur:
                cur.execute(
                    "INSERT INTO items (name, description) VALUES (%s, %s) RETURNING id, name, description;",
                    (name, description),
                )
                row = dict(cur.fetchone())
                conn.commit()
                return row
        finally:
            conn.close()
