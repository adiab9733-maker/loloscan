import io
import json
import shutil
from types import SimpleNamespace

import pikepdf
import pytest
from fastapi.testclient import TestClient
from reportlab.pdfgen import canvas

from app.auth import User, current_user
from app.main import app
from app.routers import ai as ai_router
from app.routers.convert import build_command

app.dependency_overrides[current_user] = lambda: User(id="test-user")
client = TestClient(app)


def make_pdf(text: str = "Hello", pages: int = 1) -> bytes:
    buf = io.BytesIO()
    c = canvas.Canvas(buf)
    for i in range(pages):
        c.drawString(72, 720, f"{text} {i + 1}")
        c.showPage()
    c.save()
    return buf.getvalue()


def test_health():
    assert client.get("/healthz").json() == {"ok": True}


def test_auth_required_without_override():
    app.dependency_overrides.pop(current_user)
    try:
        assert client.post("/v1/pdf/optimize", files={"file": ("a.pdf", make_pdf())}).status_code in (401, 503)
    finally:
        app.dependency_overrides[current_user] = lambda: User(id="test-user")


def test_merge():
    r = client.post("/v1/pdf/merge", files=[("files", ("a.pdf", make_pdf(pages=2))), ("files", ("b.pdf", make_pdf(pages=3)))])
    assert r.status_code == 200
    assert len(pikepdf.open(io.BytesIO(r.content)).pages) == 5


def test_protect_then_unlock_is_lossless():
    r = client.post("/v1/pdf/protect", files={"file": ("a.pdf", make_pdf("Secret"))}, data={"user_password": "pw1"})
    assert r.status_code == 200
    with pytest.raises(pikepdf.PasswordError):
        pikepdf.open(io.BytesIO(r.content))
    enc = pikepdf.open(io.BytesIO(r.content), password="pw1")
    assert enc.encryption.R == 6
    u = client.post("/v1/pdf/unlock", files={"file": ("a.pdf", r.content)}, data={"password": "pw1"})
    assert u.status_code == 200 and not pikepdf.open(io.BytesIO(u.content)).is_encrypted
    bad = client.post("/v1/pdf/unlock", files={"file": ("a.pdf", r.content)}, data={"password": "nope"})
    assert bad.status_code == 403


def test_rejects_non_pdf():
    r = client.post("/v1/pdf/optimize", files={"file": ("a.pdf", b"not a pdf")})
    assert r.status_code == 415


def test_convert_command_uses_writer_import_for_pdf_to_docx(tmp_path):
    cmd = build_command("soffice", tmp_path / "in.pdf", "docx", tmp_path, tmp_path / "p")
    assert "--infilter=writer_pdf_import" in cmd and "--headless" in cmd


@pytest.mark.skipif(shutil.which("soffice") is None, reason="LibreOffice not installed")
def test_convert_txt_to_pdf():
    r = client.post("/v1/convert?target=pdf", files={"file": ("a.txt", "مرحبا Hello".encode())})
    assert r.status_code == 200 and r.content.startswith(b"%PDF-")


def test_ai_ask_returns_cited_pages(monkeypatch):
    captured = {}

    class FakeMessages:
        async def create(self, **kw):
            captured.update(kw)
            return SimpleNamespace(
                stop_reason="end_turn",
                model="claude-opus-5-5",
                content=[SimpleNamespace(type="text", text=json.dumps({"answer": "1,250 EGP", "cited_pages": [2, 99]}))],
            )

    monkeypatch.setattr(ai_router, "_client", lambda: SimpleNamespace(beta=SimpleNamespace(messages=FakeMessages())))
    r = client.post("/v1/ai/ask", json={"question": "What is the total?", "pages": ["Invoice", "Total 1,250 EGP"]})
    assert r.status_code == 200
    assert r.json()["cited_pages"] == [2]  # out-of-range citation dropped
    assert captured["model"] == "claude-opus-5-5"
    assert '<page number="2">' in captured["messages"][0]["content"][0]["text"]


def test_ai_refusal_maps_to_422(monkeypatch):
    class FakeMessages:
        async def create(self, **kw):
            return SimpleNamespace(stop_reason="refusal", model="m", content=[])

    monkeypatch.setattr(ai_router, "_client", lambda: SimpleNamespace(beta=SimpleNamespace(messages=FakeMessages())))
    r = client.post("/v1/ai/ask", json={"question": "q", "pages": ["text"]})
    assert r.status_code == 422


def test_rate_limit(monkeypatch):
    from app.config import get_settings

    monkeypatch.setattr(get_settings(), "rate_limit_per_minute", 2)
    app.dependency_overrides[current_user] = lambda: User(id="rl-user")
    try:
        codes = [client.post("/v1/pdf/optimize", files={"file": ("a.pdf", make_pdf())}).status_code for _ in range(3)]
        assert codes == [200, 200, 429]
    finally:
        app.dependency_overrides[current_user] = lambda: User(id="test-user")
