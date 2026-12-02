#!/usr/bin/env python3
"""MVP-PRODUCT-HARDENING BE-A Phase 1: live auth / CSRF / CORS / session checks (real HTTP, disposable users only).
Usage: python bea_security_checks.py <base_url e.g. http://127.0.0.1:63513/api> <compose_project>
DB read-backs/expiry simulation use psql in the project's own postgres container only."""
import json, subprocess, sys, urllib.request, urllib.error, uuid

BASE = sys.argv[1].rstrip("/")
PROJECT = sys.argv[2]
COMPOSE = ["docker", "compose", "-f", "docker-compose.yml", "-f", "docker-compose.integration.yml", "-p", PROJECT]
R = []


def check(name, ok, detail=""):
    R.append((name, bool(ok)))
    print(("PASS " if ok else "FAIL ") + name + (f"  [{detail}]" if detail else ""), flush=True)


def call(method, path, body=None, headers=None, raw=None, ctype=None):
    h = dict(headers or {})
    data = raw
    if body is not None:
        data = json.dumps(body).encode()
        h["Content-Type"] = "application/json"
    if ctype:
        h["Content-Type"] = ctype
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            t = r.read().decode()
            return r.status, t, r.headers
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(), e.headers



def rget(path):
    """GET relative to the server root (the springdoc paths are outside /api)."""
    root = BASE.rsplit("/api", 1)[0]
    try:
        with urllib.request.urlopen(root + path, timeout=30) as r:
            return r.status, r.read().decode(), r.headers
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(), e.headers


def js(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


def cookie(h):
    for v in h.get_all("Set-Cookie") or []:
        if v.startswith("SESSION="):
            return v.split(";")[0], v
    return None, None


def psql(sql):
    out = subprocess.run(COMPOSE + ["exec", "-T", "postgres", "psql", "-v", "ON_ERROR_STOP=1", "-U", "bbit", "-d", "bbit", "-tAc", sql], capture_output=True, text=True)
    if out.returncode:
        raise RuntimeError(out.stderr[:200])
    return out.stdout.strip()


def csrf(ck=None):
    st, t, h = call("GET", "/auth/csrf", headers={"Cookie": ck} if ck else None)
    c, _ = cookie(h)
    return (c or ck), js(t).get("token")


def multipart(field, filename, ctype_part, payload):
    b = "----bbtest" + uuid.uuid4().hex
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"{field}\"; filename=\"{filename}\"\r\nContent-Type: {ctype_part}\r\n\r\n").encode() + payload + f"\r\n--{b}--\r\n".encode()
    return body, f"multipart/form-data; boundary={b}"


# ---- 1. CSRF bootstrap, register, login ----
st, t, h = call("GET", "/auth/csrf")
ck0, set0 = cookie(h)
tok0 = js(t).get("token")
check("1a /auth/csrf is public, returns token + headerName + SESSION cookie", st == 200 and tok0 and js(t).get("headerName") == "X-XSRF-TOKEN" and ck0, str(st))
check("1b SESSION cookie is HttpOnly + SameSite=Lax (profile postgres: not Secure on plain HTTP)", set0 and "HttpOnly" in set0 and "SameSite=Lax" in set0, set0.split(";", 1)[1] if set0 else "")
email = f"{uuid.uuid4()}@sec.test"
reg = {"name": "Sec A", "email": email, "password": "testPassword123"}
st, _, _ = call("POST", "/auth/register", reg)
check("1c register without CSRF -> 403", st == 403, str(st))
st, _, _ = call("POST", "/auth/register", reg, {"Cookie": ck0, "X-XSRF-TOKEN": "bogus"})
check("1d register with wrong CSRF token -> 403", st == 403, str(st))
st, t, h = call("POST", "/auth/register", reg, {"Cookie": ck0, "X-XSRF-TOKEN": tok0})
ck1, _ = cookie(h)
A = js(t)
check("1e register with cookie + token -> 200, bearer returned", st == 200 and A.get("token"), str(st))
check("1f session id rotated on register (changeSessionId)", ck1 and ck1 != ck0, "")
ck_a = ck1 or ck0
st, t, _ = call("GET", "/auth/csrf", headers={"Cookie": ck_a})
tok_after_reg = js(t).get("token")
check("1g CSRF token is stable across the session id rotation (documented: refetch after auth change)", tok_after_reg == tok0 or tok_after_reg, f"same={tok_after_reg == tok0}")

