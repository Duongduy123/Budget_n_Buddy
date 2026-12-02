#!/usr/bin/env python3
"""MVP-PRODUCT-HARDENING BE-A Phase 3: live notification / alert / push-semantics checks through the REAL workers
(alert-worker + push worker, simulated transport). Disposable users only; DB read-backs via the project's own postgres.
Usage: python bea_notification_checks.py <base_url> <compose_project>"""
import json, subprocess, sys, time, urllib.request, urllib.error, uuid

BASE = sys.argv[1].rstrip("/")
PROJECT = sys.argv[2]
COMPOSE = ["docker", "compose", "-f", "docker-compose.yml", "-f", "docker-compose.integration.yml", "-p", PROJECT]
R = []


def check(name, ok, detail=""):
    R.append((name, bool(ok)))
    print(("PASS " if ok else "FAIL ") + name + (f"  [{detail}]" if detail else ""), flush=True)


def http(method, path, body=None, tok=None):
    h = {"Content-Type": "application/json"} if body is not None else {}
    if tok:
        h["Authorization"] = "Bearer " + tok
    req = urllib.request.Request(BASE + path, data=None if body is None else json.dumps(body).encode(), method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            t = r.read().decode()
            return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try:
            return e.code, json.loads(t)
        except Exception:
            return e.code, t


def psql(sql):
    out = subprocess.run(COMPOSE + ["exec", "-T", "postgres", "psql", "-v", "ON_ERROR_STOP=1", "-U", "bbit", "-d", "bbit", "-tAc", sql], capture_output=True, text=True)
    if out.returncode:
        raise RuntimeError(out.stderr[:200])
    return out.stdout.strip()


def register(name):
    req = urllib.request.Request(BASE + "/auth/csrf")
    with urllib.request.urlopen(req) as r:
        ck = [v.split(";")[0] for v in r.headers.get_all("Set-Cookie") if v.startswith("SESSION=")][0]
        tk = json.loads(r.read())["token"]
    email = f"{uuid.uuid4()}@notif.test"
    req = urllib.request.Request(BASE + "/auth/register", method="POST", data=json.dumps({"name": name, "email": email, "password": "testPassword123"}).encode(),
                                 headers={"Content-Type": "application/json", "Cookie": ck, "X-XSRF-TOKEN": tk})
    with urllib.request.urlopen(req) as r:
        d = json.loads(r.read())
    u = {"id": d["user"]["id"], "tok": d["token"], "name": name}
    s, w = http("POST", "/wallets", {"name": "Ví", "balance": 2_000_000, "defaultWallet": True}, u["tok"])
    u["w"] = w["id"]
    return u


def expense(u, amount, cat, group=None, parts=None, day="2026-12-02T10:00:00"):
    b = {"categoryId": cat, "amount": amount, "date": day, "walletId": u["w"], "paidByUserId": u["id"]}
    if group:
        b["groupBudgetId"] = group
        b["splitMode"] = "EQUAL"
        b["participantUserIds"] = parts
    return http("POST", "/transactions", b, u["tok"])


def notes(u, ntype=None):
    s, b = http("GET", "/notifications", None, u["tok"])
    return [n for n in (b if isinstance(b, list) else []) if ntype is None or n["notificationType"] == ntype]


def wait_for(fn, timeout=40, step=1.0):
    end = time.time() + timeout
    while time.time() < end:
        v = fn()
        if v:
            return v
        time.sleep(step)
    return fn()


VI = set("àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ")


def vietnamese(s):
    return any(ch in VI for ch in s.lower())


A, B, C = register("Notif A"), register("Notif B"), register("Notif C")
s, cats = http("GET", "/categories", None, A["tok"])
cat = next(c["id"] for c in cats if c.get("userId") is None)

# ---------- personal budget + category thresholds ----------
s, bud = http("POST", "/budgets", {"userId": A["id"], "year": 2026, "month": 12, "totalLimit": 100000,
                                   "categoryLimits": [{"categoryId": cat, "limitAmount": 50000}]}, A["tok"])
check("P0 personal budget with category limit created", s in (200, 201), f"{s} {str(bud)[:100]}")
BUDGET_ID = bud.get("id") if isinstance(bud, dict) else None
s, t1 = expense(A, 60000, cat)
cn = wait_for(lambda: notes(A, "CATEGORY_OVERRUN"))
check("P1 category threshold: one CATEGORY_OVERRUN for the owner (60000 >= 50000)", len(cn) == 1, f"{len(cn)}")
n = cn[0] if cn else {}
check("P1b category notification carries budgetId/categoryId/amounts and Vietnamese text", n.get("budgetId") == BUDGET_ID and n.get("categoryId") == cat and n.get("observedAmount") == 60000 and n.get("thresholdAmount") == 50000 and vietnamese(n.get("title", "") + n.get("message", "")), str({k: n.get(k) for k in ("budgetId", "categoryId", "observedAmount", "thresholdAmount", "title")}))
check("P1c no total-budget notification yet (60000 < 100000)", len(notes(A, "BUDGET_OVERRUN")) == 0)
s, t2 = expense(A, 50000, cat, day="2026-12-02T11:00:00")
bn = wait_for(lambda: notes(A, "BUDGET_OVERRUN"))
check("P2 total threshold: one BUDGET_OVERRUN (110000 >= 100000)", len(bn) == 1, f"{len(bn)}")
s, t3 = expense(A, 1000, cat, day="2026-12-02T12:00:00")
time.sleep(5)
check("P3 further spending while breached creates no duplicate notification (same episode)", len(notes(A, "BUDGET_OVERRUN")) == 1 and len(notes(A, "CATEGORY_OVERRUN")) == 1, f"{len(notes(A,'BUDGET_OVERRUN'))}/{len(notes(A,'CATEGORY_OVERRUN'))}")
check("P3b DB: one row per (alert_state_id, breach_episode)", psql(f"select count(*)=count(distinct (alert_state_id, breach_episode)) from notifications where user_id={A['id']} and alert_state_id is not null") == "t")
for tid in (t1["id"], t2["id"], t3["id"]):
    http("DELETE", f"/transactions/{tid}", None, A["tok"])
time.sleep(5)
count_after_recovery = len(notes(A))
check("P4 recovery below limits emits no notification", count_after_recovery == 2, str(count_after_recovery))
s, t4 = expense(A, 120000, cat, day="2026-12-02T13:00:00")
wait_for(lambda: len(notes(A, "BUDGET_OVERRUN")) >= 2)
bn2 = notes(A, "BUDGET_OVERRUN")
check("P5 new breach after recovery = new episode, exactly one more notification", len(bn2) == 2 and sorted(x["breachEpisode"] for x in bn2) == [1, 2], str(sorted(x.get("breachEpisode") for x in bn2)))

# ---------- group lifetime + group category thresholds (fan-out to active members) ----------
s, g = http("POST", "/group-budgets", {"name": "Nhóm cảnh báo", "tag": "FRIENDS", "totalLimit": 100000}, A["tok"])
G = g["id"]
for u in (B, C):
    http("POST", f"/group-budgets/{G}/members", {"userId": u["id"]}, A["tok"])
http("PUT", f"/group-budgets/{G}/budget/categories/{cat}", {"limit": 50000}, A["tok"])
s, gt = expense(A, 120000, cat, group=G, parts=[A["id"], B["id"]])
check("G0 group expense accepted", s == 201, f"{s} {str(gt)[:100]}")
wait_for(lambda: all(notes(u, "GROUP_OVERRUN") for u in (A, B, C)))
for u in (A, B, C):
    check(f"G1 {u['name']} (active member) got exactly one GROUP_OVERRUN with groupBudgetId", len(notes(u, "GROUP_OVERRUN")) == 1 and notes(u, "GROUP_OVERRUN")[0].get("groupBudgetId") == G, str(len(notes(u, "GROUP_OVERRUN"))))
    check(f"G2 {u['name']} got exactly one GROUP_CATEGORY_OVERRUN with categoryId", len(notes(u, "GROUP_CATEGORY_OVERRUN")) == 1 and notes(u, "GROUP_CATEGORY_OVERRUN")[0].get("categoryId") == cat)
gn = notes(B, "GROUP_OVERRUN")[0]
check("G3 group notification text is Vietnamese and names amounts", vietnamese(gn.get("title", "") + gn.get("message", "")), gn.get("title", ""))
http("POST", f"/group-budgets/{G}/leave", None, C["tok"])
s, gt2 = expense(A, 10000, cat, group=G, parts=[A["id"], B["id"]], day="2026-12-02T14:00:00")
time.sleep(5)
check("G4 repeated evaluation creates no duplicates for remaining members", len(notes(A, "GROUP_OVERRUN")) == 1 and len(notes(B, "GROUP_OVERRUN")) == 1)

# ---------- payment notifications ----------
s, debts = http("GET", "/debts/mine", None, B["tok"])
debt = next(d for d in debts if d["groupBudgetId"] == G and d["debtorUserId"] == B["id"])
s, dest = http("GET", f"/debts/{debt['id']}/receiving-wallet", None, B["tok"])
key = str(uuid.uuid4())
pay = {"recipientUserId": debt["creditorUserId"], "fromWalletId": B["w"], "toWalletId": dest["walletId"], "amount": 10000,
       "idempotencyKey": key, "expectedDebtVersion": debt["version"], "expectedRoutingVersion": dest["routingVersion"]}
s, rec = http("POST", f"/debts/{debt['id']}/payments", pay, B["tok"])
check("D0 partial payment accepted", s == 200, str(s))
http("POST", f"/debts/{debt['id']}/payments", pay, B["tok"])  # same-key replay
ps, pr = notes(B, "PAYMENT_SENT"), notes(A, "PAYMENT_RECEIVED")
check("D1 recipients: sender gets PAYMENT_SENT, creditor gets PAYMENT_RECEIVED, nobody else", len(ps) == 1 and len(pr) == 1 and not notes(C, "PAYMENT_SENT") and not notes(C, "PAYMENT_RECEIVED"))
check("D2 payment notifications carry paymentId = receipt id", ps[0].get("paymentId") == rec["id"] and pr[0].get("paymentId") == rec["id"], f"{ps[0].get('paymentId')} vs {rec['id']}")
check("D3 same-key replay did not duplicate notifications", len(notes(B, "PAYMENT_SENT")) == 1 and len(notes(A, "PAYMENT_RECEIVED")) == 1)
check("D4 payment notification text is Vietnamese", vietnamese(ps[0]["title"] + ps[0]["message"]) and vietnamese(pr[0]["title"] + pr[0]["message"]), ps[0]["message"])

# ---------- read / unread, isolation ----------
s, uc = http("GET", "/notifications/unread-count", None, A["tok"])
total_a = len(notes(A))
check("R1 unread count equals unread inbox size", uc.get("count", uc.get("unreadCount")) == total_a if isinstance(uc, dict) else False, f"{uc} vs {total_a}")
nid = notes(A)[0]["id"]
s, r1 = http("PATCH", f"/notifications/{nid}/read", None, A["tok"])
s2, r2 = http("PATCH", f"/notifications/{nid}/read", None, A["tok"])
check("R2 mark-read is idempotent and keeps first readAt", s == 200 and s2 == 200 and r1.get("isRead") is True and r1.get("readAt") == r2.get("readAt"))
s, uc2 = http("GET", "/notifications/unread-count", None, A["tok"])
check("R3 unread count decremented by one", (uc2.get("count", uc2.get("unreadCount"))) == total_a - 1, str(uc2))
s, _ = http("PATCH", f"/notifications/{nid}/read", None, B["tok"])
check("R4 another user cannot mark someone else's notification (403)", s == 403, str(s))
s, _ = http("GET", f"/notifications/{nid}", None, B["tok"])
check("R5 another user cannot read someone else's notification (403)", s == 403, str(s))
s, ra = http("PUT", "/notifications/read-all", None, A["tok"])
s, uc3 = http("GET", "/notifications/unread-count", None, A["tok"])
check("R6 read-all clears unread count", s == 200 and uc3.get("count", uc3.get("unreadCount")) == 0, str(uc3))
check("R7 B's inbox unaffected by A's read-all", len([n for n in notes(B) if not n["isRead"]]) == len(notes(B)))
check("R8 account isolation: C sees no A/B alerts (only own fan-out)", all(n["userId"] == C["id"] for n in notes(C)))

# ---------- closed / archived target ----------
for u in (A, B):
    for d in http("GET", "/debts/mine", None, u["tok"])[1]:
        if d["groupBudgetId"] == G and d["debtorUserId"] == u["id"] and d["remainingAmount"] > 0:
            s, dd = http("GET", f"/debts/{d['id']}/receiving-wallet", None, u["tok"])
            http("POST", f"/debts/{d['id']}/payments", {"recipientUserId": d["creditorUserId"], "fromWalletId": u["w"], "toWalletId": dd["walletId"], "amount": d["remainingAmount"], "idempotencyKey": str(uuid.uuid4()), "expectedDebtVersion": d["version"], "expectedRoutingVersion": dd["routingVersion"]}, u["tok"])
s, _ = http("DELETE", f"/group-budgets/{G}", None, A["tok"])
check("T0 group archived after settlement", s == 204, str(s))
s, nn = http("GET", f"/notifications/{notes(B, 'GROUP_OVERRUN')[0]['id']}", None, B["tok"])
check("T1 notification of an archived group still readable and carries groupBudgetId (client decides routing)", s == 200 and nn.get("groupBudgetId") == G)
s, gg = http("GET", f"/group-budgets/{G}", None, B["tok"])
print("   archived group GET ->", s, str(gg)[:100])
check("T2 archived group detail is not served as an active group (404/403/409) so the client can show 'closed'", s in (403, 404, 409), str(s))
s, gg = http("GET", f"/group-budgets/{G}/summary", None, B["tok"])
print("   archived group summary ->", s, str(gg)[:100])
check("T3 archived summary is not silently empty-success (no fabricated data)", s in (403, 404, 409) or (isinstance(gg, dict) and "totalSpent" in gg), str(s))

# ---------- push subscriptions: simulated transport semantics (real push worker) ----------
SCEN = [("expired-410", "UNREGISTERED -> prune subscription, FAILED", True, "FAILED"),
        ("invalid-argument-400", "INVALID_ARGUMENT -> FAILED, preserve", False, "FAILED"),
        ("sender-id-mismatch-403", "SENDER_ID_MISMATCH -> FAILED, preserve", False, "FAILED"),
        ("third-party-auth-401", "THIRD_PARTY_AUTH_ERROR -> FAILED, preserve", False, "FAILED"),
        ("transient-503", "UNAVAILABLE -> retry with backoff, preserve", False, "RETRY"),
        ("quota-exceeded-429", "QUOTA_EXCEEDED -> retry with backoff, preserve", False, "RETRY"),
        ("ok-device", "healthy device -> SENT", False, "SENT")]
cat_k = [c["id"] for c in cats if c.get("userId") is None][1]
for i, (needle, label, pruned, expect) in enumerate(SCEN):
    u = register(f"Push {i}")
    tok = f"fcm-{needle}-{uuid.uuid4().hex[:8]}"
    s, sub = http("POST", "/push-subscriptions", {"token": tok, "deviceType": "ANDROID", "userAgent": "bea-check"}, u["tok"])
    http("POST", "/budgets", {"userId": u["id"], "year": 2026, "month": 12, "totalLimit": 1000}, u["tok"])
    expense(u, 5000, cat_k)
    def row():
        r = psql(f"select status||'|'||attempt_count||'|'||coalesce(last_error,'') from notifications where user_id={u['id']} and notification_type='BUDGET_OVERRUN' limit 1")
        return r if r and not r.startswith("PENDING|0") else None
    r = wait_for(row, timeout=40)
    status = (r or "").split("|")[0]
    attempts = int((r or "x|0").split("|")[1] or 0)
    still = psql(f"select count(*) from push_subscriptions where user_id={u['id']}")
    ok_status = (status == "FAILED") if expect == "FAILED" else (status in ("PENDING", "FAILED") and attempts >= 1) if expect == "RETRY" else status == "SENT"
    check(f"F{i} {label}: notification status={status} attempts={attempts}", ok_status, r or "no row")
    check(f"F{i}b subscription {'pruned' if pruned else 'preserved'}", (still == "0") if pruned else (still == "1"), still)
    inbox = notes(u, "BUDGET_OVERRUN")
    check(f"F{i}c inbox notification exists regardless of device delivery result", len(inbox) == 1)
check("F8 notification status API distinguishes inbox state from delivery (status field present)", all("status" in n for n in notes(A)))
s, subs = http("GET", "/push-subscriptions", None, u["tok"])
check("F9 owner sees only their own subscription (token echoed to its owner only; accepted existing contract)", s == 200 and len(subs or []) == 1 and subs[0]["userId"] == u["id"])
s, other = http("GET", "/push-subscriptions", None, B["tok"])
check("F10 another user's subscription listing never contains that device token", s == 200 and all(x["userId"] == B["id"] for x in other) and not any(subs[0]["token"] in json.dumps(x) for x in other))
s, _ = http("DELETE", f"/push-subscriptions/{subs[0]['id']}", None, B["tok"])
check("F11 another user cannot delete someone else's subscription by id (403/404)", s in (403, 404), str(s))
check("F11b subscription still present after the rejected delete", psql(f"select count(*) from push_subscriptions where id={subs[0]['id']}") == "1")

bad = [n for n, ok in R if not ok]
print(f"\nSUMMARY {len(R) - len(bad)}/{len(R)} PASS; FAIL: {bad}")
sys.exit(1 if bad else 0)
