from fastapi import HTTPException, UploadFile, status

from .config import get_settings


async def read_limited(file: UploadFile) -> bytes:
    """Reads an upload, refusing anything over the configured size."""
    limit = get_settings().max_upload_mb * 1024 * 1024
    data = await file.read(limit + 1)
    if len(data) > limit:
        raise HTTPException(status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, "File too large")
    return data


def require_pdf(data: bytes) -> None:
    if not data.startswith(b"%PDF-"):
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, "Not a PDF")
