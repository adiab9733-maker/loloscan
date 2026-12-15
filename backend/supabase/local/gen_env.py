"""Creates .env for the local LoloScan Cloud stack: database password and an
ES256 signing key (like current Supabase projects), plus anon and
service-role keys signed with it. Local development only; never commit .env."""
import json
import secrets
import time
from pathlib import Path

import jwt
from cryptography.hazmat.primitives.asymmetric import ec
from jwt.algorithms import ECAlgorithm

here = Path(__file__).parent
out = here / ".env"
if out.exists():
    raise SystemExit(".env already exists; delete it to regenerate")

key = ec.generate_private_key(ec.SECP256R1())
kid = secrets.token_hex(8)
priv = json.loads(ECAlgorithm.to_jwk(key))
priv.update({"kid": kid, "alg": "ES256", "use": "sig", "key_ops": ["sign", "verify"]})
pub = {k: v for k, v in priv.items() if k != "d"}
pub["key_ops"] = ["verify"]


def token(role: str) -> str:
    now = int(time.time())
    return jwt.encode({"role": role, "iss": "supabase", "iat": now, "exp": now + 10 * 365 * 86400}, key, "ES256", headers={"kid": kid})


env = {
    "POSTGRES_PASSWORD": secrets.token_urlsafe(24),
    "JWT_SECRET": secrets.token_urlsafe(48),
    "JWT_KEYS": json.dumps([priv]),
    "JWT_JWKS": json.dumps({"keys": [pub]}),
    "ANON_KEY": token("anon"),
    "SERVICE_ROLE_KEY": token("service_role"),
    "SITE_URL": "loloscan://login-callback",
    "API_EXTERNAL_URL": "http://localhost:54321",
}
out.write_text("".join(f"{k}='{v}'\n" for k, v in env.items()))
print(f"wrote {out}")
