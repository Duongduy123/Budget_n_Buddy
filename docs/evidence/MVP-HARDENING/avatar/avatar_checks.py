#!/usr/bin/env python3
"""HTTP verification of POST/DELETE /api/auth/me/avatar against a running backend (real Spring Security + PostgreSQL).

Usage: python -I -X utf8 avatar_checks.py <base_url> <fake_dir|-> <postgres_container|-> [--unconfigured]

* With a fake storage double (scratch profile, NOT part of the repository) <fake_dir> holds `ops.log` (one line per
  UPLOAD/DELETE the backend asked the storage to do) and `control.txt` (failure injection: fail-upload, fail-delete,
  bad-url). That mode verifies the full contract. It is a TEST DOUBLE: it proves server behaviour, NOT a real
  Cloudinary upload (NOT RUN without credentials).
* --unconfigured: runs against a backend without CLOUDINARY_* variables (expects 503 and unchanged data).
No secrets are used or printed; users are disposable and use a throwaway test password.
"""
import base64, json, os, subprocess, sys, urllib.error, urllib.request, uuid, struct, zlib

BASE = sys.argv[1].rstrip("/")
FAKE = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] != "-" else None
PG = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] != "-" else None
UNCONF = "--unconfigured" in sys.argv
R = []

JPEG = base64.b64decode("/9j/4AAQSkZJRgABAgAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAAQABADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDz+x0Lp8ldNYaF0+SulsNC6fJXT2OhdPkrTF5r5i4fzvbU/9k=")
WEBP = base64.b64decode("UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==")


def png(w, h, ihdr_only=False):
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + b"\x40\x80\xc0" * w for _ in range(h)) if not ihdr_only else b"\x00"
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")


def check(name, ok, detail=""):
    R.append((name, bool(ok)))
    print(("PASS " if ok else "FAIL ") + name + (f"  [{detail}]" if detail else ""), flush=True)


def http(method, path, body=None, headers=None):
    h = dict(headers or {})
    data = body
    if body is not None and not isinstance(body, bytes):
        data = json.dumps(body).encode()
        h.setdefault("Content-Type", "application/json")
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            t = r.read().decode()
            return r.status, (json.loads(t) if t.strip().startswith(("{", "[")) else t), r.headers
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try:
            return e.code, json.loads(t), e.headers
        except Exception:
            return e.code, t, e.headers
    except (urllib.error.URLError, ConnectionError, OSError) as e:  # server may drop the socket on an oversized body
        return 0, {"code": "CONNECTION_ABORTED", "message": str(e)}, {}


def multipart(parts):
    """parts: list of (name, filename|None, content_type|None, bytes)"""
    b = "----bbtest" + uuid.uuid4().hex
    out = b""
    for name, fn, ct, data in parts:
        out += f"--{b}\r\n".encode()
        disp = f'Content-Disposition: form-data; name="{name}"' + (f'; filename="{fn}"' if fn else "")
        out += (disp + "\r\n").encode()
        if ct:
            out += f"Content-Type: {ct}\r\n".encode()
        out += b"\r\n" + data + b"\r\n"
    out += f"--{b}--\r\n".encode()
    return out, f"multipart/form-data; boundary={b}"


def upload(tok, data, ctype="image/png", filename="a.png", part="file", extra=None):
    body, ct = multipart([(part, filename, ctype, data)])
    h = {"Content-Type": ct}
    h.update(extra or {})
    if tok:
        h["Authorization"] = "Bearer " + tok
    return http("POST", "/auth/me/avatar", body, h)


def psql(sql):
    if not PG:
        return None
    out = subprocess.run(["docker", "exec", "-i", PG, "psql", "-v", "ON_ERROR_STOP=1", "-U", "bb", "-d", "bb", "-tAc", sql], capture_output=True, text=True)
    if out.returncode != 0:
        raise RuntimeError(out.stderr[:300])
    return out.stdout.strip()


def ops():
    if not FAKE:
        return []
    p = os.path.join(FAKE, "ops.log")
    return [l.strip() for l in open(p, encoding="utf-8").read().splitlines() if l.strip()] if os.path.exists(p) else []


def control(v):
    if FAKE:
        open(os.path.join(FAKE, "control.txt"), "w").write(v)


def csrf():
    req = urllib.request.Request(BASE + "/auth/csrf")
    with urllib.request.urlopen(req) as r:
        ck = [v.split(";")[0] for v in r.headers.get_all("Set-Cookie") if v.startswith("SESSION=")][0]
        return ck, json.loads(r.read())["token"]


