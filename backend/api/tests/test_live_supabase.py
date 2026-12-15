"""Live tests against the local LoloScan Cloud stack (backend/supabase/local).

Skipped unless LOLOSCAN_TEST_SUPABASE_URL, _ANON_KEY, _SERVICE_KEY and
LOLOSCAN_TEST_MAILPIT_URL are set (tools/test/supabase_local.sh sets them).
Covers the magic-link email flow end to end and DELETE /v1/account with the
real JWKS verification, Storage and GoTrue admin API.
"""

import os
import re
import time
import uuid

import httpx
import pytest
from fastapi.testclient import TestClient

URL = os.environ.get("LOLOSCAN_TEST_SUPABASE_URL")
ANON = os.environ.get("LOLOSCAN_TEST_SUPABASE_ANON_KEY")
SERVICE = os.environ.get("LOLOSCAN_TEST_SUPABASE_SERVICE_KEY")
MAIL = os.environ.get("LOLOSCAN_TEST_MAILPIT_URL")
pytestmark = pytest.mark.skipif(not (URL and ANON and SERVICE and MAIL), reason="local Supabase stack not running")


def _magic_link_session(email: str) -> dict:
    r = httpx.post(f"{URL}/auth/v1/otp", headers={"apikey": ANON},
                   json={"email": email, "create_user": True}, params={"redirect_to": "loloscan://login-callback"})
    assert r.status_code == 200, r.text
    link = None
    for _ in range(30):
        msgs = httpx.get(f"{MAIL}/api/v1/search", params={"query": f"to:{email}"}).json()["messages"]
        if msgs:
            body = httpx.get(f"{MAIL}/api/v1/message/{msgs[0]['ID']}").json()
            link = re.search(r'https?://[^\s"<>]+/auth/v1/verify\?[^\s"<>]+', body["HTML"] or body["Text"]).group(0)
            break
        time.sleep(0.5)
    assert link, "magic-link email not received"
    link = link.replace("&amp;", "&")
    r = httpx.get(link.replace("http://localhost:54321", URL), follow_redirects=False)
    assert r.status_code in (302, 303), r.text
    loc = r.headers["location"]
    assert loc.startswith("loloscan://login-callback"), loc  # deep link back into the app
    frag = dict(p.split("=", 1) for p in loc.split("#", 1)[1].split("&"))
    return frag


def test_magic_link_sign_in_then_delete_account(monkeypatch):
    email = f"m{uuid.uuid4().hex[:10]}@loloscan.test"
    session = _magic_link_session(email)
    token = session["access_token"]
    user = httpx.get(f"{URL}/auth/v1/user", headers={"apikey": ANON, "Authorization": f"Bearer {token}"}).json()
    uid = user["id"]
    assert user["email"] == email

    # Some files in nested folders, as backup and sync create them.
    h = {"apikey": ANON, "Authorization": f"Bearer {token}"}
    for key in ["a.bin", "Backups/dev/objects/ab/abc", "Sync/docs/x.json"]:
        r = httpx.post(f"{URL}/storage/v1/object/documents/{uid}/{key}", headers=h, content=b"data")
        assert r.status_code == 200, r.text

    monkeypatch.setenv("LOLOSCAN_SUPABASE_URL", URL)
    monkeypatch.setenv("LOLOSCAN_SUPABASE_SERVICE_ROLE_KEY", SERVICE)
    from app.config import get_settings

    get_settings.cache_clear()
    from app.main import app

    with TestClient(app) as c:
        assert c.delete("/v1/account").status_code == 401  # no token
        assert c.delete("/v1/account", headers={"Authorization": "Bearer nope"}).status_code == 401
        r = c.delete("/v1/account", headers={"Authorization": f"Bearer {token}"})
        assert r.status_code == 204, r.text
    get_settings.cache_clear()

    admin = {"apikey": SERVICE, "Authorization": f"Bearer {SERVICE}"}
    left = httpx.post(f"{URL}/storage/v1/object/list/documents", headers=admin, json={"prefix": uid}).json()
    assert left == []
    assert httpx.get(f"{URL}/auth/v1/admin/users/{uid}", headers=admin).status_code == 404
