#!/usr/bin/env python3
"""GB-05S Layer-2 smoke test: real HTTP against the real application container (docker-compose.integration.yml).

Usage: python smoke.py <base_url> <phase>   phase = main | restart | release
DB effects are read with `docker compose ... exec postgres psql`. Test-only disposable credentials; no secrets printed.
"""
import json, os, pathlib, re, subprocess, sys, time, urllib.request, urllib.error, uuid
MIGRATION_VERSIONS = sorted(int(re.match(r"V(\d+)__", p.name).group(1)) for p in (pathlib.Path(__file__).resolve().parents[2] / "backend/src/main/resources/db/migration").glob("V*__*.sql"))
EXPECTED_FLYWAY = f"{len(MIGRATION_VERSIONS)}:{max(MIGRATION_VERSIONS)}"

BASE = sys.argv[1].rstrip("/")
PHASE = sys.argv[2]
PROJECT = os.environ["BBIT_PROJECT"]  # unique per run, supplied by run.sh (never a shared fixed name)
DOCKER = os.environ.get("BBIT_DOCKER", "docker")
COMPOSE = [DOCKER, "compose", "-f", "docker-compose.yml", "-f", "docker-compose.integration.yml", "-p", PROJECT]
STATE = os.environ["BBIT_STATE"]  # per-run, owner-only directory removed by run.sh


class DbError(RuntimeError):
    pass
results = []


def check(name, ok, detail=""):
    results.append((name, bool(ok)))
    print(("PASS " if ok else "FAIL ") + name + (f"  [{detail}]" if detail else ""), flush=True)


def http(method, path, body=None, headers=None):
    data = None if body is None else json.dumps(body).encode()
    h = {"Content-Type": "application/json"} if body is not None else {}
    h.update(headers or {})
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, r.read().decode(), r.headers
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(), e.headers


def js(text):
    try:
        return json.loads(text)
    except Exception:
        return {}


def cookie_of(headers):
    for v in headers.get_all("Set-Cookie") or []:
        if v.startswith("SESSION="):
            return v.split(";")[0]
    return None


def psql(sql):
    """Runs a query in the project's postgres container. Any failure raises: a failed query can never yield a passing comparison."""
    out = subprocess.run(COMPOSE + ["exec", "-T", "postgres", "psql", "-v", "ON_ERROR_STOP=1", "-U", "bbit", "-d", "bbit", "-tAc", sql],
                         capture_output=True, text=True)
    if out.returncode != 0:
        raise DbError(f"psql exited {out.returncode}: {out.stderr.strip()[:200]}")
    value = out.stdout.strip()
    if value == "":
        raise DbError("psql returned no value")
    return value


def auth(token):
    return {"Authorization": "Bearer " + token}


def csrf_session():
    st, body, hd = http("GET", "/api/auth/csrf")
    return cookie_of(hd), js(body).get("token")


def register(name):
    email = f"{uuid.uuid4()}@smoke.test"
    cookie, token = csrf_session()
    st, body, hd = http("POST", "/api/auth/register", {"name": name, "email": email, "password": "testPassword123"},
                        {"Cookie": cookie, "X-XSRF-TOKEN": token})
    data = js(body)
    return {"id": data["user"]["id"], "email": email, "token": data["token"], "cookie": cookie_of(hd) or cookie, "csrf": token}


def wait_health(timeout=int(os.environ.get("BBIT_HEALTH_TIMEOUT", "90"))):
    end = time.time() + timeout
    while time.time() < end:
        try:
            if http("GET", "/api/health")[0] == 200:
                return True
        except Exception:
            pass
        time.sleep(2)
    return False


def flyway():
    return psql("select count(*)||':'||max(version::int) from flyway_schema_history where success")


