"""Lossless PDF operations with qpdf (via pikepdf, MPL-2.0).

The mobile app does these offline where PDFium allows; the server adds the
ones that need a full PDF writer: lossless encryption of existing PDFs,
permission flags, metadata editing and structural optimisation. Files are
processed in memory and never stored.
"""

import io
import secrets
from typing import Annotated

import pikepdf
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from fastapi.responses import Response

from ..auth import User
from ..files import read_limited, require_pdf
from ..ratelimit import rate_limited_user

router = APIRouter(prefix="/v1/pdf", tags=["pdf"])
PDF = "application/pdf"


def _open(data: bytes, password: str = "") -> pikepdf.Pdf:
    require_pdf(data)
    try:
        return pikepdf.open(io.BytesIO(data), password=password)
    except pikepdf.PasswordError as e:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Wrong or missing password") from e
    except pikepdf.PdfError as e:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Unreadable PDF") from e


def _save(pdf: pikepdf.Pdf, **kw) -> Response:
    out = io.BytesIO()
    pdf.save(out, **kw)
    return Response(out.getvalue(), media_type=PDF)


@router.post("/merge")
async def merge(files: Annotated[list[UploadFile], File()], _: User = Depends(rate_limited_user)) -> Response:
    if len(files) < 2:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Need at least two files")
    out = pikepdf.new()
    for f in files:
        src = _open(await read_limited(f))
        out.pages.extend(src.pages)
    return _save(out, compress_streams=True)


@router.post("/protect")
async def protect(
    file: Annotated[UploadFile, File()],
    user_password: Annotated[str, Form(min_length=1)],
    owner_password: Annotated[str | None, Form()] = None,
    allow_print: Annotated[bool, Form()] = True,
    allow_copy: Annotated[bool, Form()] = False,
    allow_modify: Annotated[bool, Form()] = False,
    _: User = Depends(rate_limited_user),
) -> Response:
    """AES-256 (R6) encryption without re-rendering: text stays text."""
    pdf = _open(await read_limited(file))
    perms = pikepdf.Permissions(
        print_lowres=allow_print,
        print_highres=allow_print,
        extract=allow_copy,
        modify_other=allow_modify,
        modify_annotation=allow_modify,
        modify_assembly=allow_modify,
        modify_form=True,
        accessibility=True,
    )
    enc = pikepdf.Encryption(user=user_password, owner=owner_password or secrets.token_urlsafe(24), R=6, allow=perms)
    return _save(pdf, encryption=enc)


@router.post("/unlock")
async def unlock(
    file: Annotated[UploadFile, File()],
    password: Annotated[str, Form()],
    _: User = Depends(rate_limited_user),
) -> Response:
    """Removes encryption from a PDF the caller can open with `password`."""
    pdf = _open(await read_limited(file), password=password)
    return _save(pdf)


@router.post("/optimize")
async def optimize(file: Annotated[UploadFile, File()], _: User = Depends(rate_limited_user)) -> Response:
    """Lossless: object streams, recompressed streams, unused objects dropped."""
    pdf = _open(await read_limited(file))
    pdf.remove_unreferenced_resources()
    return _save(pdf, compress_streams=True, object_stream_mode=pikepdf.ObjectStreamMode.generate, recompress_flate=True)


@router.post("/metadata")
async def metadata(
    file: Annotated[UploadFile, File()],
    title: Annotated[str | None, Form()] = None,
    author: Annotated[str | None, Form()] = None,
    subject: Annotated[str | None, Form()] = None,
    keywords: Annotated[str | None, Form()] = None,
    _: User = Depends(rate_limited_user),
) -> Response:
    pdf = _open(await read_limited(file))
    with pdf.open_metadata() as meta:
        if title is not None:
            meta["dc:title"] = title
        if author is not None:
            meta["dc:creator"] = [author]
        if subject is not None:
            meta["dc:description"] = subject
        if keywords is not None:
            meta["pdf:Keywords"] = keywords
    return _save(pdf)
