"""Server OCR fallback (Tesseract, Apache-2.0) for languages not installed
on the device. Returns the same line/box/confidence shape the app stores."""

import io
from typing import Annotated

import pytesseract
from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from PIL import Image, ImageOps, UnidentifiedImageError

from ..auth import User
from ..config import get_settings
from ..files import read_limited
from ..ratelimit import rate_limited_user

router = APIRouter(prefix="/v1/ocr", tags=["ocr"])


def lines_from_image(img: Image.Image, langs: str) -> list[dict]:
    d = pytesseract.image_to_data(img, lang=langs, output_type=pytesseract.Output.DICT, config="--psm 3")
    w, h = img.size
    groups: dict[tuple[int, int, int], dict] = {}
    for i, text in enumerate(d["text"]):
        if not text.strip() or float(d["conf"][i]) < 0:
            continue
        key = (d["block_num"][i], d["par_num"][i], d["line_num"][i])
        x, y, bw, bh = d["left"][i], d["top"][i], d["width"][i], d["height"][i]
        g = groups.setdefault(key, {"words": [], "conf": [], "x0": x, "y0": y, "x1": x + bw, "y1": y + bh})
        g["words"].append(text)
        g["conf"].append(float(d["conf"][i]))
        g["x0"], g["y0"] = min(g["x0"], x), min(g["y0"], y)
        g["x1"], g["y1"] = max(g["x1"], x + bw), max(g["y1"], y + bh)
    return [
        {
            "text": " ".join(g["words"]),
            "box": [g["x0"] / w, g["y0"] / h, (g["x1"] - g["x0"]) / w, (g["y1"] - g["y0"]) / h],
            "confidence": sum(g["conf"]) / len(g["conf"]) / 100,
            "block": k[0],
        }
        for k, g in sorted(groups.items())
    ]


@router.post("")
async def ocr(
    file: Annotated[UploadFile, File()],
    langs: Annotated[str | None, Query(pattern=r"^[a-z_]{3,8}(\+[a-z_]{3,8})*$")] = None,
    _: User = Depends(rate_limited_user),
) -> dict:
    data = await read_limited(file)
    try:
        img = ImageOps.exif_transpose(Image.open(io.BytesIO(data))).convert("RGB")
    except UnidentifiedImageError as e:
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, "Unsupported image") from e
    language = langs or get_settings().tesseract_langs
    lines = lines_from_image(img, language)
    blocks: dict[int, list] = {}
    for line in lines:
        blocks.setdefault(line.pop("block"), []).append(line)
    return {"engine": "tesseract-server", "languages": language.split("+"), "blocks": [{"lines": b} for b in blocks.values()]}