def main_phase():
    check("1 health after build/startup", wait_health())
    check("2 Flyway applied complete checked-in migration chain on startup", flyway() == EXPECTED_FLYWAY, flyway())

    # 3 security matrix
    check("3a anonymous protected endpoint -> 401", http("GET", "/api/wallets")[0] == 401)
    check("3b register without CSRF token -> 403", http("POST", "/api/auth/register",
          {"name": "x", "email": "x@smoke.test", "password": "testPassword123"})[0] == 403)
    a, b, c = register("Smoke A"), register("Smoke B"), register("Smoke C")
    check("3c register with CSRF token + cookie -> user created", all(u["id"] > 0 for u in (a, b, c)))

    # 4 categories and wallets
    st, body, _ = http("GET", "/api/categories", headers=auth(a["token"]))
    cats = js(body) if isinstance(js(body), list) else []
    check("4a categories available", st == 200 and len(cats) > 0, f"{len(cats)} categories")
    category = next(x["id"] for x in cats if x.get("userId") is None) if cats else None
    wallets = {}
    for u in (a, b, c):
        st, body, _ = http("POST", "/api/wallets", {"name": "Smoke wallet", "balance": 500000, "defaultWallet": True}, auth(u["token"]))
        wallets[u["id"]] = js(body).get("id")
    check("4b wallets created", all(wallets.values()))
    st, body, _ = http("GET", "/api/wallets", headers=auth(a["token"]))
    check("4c wallet retrievable with balance", st == 200 and any(w.get("balance") == 500000 for w in js(body)))

    # CSRF on a financial write
    expense = {"categoryId": category, "amount": 30000, "date": "2026-12-01T10:00:00", "walletId": wallets[a["id"]]}
    st, _, _ = http("POST", "/api/transactions", expense, {"Cookie": a["cookie"]})
    check("3d cookie-only unsafe request without token -> 403", st == 403)
    st, _, _ = http("POST", "/api/transactions", expense, {"Cookie": a["cookie"], "X-XSRF-TOKEN": "wrong"})
    check("3e cookie request with wrong token -> 403", st == 403)
    st, _, _ = http("POST", "/api/transactions", expense, {"Cookie": a["cookie"], "Authorization": "Bearer garbage"})
    check("3f cookie + invalid bearer cannot bypass CSRF", st in (401, 403), str(st))
    check("3g rejected writes had no effect", psql(f"select count(*) from transactions where user_id={a['id']}") == "0"
          and psql(f"select balance from wallets where id={wallets[a['id']]}") == "500000")

    # 5 personal expense
    st, body, _ = http("POST", "/api/transactions", expense, auth(a["token"]))
    check("5a personal expense via validated bearer -> 201", st == 201, str(st))
    check("5b wallet debited in DB (470000)", psql(f"select balance from wallets where id={wallets[a['id']]}") == "470000")

    # 6 event + linked group + membership
    st, body, _ = http("POST", "/api/trips", {"name": "Smoke Event", "startDate": "2026-12-01", "endDate": "2026-12-02", "totalLimit": 10000}, auth(a["token"]))
    trip = js(body)
    event, group = trip.get("id"), trip.get("groupBudgetId")
    check("6a event created with linked GroupBudget", st == 201 and event and group, f"event={event} group={group}")
    st, _, _ = http("POST", f"/api/trips/{event}/members", {"email": b["email"]}, auth(a["token"]))
    check("6b member added", st == 201, str(st))
    check("6c DB: group has 2 active members and one OWNER", psql(f"select count(*)||':'||count(*) filter (where role='OWNER') from group_budget_members where group_budget_id={group} and left_at is null") == "2:1")

    # 7 event expense + settlement
    ev = {"categoryId": category, "amount": 20000, "date": "2026-12-01T11:00:00", "walletId": wallets[a["id"]],
          "tripId": event, "splitMode": "EQUAL", "participantUserIds": [a["id"], b["id"]]}
    st, body, _ = http("POST", "/api/transactions", ev, auth(a["token"]))
    check("7a event expense created (equal split)", st == 201, f"{st} {body[:120] if st != 201 else ''}")
    st, body, _ = http("GET", f"/api/events/{event}/debts", headers=auth(b["token"]))
    debts = js(body) if isinstance(js(body), list) else []
    mine = [d for d in debts if d.get("debtorUserId") == b["id"]]
    check("7b debtor sees 10000 debt", st == 200 and len(mine) == 1 and mine[0].get("remainingAmount") == 10000, body[:200])
    debt = mine[0]
    st, body, _ = http("GET", f"/api/debts/{debt['id']}/receiving-wallet", headers=auth(b["token"]))
    dest = js(body)
    pay = {"recipientUserId": a["id"], "fromWalletId": wallets[b["id"]], "toWalletId": dest.get("walletId"), "amount": 10000,
           "idempotencyKey": str(uuid.uuid4()), "expectedDebtVersion": debt.get("version"), "expectedRoutingVersion": dest.get("routingVersion")}
    st, body, _ = http("POST", f"/api/debts/{debt['id']}/payments", pay, auth(b["token"]))
    check("7c payment accepted", st == 200, f"{st} {body[:160] if st != 200 else ''}")
    st2, body2, _ = http("POST", f"/api/debts/{debt['id']}/payments", pay, auth(b["token"]))
    check("7d same request key replays the same receipt", st2 == 200 and js(body2).get("id") == js(body).get("id"))
    check("7e DB: B 490000, A 470000-20000+10000=460000, one receipt", psql(f"select balance from wallets where id={wallets[b['id']]}") == "490000"
          and psql(f"select balance from wallets where id={wallets[a['id']]}") == "460000"
          and psql(f"select count(*) from member_payments where debt_split_id={debt['id']}") == "1")

    # 8 authorization boundaries
    check("8a outsider cannot read event debts", http("GET", f"/api/events/{event}/debts", headers=auth(c["token"]))[0] in (403, 404))
    check("8b outsider group summary -> 403", http("GET", f"/api/group-budgets/{group}/summary", headers=auth(c["token"]))[0] == 403)
    check("8c missing group -> 404", http("GET", "/api/group-budgets/2147483647/summary", headers=auth(a["token"]))[0] == 404)
    check("8d member group summary -> 200", http("GET", f"/api/group-budgets/{group}/summary", headers=auth(b["token"]))[0] == 200)

    # 9 Event alert through the running worker
    deadline, found = time.time() + 30, False
    while time.time() < deadline and not found:
        st, body, _ = http("GET", "/api/notifications", headers=auth(a["token"]))
        found = "GROUP_OVERRUN" in body
        if not found:
            time.sleep(2)
    check("9a Event alert produced by running worker (API)", found)
    check("9b DB: one GROUP_OVERRUN per active member", psql(f"select count(*) from notifications where group_budget_id={group} and notification_type='GROUP_OVERRUN'") == "2")

    # 11 standalone finance OFF
    st, body, _ = http("POST", "/api/group-budgets", {"name": "Standalone", "tag": "OTHER"}, auth(a["token"]))
    sg = js(body).get("id")
    check("11a standalone group metadata can be created", st in (200, 201) and sg, str(st))
    sexp = {"categoryId": category, "amount": 1000, "date": "2026-12-01T12:00:00", "walletId": wallets[a["id"]], "groupBudgetId": sg}
    st, body, _ = http("POST", "/api/transactions", sexp, auth(a["token"]))
    check("11b standalone expense rejected: 409 GROUP_FINANCE_NOT_ENABLED", st == 409 and "GROUP_FINANCE_NOT_ENABLED" in body, f"{st} {body[:120]}")
    check("11c DB: no standalone transaction", psql(f"select count(*) from transactions where group_budget_id={sg}") == "0")

    snapshot = {"a": a["email"], "event": event, "group": group,
                "wallet_ids": {"a": wallets[a["id"]], "b": wallets[b["id"]]},
                "wallet_a": psql(f"select balance from wallets where id={wallets[a['id']]}"),
                "wallet_b": psql(f"select balance from wallets where id={wallets[b['id']]}"),
                "tx": psql("select count(*) from transactions"), "notes": psql("select count(*) from notifications"),
                "receipts": psql("select count(*) from member_payments"), "a_token": a["token"]}
    json.dump(snapshot, open(STATE, "w"))


