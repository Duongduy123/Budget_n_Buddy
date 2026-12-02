#!/usr/bin/env python3
"""Structural check of an exported Budget&Buddy OpenAPI document (JSON). Exit 0 = pass, 1 = fail.
Usage: python docs/api/check_openapi.py <openapi.json> [--committed docs/api/openapi.json]
Meant for CI (see docs/HARDENING_SHARED_INTERFACE.md section 3). No network, no secrets."""
import json
import sys

REQUIRED_SCHEMES = {"bearerAuth", "sessionCookie", "csrfToken"}
REQUIRED_PATHS = ["/api/auth/login", "/api/auth/csrf", "/api/auth/me/avatar", "/api/finance/statistics",
                  "/api/group-budgets", "/api/debts/{id}/payments", "/api/transactions", "/api/notifications"]
MIN_OPERATIONS = 140


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def canonical(doc):
    return json.dumps(doc, sort_keys=True, ensure_ascii=False)


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    doc = load(argv[1])
    problems = []
    if not str(doc.get("openapi", "")).startswith("3."):
        problems.append("not an OpenAPI 3.x document")
    paths = doc.get("paths", {})
    ops = [(m.upper(), p, o) for p, v in paths.items() for m, o in v.items() if m in ("get", "post", "put", "patch", "delete")]
    if len(ops) < MIN_OPERATIONS:
        problems.append(f"only {len(ops)} operations (expected >= {MIN_OPERATIONS})")
    for m, p, o in ops:
        if not o.get("summary"):
            problems.append(f"operation without summary: {m} {p}")
    missing = REQUIRED_SCHEMES - set(doc.get("components", {}).get("securitySchemes", {}))
    if missing:
        problems.append(f"missing security schemes: {sorted(missing)}")
    for p in REQUIRED_PATHS:
        if p not in paths:
            problems.append(f"missing path: {p}")
    avatar = paths.get("/api/auth/me/avatar", {}).get("post", {})
    if "multipart/form-data" not in json.dumps(avatar):
        problems.append("avatar upload is not documented as multipart/form-data")
    for s in doc.get("servers", []):
        if str(s.get("url", "")).startswith(("http://", "https://")):
            problems.append(f"hard-coded server host in document: {s.get('url')}")
    public = {(m, p) for m, p, o in ops if o.get("security") == []}
    for need in [("POST", "/api/auth/login"), ("POST", "/api/auth/register"), ("GET", "/api/auth/csrf"), ("GET", "/api/health")]:
        if need not in public:
            problems.append(f"{need[0]} {need[1]} must be documented as public (security: [])")
    if "--committed" in argv:
        committed = load(argv[argv.index("--committed") + 1])
        if canonical(committed) != canonical(doc):
            problems.append("exported document differs from the committed docs/api/openapi.json: re-export and commit")
    for line in problems:
        print("FAIL", line)
    print(f"{len(ops)} operations, {len(paths)} paths: {'FAIL' if problems else 'OK'}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
