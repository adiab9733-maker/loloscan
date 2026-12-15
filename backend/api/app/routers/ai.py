"""Document Q&A with Claude. The app sends OCR text only (never images),
and only after the user enabled AI in Settings and confirmed this request.
Document text is not logged. The API key lives only in this server's env."""

import json
from functools import lru_cache
from typing import Annotated

import anthropic
from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field

from ..auth import User
from ..config import get_settings
from ..ratelimit import rate_limited_user

router = APIRouter(prefix="/v1/ai", tags=["ai"])

SYSTEM = """You answer questions about one document that the user scanned or imported.
The document is given as numbered pages of OCR text. OCR can contain recognition errors.

Rules:
- Use only the document. If it does not contain the answer, say so plainly.
- Never invent text, figures, names or dates that are not in the pages.
- List in cited_pages every page number your answer relies on.
- Answer in the language of the question (Arabic or English, usually).
- When the question concerns authenticity or tampering, give a probabilistic
  assessment with reasons, never a definitive verdict."""

ANSWER_SCHEMA = {
    "type": "object",
    "properties": {
        "answer": {"type": "string"},
        "cited_pages": {"type": "array", "items": {"type": "integer"}},
    },
    "required": ["answer", "cited_pages"],
    "additionalProperties": False,
}


class AskRequest(BaseModel):
    question: Annotated[str, Field(min_length=1, max_length=4000)]
    pages: Annotated[list[str], Field(min_length=1, max_length=2000)]
    language: str | None = None


class AskResponse(BaseModel):
    answer: str
    cited_pages: list[int]
    model: str


@lru_cache
def _client() -> anthropic.AsyncAnthropic:
    return anthropic.AsyncAnthropic()  # reads ANTHROPIC_API_KEY from the environment


def build_document_block(pages: list[str]) -> str:
    return "\n\n".join(f'<page number="{i}">\n{text}\n</page>' for i, text in enumerate(pages, 1))


@router.post("/ask", response_model=AskResponse)
async def ask(req: AskRequest, _: User = Depends(rate_limited_user)) -> AskResponse:
    settings = get_settings()
    doc = build_document_block(req.pages)
    if len(doc) > settings.ai_max_pages_chars:
        raise HTTPException(status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, "Document too long for one request")
    if not any(p.strip() for p in req.pages):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Run OCR on the document first")
    try:
        response = await _client().beta.messages.create(
            model=settings.ai_model,
            max_tokens=16000,
            system=SYSTEM,
            betas=["server-side-fallback-2026-07-01"],
            fallbacks="default",
            output_config={"effort": "medium", "format": {"type": "json_schema", "schema": ANSWER_SCHEMA}},
            messages=[
                {
                    "role": "user",
                    "content": [
                        # Cached so follow-up questions on the same document are cheaper.
                        {"type": "text", "text": f"<document>\n{doc}\n</document>", "cache_control": {"type": "ephemeral"}},
                        {"type": "text", "text": req.question},
                    ],
                }
            ],
        )
    except anthropic.RateLimitError as e:
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "AI is busy, try again shortly") from e
    except anthropic.APIStatusError as e:
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, f"AI service error ({e.status_code})") from e
    except anthropic.APIConnectionError as e:
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, "AI service unreachable") from e

    if response.stop_reason == "refusal":
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "The AI declined this request")
    text = next((b.text for b in response.content if b.type == "text"), None)
    if text is None:
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, "Empty AI response")
    data = json.loads(text)
    pages = sorted({p for p in data["cited_pages"] if 1 <= p <= len(req.pages)})
    return AskResponse(answer=data["answer"], cited_pages=pages, model=response.model)