def restart_phase():
    snap = json.load(open(STATE))
    check("10a health after restart", wait_health())
    check("10b Flyway unchanged after restart", flyway() == EXPECTED_FLYWAY)
    after = [psql(f"select balance from wallets where id={snap['wallet_ids']['a']}"), psql(f"select balance from wallets where id={snap['wallet_ids']['b']}"),
             psql("select count(*) from transactions"), psql("select count(*) from notifications"), psql("select count(*) from member_payments")]
    check("10c both wallet balances and row counts (transactions/notifications/receipts) unchanged after restart",
          after == [snap["wallet_a"], snap["wallet_b"], snap["tx"], snap["notes"], snap["receipts"]],
          "values compared: 2 balances + 3 counts; not a full row-equality assertion")
    cookie, token = csrf_session()
    st, body, _ = http("POST", "/api/auth/login", {"email": snap["a"], "password": "testPassword123"}, {"Cookie": cookie, "X-XSRF-TOKEN": token})
    check("10d login still works after restart", st == 200)
    bearer = js(body).get("token")
    check("10e event + group readable via API after restart", http("GET", f"/api/group-budgets/{snap['group']}/summary", headers=auth(bearer))[0] == 200)
    check("10f old bearer token still valid or cleanly rejected (401), never 5xx",
          http("GET", "/api/auth/me", headers=auth(snap["a_token"]))[0] in (200, 401))


def release_phase():
    check("R1 release profile starts healthy", wait_health())
    st, _, hd = http("GET", "/api/auth/csrf")
    cookie = [v for v in hd.get_all("Set-Cookie") if v.startswith("SESSION=")][0]
    check("R2 session cookie Secure+HttpOnly+SameSite=Lax", all(x in cookie for x in ("Secure", "HttpOnly", "SameSite=Lax")), "attributes only")
    check("R3 X-Frame-Options DENY", hd.get("X-Frame-Options") == "DENY")
    check("R4 swagger/api-docs not public", all(http("GET", p)[0] in (401, 404) for p in ("/swagger-ui.html", "/v3/api-docs", "/h2-console")))
    st, _, hd = http("OPTIONS", "/api/auth/login", None, {"Origin": "https://app.integration.example", "Access-Control-Request-Method": "POST"})
    check("R5 trusted origin allowed with credentials", st == 200 and hd.get("Access-Control-Allow-Origin") == "https://app.integration.example")
    check("R6 untrusted origin rejected", http("OPTIONS", "/api/auth/login", None, {"Origin": "https://evil.example", "Access-Control-Request-Method": "POST"})[0] == 403)
    check("R7 Flyway only schema authority (checked-in versions, validated)", flyway() == EXPECTED_FLYWAY)


try:
    {"main": main_phase, "restart": restart_phase, "release": release_phase}[PHASE]()
except Exception as exc:  # any unexpected failure (including database errors) fails the phase, never passes it
    check(f"{PHASE} phase aborted by {type(exc).__name__}", False, str(exc)[:200])
failed = [n for n, ok in results if not ok]
print(f"\n{PHASE}: {len(results) - len(failed)}/{len(results)} passed" + (f"; FAILED: {failed}" if failed else ""))
sys.exit(1 if failed else 0)
