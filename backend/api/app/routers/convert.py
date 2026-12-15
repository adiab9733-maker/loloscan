"""Office conversion with LibreOffice (MPL-2.0) in headless mode.

Each request runs in its own temporary profile and directory, with a timeout,
so concurrent conversions cannot interfere and files never persist.
"""

import asyncio
import tempfile
from pathlib import Path
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from fastapi.responses import Response

from ..auth import User
from ..config import get_settings
from ..files import read_limited
from ..ratelimit import rate_limited_user

router = APIRouter(prefix="/v1/convert", tags=["convert"])

ALLOWED_IN = {".pdf", ".doc", ".docx", ".odt", ".rtf", ".txt", ".html", ".xls", ".xlsx", ".ods", ".csv", ".ppt", ".pptx", ".odp"}
Target = Literal["pdf", "docx", "xlsx", "pptx", "txt", "html"]
MEDIA = {
    "pdf": "application/pdf",
    "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    "txt": "text/plain; charset=utf-8",
    "html": "text/html; charset=utf-8",
}


def build_command(soffice: str, src: Path, target: str, outdir: Path, profile: Path) -> list[str]:
    cmd = [soffice, f"-env:UserInstallation=file://{profile}", "--headless", "--norestore"]
    cmd += ["--convert-to", target, "--outdir", str(outdir)]
    if src.suffix.lower() == ".pdf" and target == "docx":
        # Import the PDF into Writer (editable text frames) rather than Draw.
        cmd += ["--infilter=writer_pdf_import"]
    return cmd + [str(src)]


@router.post("")
async def convert(
    file: Annotated[UploadFile, File()],
    target: Annotated[Target, Query()],
    _: User = Depends(rate_limited_user),
) -> Response:
    suffix = Path(file.filename or "").suffix.lower()
    if suffix not in ALLOWED_IN:
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, "Unsupported input type")
    data = await read_limited(file)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        src = work / f"input{suffix}"
        src.write_bytes(data)
        out = work / "out"
        out.mkdir()
        proc = await asyncio.create_subprocess_exec(
            *build_command(get_settings().soffice_path, src, target, out, work / "profile"),
            stdout=asyncio.subprocess.DEVNULL,
            stderr=asyncio.subprocess.PIPE,
        )
        try:
            await asyncio.wait_for(proc.wait(), timeout=120)
        except TimeoutError as e:
            proc.kill()
            raise HTTPException(status.HTTP_504_GATEWAY_TIMEOUT, "Conversion timed out") from e
        results = list(out.glob(f"*.{target}"))
        if proc.returncode != 0 or not results:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Conversion failed")
        return Response(results[0].read_bytes(), media_type=MEDIA[target])