def register(name):
    email = f"{uuid.uuid4()}@avatar.test"
    ck, tk = csrf()
    st, d, h = http("POST", "/auth/register", {"name": name, "email": email, "password": "testPassword123"}, {"Cookie": ck, "X-XSRF-TOKEN": tk})
    assert st == 200, (st, d)
    return {"id": d["user"]["id"], "tok": d["token"], "email": email}


def me(u):
    st, d, _ = http("GET", "/auth/me", None, {"Authorization": "Bearer " + u["tok"]})
    return d


def has(lines, prefix):
    return [l for l in lines if l.startswith(prefix)]


A, B = register("Avatar A"), register("Avatar B")

if UNCONF:
    st, d, _ = upload(A["tok"], png(8, 8))
    check("U1 unconfigured: upload -> 503 AVATAR_STORAGE_NOT_CONFIGURED", st == 503 and d.get("code") == "AVATAR_STORAGE_NOT_CONFIGURED", f"{st} {d.get('code') if isinstance(d, dict) else d}")
    check("U2 unconfigured: avatar unchanged (null) and no fabricated URL", me(A).get("avatarUrl") is None)
    st, d, _ = http("DELETE", "/auth/me/avatar", None, {"Authorization": "Bearer " + A["tok"]})
    check("U3 unconfigured: DELETE is idempotent 200 avatarUrl null", st == 200 and d.get("avatarUrl") is None, str(st))
    st, d, _ = upload(A["tok"], b"not an image", "image/png")
    check("U4 unconfigured: 503 even for invalid input (checked first, file never read)", st == 503, str(st))
    st, d, _ = upload(None, png(8, 8))
    check("U5 anonymous upload -> 401", st == 401, str(st))
    st, d, _ = http("PUT", "/auth/me", {"avatarUrl": "https://evil.example/x.png"}, {"Authorization": "Bearer " + A["tok"]})
    check("U6 PUT /auth/me with arbitrary avatarUrl: 200 and ignored", st == 200 and me(A).get("avatarUrl") is None, str(st))
    st, d, _ = http("GET", "/health")
    check("U7 application started and healthy without CLOUDINARY_*", st == 200, str(st))
    bad = [n for n, ok in R if not ok]
    print(f"\nSUMMARY {len(R) - len(bad)}/{len(R)} PASS; FAIL: {bad}")
    sys.exit(1 if bad else 0)

# ---------------------------------------------------------------- configured (fake storage double) mode
control("")
st, d, _ = upload(None, png(8, 8))
check("1 anonymous upload -> 401", st == 401, str(st))
st, d, _ = upload("garbage-token", png(8, 8))
check("2 invalid Bearer -> 401 (no fallback identity)", st == 401, str(st))

# session-cookie user: CSRF on multipart
ck, tk = csrf()
st, d, h = http("POST", "/auth/login", {"email": A["email"], "password": "testPassword123"}, {"Cookie": ck, "X-XSRF-TOKEN": tk})
sess = [v.split(";")[0] for v in h.get_all("Set-Cookie") if v.startswith("SESSION=")][0]
st, tk2, _ = http("GET", "/auth/csrf", None, {"Cookie": sess})
body, ct = multipart([("file", "a.png", "image/png", png(8, 8))])
st, d, _ = http("POST", "/auth/me/avatar", body, {"Cookie": sess, "Content-Type": ct})
check("3 session cookie, multipart without CSRF token -> 403", st == 403, str(st))
st, d, _ = http("POST", "/auth/me/avatar", body, {"Cookie": sess, "Content-Type": ct, "X-XSRF-TOKEN": "wrong"})
check("3b session cookie with wrong CSRF token -> 403", st == 403, str(st))
check("3c rejected requests had no effect (no upload, avatar null)", not has(ops(), "UPLOAD") and me(A).get("avatarUrl") is None)
body, ct = multipart([("file", "a.png", "image/png", png(8, 8))])
st, d, _ = http("POST", "/auth/me/avatar", body, {"Cookie": sess, "Content-Type": ct, "X-XSRF-TOKEN": tk2["token"]})
check("3d session cookie + valid CSRF token -> 200", st == 200 and (d or {}).get("avatarUrl", "").startswith("https://"), f"{st} {str(d)[:100]}")
st, d, _ = http("DELETE", "/auth/me/avatar", None, {"Authorization": "Bearer " + A["tok"]})
control("")
open(os.path.join(FAKE, "ops.log"), "w").close() if FAKE else None