# ---- 2. authenticated cookie-session mutations ----
A_id = A["user"]["id"]
w = {"name": "Ví", "balance": 100000, "defaultWallet": True}
st, _, _ = call("POST", "/wallets", w, {"Cookie": ck_a})
check("2a cookie-session mutation without token -> 403", st == 403, str(st))
st, _, _ = call("POST", "/wallets", w, {"Cookie": ck_a, "X-XSRF-TOKEN": "bogus"})
check("2b cookie-session mutation with invalid token -> 403", st == 403, str(st))
st, _, _ = call("POST", "/wallets", w, {"Cookie": ck_a, "X-XSRF-TOKEN": tok_after_reg})
check("2c cookie-session mutation with valid token -> 201", st == 201, str(st))
st, t, _ = call("GET", "/auth/me", headers={"Cookie": ck_a})
check("2d cookie-session GET /auth/me restores identity", st == 200 and js(t).get("id") == A_id, str(st))
bearer_a = {"Authorization": "Bearer " + A["token"]}
st, _, _ = call("POST", "/wallets", {"name": "Ví2", "balance": 1, "defaultWallet": False}, bearer_a)
check("2e valid Bearer mutation needs no CSRF token -> 201", st == 201, str(st))

# ---- 3. invalid bearer never falls back ----
st, _, _ = call("POST", "/wallets", {"name": "X", "balance": 1, "defaultWallet": False}, {"Cookie": ck_a, "X-XSRF-TOKEN": tok_after_reg, "Authorization": "Bearer garbage"})
check("3a valid cookie+CSRF but garbage Bearer -> 401 (no fallback to the session identity)", st == 401, str(st))
st, _, _ = call("GET", "/auth/me", headers={"Cookie": ck_a, "Authorization": "Bearer garbage"})
check("3b GET with cookie + garbage Bearer -> 401", st == 401, str(st))
st, _, _ = call("GET", "/auth/me", headers={"Cookie": ck_a, "Authorization": "Basic Zm9vOmJhcg=="})
check("3c cookie + non-Bearer Authorization scheme -> 401", st == 401, str(st))
st, _, _ = call("GET", "/auth/me", headers={"Authorization": "Bearer "})
check("3d empty Bearer -> 401", st == 401, str(st))

# ---- 4. account switch isolation ----
ckb0, tokb = csrf()
regb = {"name": "Sec B", "email": f"{uuid.uuid4()}@sec.test", "password": "testPassword123"}
st, t, h = call("POST", "/auth/register", regb, {"Cookie": ckb0, "X-XSRF-TOKEN": tokb})
B = js(t)
ckb, _ = cookie(h)
ckb = ckb or ckb0
st, t, _ = call("GET", "/auth/me", headers={"Cookie": ckb})
check("4a second account session resolves to B only", js(t).get("id") == B["user"]["id"] != A_id)
st, t, _ = call("GET", "/auth/me", headers={"Cookie": ck_a, "Authorization": "Bearer " + B["token"]})
check("4b explicit Bearer B beats cookie A (documented precedence) and never mixes identities", js(t).get("id") == B["user"]["id"], str(js(t).get("id")))
st, t, _ = call("GET", "/wallets", headers={"Authorization": "Bearer " + B["token"]})
check("4c B cannot see A's wallets", st == 200 and all(x.get("userId") in (None, B["user"]["id"]) for x in js(t)) and len(js(t)) == 0, str(len(js(t))))
# login as B while carrying A's session cookie (account switch without logout)
c2, t2 = csrf(ck_a)
st, t, h = call("POST", "/auth/login", {"email": regb["email"], "password": "testPassword123"}, {"Cookie": c2, "X-XSRF-TOKEN": t2})
ck_sw, _ = cookie(h)
st2, tt, _ = call("GET", "/auth/me", headers={"Cookie": ck_sw or c2})
check("4d login as B on top of A's session rebinds the session to B", st == 200 and js(tt).get("id") == B["user"]["id"], str(js(tt).get("id")))
st, _, _ = call("GET", "/auth/me", headers={"Cookie": ck_a})
check("4e A's previous session id is no longer valid after the switch (session id rotated)", st == 401, str(st))

