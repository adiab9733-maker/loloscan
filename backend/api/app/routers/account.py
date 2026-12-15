"""OAuth token exchange that needs a server secret, and account deletion.

Box OAuth 2.0 requires a client secret even with PKCE; keeping it here means
the mobile app never contains it. Account deletion needs the Supabase
service-role key, which also exists only on this server.
"""

import time
from collections import defaultdict, deque
from typing import Literal

import httpx
from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel

from ..auth import User, current_user
from ..config import Settings, get_settings

router = APIRouter(prefix="/v1", tags=["account"])
BOX_TOKEN_URL = "https://api.box.com/oauth2/token"  # noqa: S105 (endpoint URL, not a secret)
ALLOWED_REDIRECT = "com.loloscan.app:/oauth2redirect"
_hits: dict[str, deque[float]] = defaultdict(deque)


def _limit(request: Request, per_minute: int = 20) -> None:
    key = request.client.host if request.client else "?"
    q, now = _hits[key], time.monotonic()
    while q and now - q[0] > 60:
        q.popleft()
    if len(q) >= per_minute:
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "Too many requests")
    q.append(now)


class BoxTokenRequest(BaseModel):
    grant_type: Literal["authorization_code", "refresh_token"]
    code: str | None = None
    code_verifier: str | None = None
    refresh_token: str | None = None
    redirect_uri: str


@router.post("/oauth/box/token")
async def box_token(body: BoxTokenRequest, request: Request, settings: Settings = Depends(get_settings)) -> dict:
    _limit(request)
    if not settings.box_client_id or not settings.box_client_secret:
        raise HTTPException(status.HTTP_501_NOT_IMPLEMENTED, "Box is not configured on this server")
    if body.redirect_uri != ALLOWED_REDIRECT:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Unexpected redirect URI")
    form = {"grant_type": body.grant_type, "client_id": settings.box_client_id, "client_secret": settings.box_client_secret}
    if body.grant_type == "authorization_code":
        if not body.code or not body.code_verifier:
            raise HTTPException(status.HTTP_400_BAD_REQUEST, "code and code_verifier required")
        form |= {"code": body.code, "code_verifier": body.code_verifier, "redirect_uri": body.redirect_uri}
    else:
        if not body.refresh_token:
            raise HTTPException(status.HTTP_400_BAD_REQUEST, "refresh_token required")
        form |= {"refresh_token": body.refresh_token}
    async with httpx.AsyncClient(timeout=20) as client:
        r = await client.post(BOX_TOKEN_URL, data=form)
    if r.status_code >= 400:
        # Pass Box's verdict through without leaking our credentials.
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Box rejected the token request")
    j = r.json()
    return {k: j[k] for k in ("access_token", "refresh_token", "expires_in", "token_type") if k in j}


@router.post("/oauth/box/revoke", status_code=204)
async def box_revoke(body: dict, request: Request, settings: Settings = Depends(get_settings)) -> None:
    _limit(request)
    token = body.get("token")
    if not token or not settings.box_client_secret:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "token required")
    async with httpx.AsyncClient(timeout=20) as client:
        await client.post(
            "https://api.box.com/oauth2/revoke",
            data={"client_id": settings.box_client_id, "client_secret": settings.box_client_secret, "token": token},
        )


@router.delete("/account", status_code=204)
async def delete_account(user: User = Depends(current_user), settings: Settings = Depends(get_settings)) -> None:
    """Deletes the caller's own account: their storage objects, then the auth
    user (rows cascade via foreign keys). Only ever acts on the JWT's subject."""
    if not settings.supabase_service_role_key:
        raise HTTPException(status.HTTP_501_NOT_IMPLEMENTED, "Account deletion is not configured on this server")
    base = settings.supabase_url.rstrip("/")
    key = settings.supabase_service_role_key
    headers = {"apikey": key, "Authorization": f"Bearer {key}"}
    async with httpx.AsyncClient(timeout=60, headers=headers) as client:
        # Walk the user's own prefix depth-first. Storage lists one level at a
        # time: entries without an id are folders.
        pending = [user.id]
        while pending:
            prefix = pending.pop()
            offset = 0
            files: list[str] = []
            while True:
                r = await client.post(
                    f"{base}/storage/v1/object/list/documents",
                    json={"prefix": prefix, "limit": 1000, "offset": offset},
                )
                r.raise_for_status()
                page = r.json()
                for o in page:
                    full = f"{prefix}/{o['name']}"
                    (files if o.get("id") else pending).append(full)
                if len(page) < 1000:
                    break
                offset += len(page)
            for i in range(0, len(files), 500):
                d = await client.request("DELETE", f"{base}/storage/v1/object/documents", json={"prefixes": files[i : i + 500]})
                d.raise_for_status()
        r = await client.delete(f"{base}/auth/v1/admin/users/{user.id}")
        if r.status_code not in (200, 204, 404):
            raise HTTPException(status.HTTP_502_BAD_GATEWAY, "Could not delete the account")