# valid formats
urls = {}
for label, data, ctype, fn in (("JPEG", JPEG, "image/jpeg", "a.jpg"), ("PNG", png(32, 24), "image/png", "a.png"), ("WebP", WEBP, "image/webp", "a.webp")):
    st, d, _ = upload(A["tok"], data, ctype, fn)
    ok = st == 200 and d.get("avatarUrl", "").startswith("https://") and "avatarPublicId" not in json.dumps(d) and "public" not in json.dumps(d).lower()
    check(f"4 valid {label} -> 200, https avatarUrl, no public id leaked", ok, f"{st} {str(d)[:90]}")
    urls[label] = d.get("avatarUrl")
check("4b each replacement produced a different URL (cache busting)", len(set(urls.values())) == 3, "")
pid = psql(f"select avatar_public_id from users where id={A['id']}")
check("4c DB public id is in the user's namespace", pid and pid.startswith(f"budgetbuddy/avatars/user-{A['id']}-"), str(pid))
check("4d replacements deleted exactly the previous assets (2 deletes, each earlier id, never the current)",
      len(has(ops(), "DELETE ")) == 2 and not any(pid in l for l in has(ops(), "DELETE ")), str(ops()[-3:]))
current = me(A).get("avatarUrl")
check("4e GET /auth/me returns the persisted avatarUrl", current == urls["WebP"], "")

# extension/MIME handling
before = len(has(ops(), "UPLOAD"))
st, d, _ = upload(A["tok"], png(8, 8), "image/png", "photo.jpg")
check("5 PNG bytes named .jpg with image/png -> 200 (extension ignored, bytes decide)", st == 200, str(st))
st, d, _ = upload(A["tok"], png(8, 8), "image/jpeg", "a.jpg")
check("5b PNG bytes declared image/jpeg -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", f"{st}")
st, d, _ = upload(A["tok"], b"<html><script>alert(1)</script></html>", "image/png", "a.png")
check("5c HTML bytes declared image/png -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE")
st, d, _ = upload(A["tok"], b"GIF89a\x01\x00\x01\x00\x80\x00\x00", "image/gif", "a.gif")
check("5d GIF -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE")
st, d, _ = upload(A["tok"], b"", "image/png", "a.png")
check("5e empty file -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", str(st))
st, d, _ = upload(A["tok"], png(8, 8), "application/octet-stream", "a.bin")
check("5f PNG bytes as application/octet-stream -> 200 (bytes decide)", st == 200, str(st))
st, d, _ = upload(A["tok"], png(8, 8), "image/png", "a.png", part="avatar")
check("5g wrong part name -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", f"{st}")
st, d, _ = http("POST", "/auth/me/avatar", {"file": "x"}, {"Authorization": "Bearer " + A["tok"]})
check("5h JSON (non-multipart) body -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", f"{st} {str(d)[:80]}")
st, d, _ = http("POST", "/auth/me/avatar", None, {"Authorization": "Bearer " + A["tok"]})
check("5i empty POST -> 400 INVALID_IMAGE", st == 400, f"{st}")
st, d, _ = http("POST", "/auth/me/avatar?avatarUrl=https://evil.example/x.png", None, {"Authorization": "Bearer " + A["tok"]})
check("5j remote URL is not an input -> 400, avatar unchanged", st == 400 and me(A).get("avatarUrl", "").startswith("https://res.cloudinary.com/fake-cloud/"), f"{st}")
uploads_after_valid = len(has(ops(), "UPLOAD")) - before
check("5k only the two valid uploads reached the storage", uploads_after_valid == 2, str(uploads_after_valid))