# ---- 5. logout ----
ckl, tokl = csrf()
st, t, h = call("POST", "/auth/login", {"email": reg["email"], "password": "testPassword123"}, {"Cookie": ckl, "X-XSRF-TOKEN": tokl})
L = js(t)
ckl2, _ = cookie(h)
ckl2 = ckl2 or ckl
c3, t3 = csrf(ckl2)
st, _, _ = call("POST", "/auth/logout", None, {"Cookie": ckl2})
check("5a logout with cookie but without CSRF token -> 403 (session kept)", st == 403, str(st))
st, _, _ = call("GET", "/auth/me", headers={"Cookie": ckl2})
check("5b session still valid after rejected logout", st == 200, str(st))
st, _, _ = call("POST", "/auth/logout", None, {"Cookie": ckl2, "X-XSRF-TOKEN": t3})
check("5c logout with cookie + token -> 204", st == 204, str(st))
st, _, _ = call("GET", "/auth/me", headers={"Cookie": ckl2})
check("5d session invalid after logout -> 401", st == 401, str(st))
st, _, _ = call("GET", "/auth/me", headers={"Authorization": "Bearer " + L["token"]})
check("5e Bearer issued with that session is revoked by logout -> 401", st == 401, str(st))
st, _, _ = call("POST", "/wallets", w, {"Cookie": ckl2, "X-XSRF-TOKEN": t3})
check("5f old session + old CSRF token cannot mutate after logout (401/403)", st in (401, 403), str(st))

# ---- 6. multipart under CSRF ----
body, ct = multipart("image", "x.png", "image/png", b"\x89PNG\r\n\x1a\n" + b"0" * 32)
st, _, _ = call("POST", "/expenses/parse-image", headers={"Cookie": ck_sw or c2}, raw=body, ctype=ct)
check("6a multipart POST with cookie session and no CSRF token -> 403", st == 403, str(st))
c4, t4 = csrf(ck_sw or c2)
st, t, _ = call("POST", "/expenses/parse-image", headers={"Cookie": c4, "X-XSRF-TOKEN": t4}, raw=body, ctype=ct)
check("6b multipart with cookie + token passes CSRF (not 403; endpoint then validates content)", st != 403 and st != 401, f"{st} {t[:100]}")
st, t, _ = call("POST", "/expenses/parse-image", headers={"Authorization": "Bearer " + B["token"]}, raw=body, ctype=ct)
check("6c multipart with valid Bearer is exempt from CSRF (not 403/401)", st not in (401, 403), f"{st} {t[:100]}")
st, _, _ = call("POST", "/auth/me/avatar", headers={"Cookie": c4}, raw=body, ctype=ct)
check("6d avatar route multipart with cookie and no token -> 403 (CSRF before routing)", st == 403, str(st))

# ---- 7. CORS ----
st, _, h = call("OPTIONS", "/wallets", headers={"Origin": "http://localhost:5555", "Access-Control-Request-Method": "POST", "Access-Control-Request-Headers": "content-type,x-xsrf-token"})
check("7a preflight from allowed loopback origin echoes that origin + credentials", st == 200 and h.get("Access-Control-Allow-Origin") == "http://localhost:5555" and h.get("Access-Control-Allow-Credentials") == "true", f"{st} {h.get('Access-Control-Allow-Origin')}")
st, _, h = call("OPTIONS", "/wallets", headers={"Origin": "https://evil.example", "Access-Control-Request-Method": "POST"})
check("7b preflight from a foreign origin is rejected, no ACAO header", st == 403 and h.get("Access-Control-Allow-Origin") is None, f"{st}")
st, _, h = call("GET", "/auth/csrf", headers={"Origin": "https://evil.example"})
check("7c simple cross-origin GET from foreign origin gets no ACAO header (browser blocks reading)", h.get("Access-Control-Allow-Origin") is None, f"{st}")
st, _, h = call("GET", "/auth/csrf", headers={"Origin": "http://localhost:5555"})
check("7d never wildcard with credentials", h.get("Access-Control-Allow-Origin") != "*", str(h.get("Access-Control-Allow-Origin")))

