import json

import httpx
import pytest
from fastapi.testclient import TestClient

from app.auth import User, current_user
from app.config import Settings, get_settings
from app.main import app
from app.routers import account


@pytest.fixture
def client(monkeypatch):
    saved = dict(app.dependency_overrides)
    app.dependency_overrides[get_settings] = lambda: Settings(
        box_client_id="cid", box_client_secret="csecret", supabase_url="https://sb.example", supabase_service_role_key="srk"
    )
    app.dependency_overrides[current_user] = lambda: User(id="user-1")
    account._hits.clear()
    yield TestClient(app)
    app.dependency_overrides.clear()
    app.dependency_overrides.update(saved)


def _mock(monkeypatch, handler):
    real = httpx.AsyncClient

    def factory(*a, **kw):
        kw["transport"] = httpx.MockTransport(handler)
        return real(*a, **kw)

    monkeypatch.setattr(account.httpx, "AsyncClient", factory)


def test_box_code_exchange_adds_secret_server_side(client, monkeypatch):
    seen = {}

    def handler(req: httpx.Request):
        seen.update(dict(httpx.QueryParams(req.content.decode())))
        return httpx.Response(200, json={"access_token": "a", "refresh_token": "r", "expires_in": 3600, "extra": "x"})

    _mock(monkeypatch, handler)
    r = client.post(
        "/v1/oauth/box/token",
        json={"grant_type": "authorization_code", "code": "c", "code_verifier": "v", "redirect_uri": account.ALLOWED_REDIRECT},
    )
    assert r.status_code == 200
    assert r.json() == {"access_token": "a", "refresh_token": "r", "expires_in": 3600}
    assert seen["client_secret"] == "csecret" and seen["code_verifier"] == "v"


def test_box_rejects_foreign_redirect_and_hides_errors(client, monkeypatch):
    _mock(monkeypatch, lambda req: httpx.Response(400, json={"error": "invalid_grant", "client_secret": "leak?"}))
    bad = client.post("/v1/oauth/box/token", json={"grant_type": "refresh_token", "refresh_token": "r", "redirect_uri": "https://evil"})
    assert bad.status_code == 400
    body = {"grant_type": "refresh_token", "refresh_token": "r", "redirect_uri": account.ALLOWED_REDIRECT}
    r = client.post("/v1/oauth/box/token", json=body)
    assert r.status_code == 400 and "csecret" not in r.text and "leak" not in r.text


def test_box_rate_limited(client, monkeypatch):
    _mock(monkeypatch, lambda req: httpx.Response(200, json={"access_token": "a"}))
    body = {"grant_type": "refresh_token", "refresh_token": "r", "redirect_uri": account.ALLOWED_REDIRECT}
    codes = [client.post("/v1/oauth/box/token", json=body).status_code for _ in range(22)]
    assert codes.count(429) >= 1


def test_delete_account_only_touches_own_prefix(client, monkeypatch):
    calls = []
    listed = {"n": 0}

    def handler(req: httpx.Request):
        calls.append((req.method, req.url.path, req.content.decode()))
        if req.url.path.endswith("/object/list/documents"):
            listed["n"] += 1
            prefix = json.loads(req.content)["prefix"]
            if prefix == "user-1":
                return httpx.Response(200, json=[{"name": "a.bin", "id": "1"}, {"name": "Backups", "id": None}])
            if prefix == "user-1/Backups":
                return httpx.Response(200, json=[{"name": "b.bin", "id": "2"}])
            return httpx.Response(200, json=[])
        return httpx.Response(200, json={})

    _mock(monkeypatch, handler)
    r = client.delete("/v1/account")
    assert r.status_code == 204
    assert ("DELETE", "/storage/v1/object/documents", '{"prefixes":["user-1/a.bin"]}') in calls
    assert ("DELETE", "/storage/v1/object/documents", '{"prefixes":["user-1/Backups/b.bin"]}') in calls
    assert all(json.loads(c[2])["prefix"].startswith("user-1") for c in calls if c[1].endswith("/list/documents"))
    assert calls[-1][:2] == ("DELETE", "/auth/v1/admin/users/user-1")
