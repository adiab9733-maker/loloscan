from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """All configuration comes from the environment; nothing secret in code."""

    model_config = SettingsConfigDict(env_prefix="LOLOSCAN_", env_file=".env", extra="ignore")

    supabase_url: str = ""
    # Supabase signs user JWTs with asymmetric keys published at this JWKS URL.
    jwt_audience: str = "authenticated"
    max_upload_mb: int = 60
    rate_limit_per_minute: int = 30
    ai_model: str = "claude-opus-5-5"
    ai_max_pages_chars: int = 400_000
    soffice_path: str = "soffice"
    tesseract_langs: str = "ara+eng"

    @property
    def jwks_url(self) -> str:
        return f"{self.supabase_url.rstrip('/')}/auth/v1/.well-known/jwks.json"


@lru_cache
def get_settings() -> Settings:
    return Settings()