# limits
mark = len(has(ops(), "UPLOAD"))
keep = me(A)["avatarUrl"]
st, d, _ = upload(A["tok"], JPEG + b"\x00" * (5 * 1024 * 1024 + 1 - len(JPEG)), "image/jpeg", "big.jpg")
check("6 oversize bytes (5 MiB + 1) -> 413 IMAGE_TOO_LARGE", st == 413 and d.get("code") == "IMAGE_TOO_LARGE", f"{st} {str(d)[:80]}")
st, d, _ = upload(A["tok"], JPEG + b"\x00" * (20 * 1024 * 1024), "image/jpeg", "huge.jpg")
check("6b 20 MiB upload -> 413 IMAGE_TOO_LARGE (multipart limit)", st == 413 and d.get("code") == "IMAGE_TOO_LARGE", f"{st} {str(d)[:80]}")
st, d, _ = upload(A["tok"], JPEG + b"\x00" * (5 * 1024 * 1024 - len(JPEG) - 1000), "image/jpeg", "edge.jpg")
check("6c just under 5 MiB (valid JPEG + padding) accepted -> 200", st == 200, f"{st} {str(d)[:80]}")
mark += 1
keep = me(A)["avatarUrl"]
st, d, _ = upload(A["tok"], png(4097, 1), "image/png", "wide.png")
check("6d PNG 4097x1 -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", str(st))
st, d, _ = upload(A["tok"], png(4096, 2), "image/png", "ok.png")
check("6e PNG 4096x2 (limit) -> 200", st == 200, str(st))
mark += 1
keep = me(A)["avatarUrl"]
bomb = bytearray(png(8, 8))
bomb[16:24] = struct.pack(">II", 60000, 60000)
bomb[29:33] = struct.pack(">I", zlib.crc32(bytes(bomb[12:29])) & 0xFFFFFFFF)
st, d, _ = upload(A["tok"], bytes(bomb), "image/png", "bomb.png")
check("6f decompression-bomb PNG header 60000x60000 -> 400 before decode/upload", st == 400 and d.get("code") == "INVALID_IMAGE", str(st))
st, d, _ = upload(A["tok"], png(64, 64)[:-40], "image/png", "trunc.png")
check("6g truncated PNG -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", str(st))
st, d, _ = upload(A["tok"], JPEG[: len(JPEG) // 2], "image/jpeg", "trunc.jpg")
check("6h truncated JPEG -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", str(st))
st, d, _ = upload(A["tok"], WEBP[:-4], "image/webp", "trunc.webp")
check("6i truncated WebP -> 400 INVALID_IMAGE", st == 400 and d.get("code") == "INVALID_IMAGE", str(st))
check("6j every rejected upload left the avatar unchanged and never reached storage", me(A)["avatarUrl"] == keep and len(has(ops(), "UPLOAD")) == mark, f"{len(has(ops(), 'UPLOAD'))} vs {mark}")

# upstream failure keeps the avatar
dels = len(has(ops(), "DELETE "))
control("fail-upload")
st, d, _ = upload(A["tok"], png(8, 8), "image/png", "a.png")
check("7 storage failure -> 502 AVATAR_UPLOAD_FAILED", st == 502 and d.get("code") == "AVATAR_UPLOAD_FAILED", f"{st}")
check("7b failure kept the previous avatar and deleted nothing", me(A)["avatarUrl"] == keep and len(has(ops(), "DELETE ")) == dels)
control("bad-url")
st, d, _ = upload(A["tok"], png(8, 8), "image/png", "a.png")
check("7c non-HTTPS URL from storage is refused (502) and the asset cleaned up", st == 502 and me(A)["avatarUrl"] == keep and len(has(ops(), "DELETE ")) == dels + 1, f"{st}")
control("")

# persistence failure after a successful remote upload -> new asset deleted, old kept
pid_old = psql(f"select avatar_public_id from users where id={A['id']}")
if PG:
    psql("CREATE OR REPLACE FUNCTION beb_block_avatar() RETURNS trigger AS $$ BEGIN RAISE EXCEPTION 'simulated persistence failure'; END $$ LANGUAGE plpgsql")
    psql("CREATE TRIGGER beb_block BEFORE UPDATE OF avatar_public_id ON users FOR EACH ROW WHEN (NEW.avatar_public_id IS DISTINCT FROM OLD.avatar_public_id) EXECUTE FUNCTION beb_block_avatar()")
    n_up, n_del = len(has(ops(), "UPLOAD")), len(has(ops(), "DELETE "))
    st, d, _ = upload(A["tok"], png(8, 8), "image/png", "a.png")
    new_ops = ops()
    new_uploaded = has(new_ops, "UPLOAD")[-1].split()[1] if len(has(new_ops, "UPLOAD")) > n_up else None
    check("8 persistence failure -> 500 AVATAR_PERSISTENCE_FAILED", st == 500 and d.get("code") == "AVATAR_PERSISTENCE_FAILED", f"{st} {str(d)[:80]}")
    check("8b the newly uploaded asset was deleted; the old avatar/public id kept and NOT deleted",
          new_uploaded and any(l == f"DELETE {new_uploaded}" for l in new_ops) and me(A)["avatarUrl"] == keep
          and psql(f"select avatar_public_id from users where id={A['id']}") == pid_old and not any(l == f"DELETE {pid_old}" for l in new_ops), str(new_ops[-2:]))
    psql("DROP TRIGGER beb_block ON users")
    psql("DROP FUNCTION beb_block_avatar()")

# replacement when delete of the old asset fails: request still succeeds
control("fail-delete")
st, d, _ = upload(A["tok"], png(10, 10), "image/png", "a.png")
check("9 replacement succeeds even when deleting the old asset fails (orphan logged, not an error)", st == 200 and d["avatarUrl"] != keep, str(st))
control("")

# isolation
a_before = me(A)["avatarUrl"]
st, d, _ = upload(B["tok"], png(12, 12), "image/png", "b.png")
check("10 B uploads own avatar -> 200", st == 200)
check("10b A's avatar untouched by B's upload; B's URL differs", me(A)["avatarUrl"] == a_before and me(B)["avatarUrl"] != a_before)
if PG:
    a_pid = psql(f"select avatar_public_id from users where id={A['id']}")
    try:
        psql(f"update users set avatar_public_id='{a_pid}' where id={B['id']}")
        check("10c unique index forbids two users sharing one asset", False, "update unexpectedly succeeded")
    except RuntimeError:
        check("10c unique index forbids two users sharing one asset", True)
    foreign = f"budgetbuddy/avatars/user-{A['id']}-0000000000000000"
    psql(f"update users set avatar_public_id='{foreign}' where id={B['id']}")
    n = len(has(ops(), "DELETE "))
    st, d, _ = upload(B["tok"], png(14, 14), "image/png", "b.png")
    check("10d B replacing an avatar whose stored id lies in A's namespace NEVER deletes that foreign asset", st == 200 and not any(l == f"DELETE {foreign}" for l in ops()), str(ops()[-2:]))
st, d, _ = http("DELETE", "/auth/me/avatar", None, {"Authorization": "Bearer " + B["tok"]})
check("10e A's avatar still intact after B's removal", me(A)["avatarUrl"] == a_before)

# removal
a_pid = psql(f"select avatar_public_id from users where id={A['id']}") if PG else None
st, d, _ = http("DELETE", "/auth/me/avatar", None, {"Authorization": "Bearer " + A["tok"]})
check("11 removal -> 200 avatarUrl null", st == 200 and d.get("avatarUrl") is None, str(st))
check("11b removal cleared the DB reference and deleted the asset", (not PG or psql(f"select coalesce(avatar_public_id,'-')||'|'||coalesce(avatar_url,'-') from users where id={A['id']}") == "-|-") and (not a_pid or f"DELETE {a_pid}" in ops()))
n = len(ops())
st, d, _ = http("DELETE", "/auth/me/avatar", None, {"Authorization": "Bearer " + A["tok"]})
check("11c second removal idempotent: 200, no storage call", st == 200 and len(ops()) == n, str(st))
st, d, _ = upload(A["tok"], png(8, 8), "image/png", "a.png")
control("fail-delete")
st, d, _ = http("DELETE", "/auth/me/avatar", None, {"Authorization": "Bearer " + A["tok"]})
check("11d removal succeeds locally even if the remote delete fails", st == 200 and d.get("avatarUrl") is None, str(st))
control("")

# legacy value and PUT
if PG:
    psql(f"update users set avatar_url='https://legacy.example/old.png', avatar_public_id=NULL where id={A['id']}")
st, d, _ = http("PUT", "/auth/me", {"avatarUrl": "https://evil.example/x.png", "name": "Avatar A2"}, {"Authorization": "Bearer " + A["tok"]})
check("12 PUT /auth/me avatarUrl ignored (200), other fields still saved", st == 200 and d.get("name") == "Avatar A2" and d.get("avatarUrl") != "https://evil.example/x.png", f"{st} {d.get('avatarUrl')}")
n = len(has(ops(), "DELETE "))
st, d, _ = upload(A["tok"], png(9, 9), "image/png", "a.png")
check("12b replacing a legacy (no public id) avatar succeeds and deletes nothing remote", st == 200 and len(has(ops(), "DELETE ")) == n, str(st))

# account closure
c_pid = psql(f"select avatar_public_id from users where id={A['id']}") if PG else None
st, d, _ = http("DELETE", f"/auth/users/{A['id']}", None, {"Authorization": "Bearer " + A["tok"]})
check("13 account closure -> 204", st == 204, f"{st} {str(d)[:80]}")
check("13b closure deleted the user's asset and cleared the reference", (not c_pid or f"DELETE {c_pid}" in ops()) and (not PG or psql(f"select coalesce(avatar_public_id,'-') from users where id={A['id']}") == "-"))

bad = [n for n, ok in R if not ok]
print(f"\nSUMMARY {len(R) - len(bad)}/{len(R)} PASS; FAIL: {bad}")
sys.exit(1 if bad else 0)