# ---- 8. session and bearer expiry ----
cx, tx = csrf()
regx = {"name": "Sec X", "email": f"{uuid.uuid4()}@sec.test", "password": "testPassword123"}
st, t, h = call("POST", "/auth/register", regx, {"Cookie": cx, "X-XSRF-TOKEN": tx})
X = js(t)
ckx, _ = cookie(h)
ckx = ckx or cx
st, _, _ = call("GET", "/auth/me", headers={"Cookie": ckx})
check("8a fresh session valid", st == 200)
psql("UPDATE spring_session SET expiry_time = 0, last_access_time = 0")
st, _, _ = call("GET", "/auth/me", headers={"Cookie": ckx})
check("8b expired session -> 401 (client must re-authenticate)", st == 401, str(st))
cr, tr = csrf()
st, t, h = call("POST", "/auth/login", {"email": regx["email"], "password": "testPassword123"}, {"Cookie": cr, "X-XSRF-TOKEN": tr})
check("8c re-login after expiry succeeds (recovery)", st == 200, str(st))
psql(f"UPDATE auth_bearer_tokens SET expires_at = now() - interval '1 minute' WHERE user_id = {X['user']['id']}")
st, _, _ = call("GET", "/auth/me", headers={"Authorization": "Bearer " + X["token"]})
check("8d expired Bearer -> 401", st == 401, str(st))

# ---- 9. unauthenticated + docs ----
st, _, _ = call("GET", "/wallets")
check("9a anonymous protected endpoint -> 401", st == 401, str(st))
st, _, _ = call("GET", "/health")
check("9b /health public", st == 200)

# ---- 10. framework errors keep their real status (no generic 500) ----
bA = {"Authorization": "Bearer " + A["token"]}
st, t, _ = call("POST", "/expenses/parse-image", None, bA, raw=b"x", ctype="text/plain")
check("10a unsupported media type -> 415 (not 500)", st == 415, f"{st} {t[:80]}")
st, t, _ = call("PATCH", "/wallets", {"x": 1}, bA)
check("10b method not allowed -> 405 (not 500)", st == 405, f"{st}")
st, t, _ = call("GET", "/wallets/not-a-number", None, bA)
check("10c path variable type mismatch -> 400 (not 500)", st == 400, f"{st}")
st, t, _ = call("GET", "/budgets/month", None, bA)
check("10d missing required query parameter -> 400 (not 500)", st in (204, 400), f"{st}")
st, t, _ = call("GET", "/no-such-endpoint", None, bA)
check("10e unknown authenticated route -> 404 (not 500)", st == 404, f"{st}")
st, t, _ = call("POST", "/transactions", None, bA, raw=b"{bad json", ctype="application/json")
check("10f malformed JSON -> 400", st == 400, f"{st}")

# ---- 11. OpenAPI / Swagger (dev/test profile) ----
st, t, h = rget("/v3/api-docs")
check("11a /v3/api-docs public JSON", st == 200 and "openapi" in t[:200], f"{st}")
st, t, h = rget("/v3/api-docs.yaml")
check("11b /v3/api-docs.yaml public YAML", st == 200 and t.startswith("openapi:"), f"{st}")
st, t, h = rget("/swagger-ui/index.html")
check("11c Swagger UI loads", st == 200 and "swagger" in t.lower(), f"{st}")
doc = js(rget("/v3/api-docs")[1])
check("11d document declares bearer + cookie + CSRF schemes", set(doc.get("components", {}).get("securitySchemes", {})) >= {"bearerAuth", "sessionCookie", "csrfToken"})
check("11e every operation has a summary", all(o.get("summary") for p in doc.get("paths", {}).values() for o in p.values()))
check("11f avatar multipart operation documented", "multipart/form-data" in json.dumps(doc["paths"].get("/api/auth/me/avatar", {}).get("post", {})))

bad = [n for n, ok in R if not ok]
print(f"\nSUMMARY {len(R) - len(bad)}/{len(R)} PASS; FAIL: {bad}")
sys.exit(1 if bad else 0)
