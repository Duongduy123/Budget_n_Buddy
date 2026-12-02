# Adapted from retained MVP-FINAL live_journeys.py; original evidence source is unchanged.
#!/usr/bin/env python3
"""Live API journeys against the owned isolated runtime (real HTTP, bearer auth, disposable users).
Usage: python live_journeys.py <base_url> <compose_project>
Evidence is printed as PASS/FAIL lines; DB read-backs use psql in the project's own postgres container only."""
import json, subprocess, sys, urllib.request, urllib.error, uuid, datetime
from pathlib import Path
from urllib.parse import urlsplit
TODAY_DATE=datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=7))).date()
TODAY=TODAY_DATE.isoformat()
END=(TODAY_DATE+datetime.timedelta(days=4)).isoformat()
YEAR,MONTH=TODAY_DATE.year,TODAY_DATE.month

BASE = sys.argv[1].rstrip("/")
PROJECT = sys.argv[2]
COMPOSE = ["docker", "compose", "-f", "docker-compose.yml", "-f", "docker-compose.integration.yml", "-p", PROJECT]
sys.stdout.reconfigure(encoding="utf-8")
R = []
# Permit only the new assigned test runtime, never mvp-final-01 or developer resources.
if not PROJECT.startswith('bbit-test-'): raise SystemExit('Requires an owned bbit-test-* runtime')
record=Path('backend/target/bbit-runs')/PROJECT.removeprefix('bbit-')/'runtime.txt'
owned=dict(line.split('=',1) for line in record.read_text().splitlines() if '=' in line)
assert owned['owner']=='runtime.sh' and owned['project']==PROJECT
url=urlsplit(BASE);assert url.hostname=='127.0.0.1' and str(url.port)==owned['port'] and url.path=='/api'
actual=subprocess.check_output(['docker','inspect','-f','{{.Id}}',PROJECT+'-backend'],text=True).strip()
assert actual==owned['container_id'], 'Runtime ownership identity changed'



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
    if out.returncode != 0:
        raise RuntimeError(out.stderr[:200])
    return out.stdout.strip()


def csrf():
    req = urllib.request.Request(BASE + "/auth/csrf")
    with urllib.request.urlopen(req) as r:
        ck = [v.split(";")[0] for v in r.headers.get_all("Set-Cookie") if v.startswith("SESSION=")][0]
        return ck, json.loads(r.read())["token"]


def register(name):
    email = f"{uuid.uuid4()}@live.test"
    ck, tk = csrf()
    req = urllib.request.Request(BASE + "/auth/register", method="POST", data=json.dumps({"name": name, "email": email, "password": "testPassword123"}).encode(),
                                 headers={"Content-Type": "application/json", "Cookie": ck, "X-XSRF-TOKEN": tk})
    with urllib.request.urlopen(req) as r:
        d = json.loads(r.read())
    return {"id": d["user"]["id"], "email": email, "tok": d["token"], "name": name}


def wallet(u, bal=1_000_000):
    st, b = http("POST", "/wallets", {"name": "Ví", "balance": bal, "defaultWallet": True}, u["tok"])
    u["w"] = b["id"]


def bal(u):
    return int(psql(f"select balance from wallets where id={u['w']}"))


def expense(u, amount, cat, group=None, trip=None, mode=None, parts=None, amounts=None, day=TODAY+"T10:00:00"):
    b = {"categoryId": cat, "amount": amount, "date": day, "walletId": u["w"], "paidByUserId": u["id"]}
    if group: b["groupBudgetId"] = group
    if trip: b["tripId"] = trip
    if mode: b["splitMode"] = mode
    if parts: b["participantUserIds"] = parts
    if amounts: b["splitAmounts"] = {str(k): v for k, v in amounts.items()}
    return http("POST", "/transactions", b, u["tok"])


def stats(u):
    st, b = http("GET", "/finance/statistics?year="+str(YEAR)+"&month="+str(MONTH), None, u["tok"])
    assert st == 200, (st, b)
    return b


def my_debts(u):
    st, b = http("GET", "/debts/mine", None, u["tok"])
    return b if isinstance(b, list) else []


def pay(debtor, debt, amount, key=None, dest=None):
    st, d = http("GET", f"/debts/{debt['id']}/receiving-wallet", None, debtor["tok"])
    body = {"recipientUserId": debt["creditorUserId"], "fromWalletId": debtor["w"], "toWalletId": d["walletId"], "amount": amount,
            "idempotencyKey": key or str(uuid.uuid4()), "expectedDebtVersion": debt["version"], "expectedRoutingVersion": d["routingVersion"]}
    st, rec = http("POST", f"/debts/{debt['id']}/payments", body, debtor["tok"])
    return st, rec, body


A, B, C, D, E = (register(n) for n in ("Live A", "Live B", "Live C", "Live D", "Live E"))
for u in (A, B, C, D, E):
    wallet(u)
st, cats = http("GET", "/categories", None, A["tok"])
cat = next(c["id"] for c in cats if c.get("userId") is None)
check("0 users, wallets, categories ready", st == 200 and cat)
st, c2 = http("GET", "/categories", None, A["tok"])
names = [c["name"] for c in c2 if c.get("userId") is None]
check("0b system category names repaired (no '?' placeholders)", names and not any("?" in n for n in names), str(names[:4]))

# 1 existing auth/wallet/Event compatibility
st, ev = http("POST", "/trips", {"name": "Compat Event", "startDate": TODAY, "endDate": END, "totalLimit": 100000}, A["tok"])
check("1a Event created with its own GroupBudget", st == 201 and ev.get("groupBudgetId"), str(ev)[:120])
http("POST", f"/trips/{ev['id']}/members", {"userId": B["id"]}, A["tok"])
st, tx = expense(A, 20000, cat, trip=ev["id"], mode="EQUAL", parts=[A["id"], B["id"]])
check("1b Event expense (tripId) created; groupBudgetId mirrored", st == 201 and tx.get("groupBudgetId") == ev["groupBudgetId"] and tx.get("tripId") == ev["id"], str(tx)[:160])
st, ev2 = http("POST", "/trips", {"name": "Compat Event 2", "startDate": TODAY, "endDate": END}, A["tok"])
check("1c second Event has a distinct GroupBudget", ev2.get("groupBudgetId") not in (None, ev["groupBudgetId"]))

# 2 standalone creation + membership
st, g = http("POST", "/group-budgets", {"name": "Nhóm Live", "tag": "FRIENDS", "totalLimit": 2_000_000}, A["tok"])
G = g["id"]
check("2a standalone group created, no Event/Trip", st == 201 and g.get("eventId") is None and g.get("kind") == "STANDALONE", str(g)[:160])
check("2b DB: no trip references the standalone group", psql(f"select count(*) from trips where group_budget_id={G}") == "0")
for u in (B, C):
    st, _ = http("POST", f"/group-budgets/{G}/members", {"userId": u["id"]}, A["tok"])
    check(f"2c add member {u['name']}", st == 201, str(st))
st, _ = http("POST", f"/group-budgets/{G}/members", {"userId": B["id"]}, A["tok"])
check("2d duplicate add -> 409", st == 409, str(st))
st, _ = http("POST", f"/group-budgets/{G}/members", {"userId": D["id"]}, B["tok"])
check("2e ordinary member cannot add members (403)", st == 403, str(st))
st, _ = http("GET", f"/group-budgets/{G}/summary", None, E["tok"])
check("2f outsider denied summary (403)", st == 403, str(st))
st, lst = http("GET", "/group-budgets?kind=STANDALONE", None, B["tok"])
check("2g member sees group in standalone list", any(x["id"] == G for x in lst))

# 3 D1-A example: A pays 500000, shares A100000 / B250000 / C150000
wa0, wb0, wc0 = bal(A), bal(B), bal(C)
pre = {u["name"]: stats(u) for u in (A, B, C)}
st0 = pre["Live A"]["recordedExpenses"]["gross"]
PA, PB, PC = (pre[n]["outstanding"] for n in ("Live A", "Live B", "Live C"))
st, tx = expense(A, 500_000, cat, group=G, mode="MANUAL", parts=[A["id"], B["id"], C["id"]], amounts={A["id"]: 100_000, B["id"]: 250_000, C["id"]: 150_000})
check("3a group expense with manual allocation created", st == 201 and tx.get("groupBudgetId") == G and tx.get("tripId") is None, f"{st} {str(tx)[:200]}")
T1 = tx.get("id")
check("3b A wallet debited the full 500000", bal(A) == wa0 - 500_000, f"{wa0}->{bal(A)}")
st, summ = http("GET", f"/group-budgets/{G}/summary", None, B["tok"])
check("3c group summary spent=500000", st == 200 and "500000" in json.dumps(summ).replace(" ", ""), str(summ)[:240])
sa, sb, sc = stats(A), stats(B), stats(C)
check("4a A gross recorded +500000 (D1-A)", sa["recordedExpenses"]["gross"] == st0 + 500_000, str(sa["recordedExpenses"]))
check("4b A receivables 400000", sa["outstanding"]["receivables"] == PA["receivables"] + 400_000 and sa["outstanding"]["payables"] == 0, str(sa["outstanding"])[:300])
cp = {x["userId"]: x for x in sa["outstanding"]["counterparties"]}
check("4c A counterparties: B owes 250000, C owes 150000", cp.get(B["id"], {}).get("receivable") == 250_000 + PA["counterparties"][0]["receivable"] and cp.get(C["id"], {}).get("receivable") == 150_000, str(cp)[:200])
check("4d B payables 250000, C payables 150000, gross 0", sb["outstanding"]["payables"] == PB["payables"] + 250_000 and sc["outstanding"]["payables"] == 150_000 and sb["recordedExpenses"]["gross"] == 0)
st, bud = http("GET", "/budgets/month?year="+str(YEAR)+"&month="+str(MONTH), None, A["tok"])
print("   budgets/month A:", json.dumps(bud)[:260])
st, an = http("GET", "/transactions/summary?userId=0&year="+str(YEAR)+"&month="+str(MONTH), None, A["tok"])
a_total_before = an["totalSpending"]
print("   transactions/summary A before repayment:", json.dumps(an)[:200])

# 4 equal allocation + limits
st, tx2 = expense(A, 90_000, cat, group=G, mode="EQUAL", parts=[A["id"], B["id"], C["id"]], day=TODAY+"T11:00:00")
check("5a equal-split group expense created", st == 201, f"{st} {str(tx2)[:120]}")
st, _ = http("PUT", f"/group-budgets/{G}/budget/categories/{cat}", {"limit": 400_000}, A["tok"])
check("5b category limit set (positive integer)", st == 200, str(st))
st, lim = http("PUT", f"/group-budgets/{G}/budget/categories/{cat}", {"limit": 0}, A["tok"])
check("5c zero category limit rejected", st == 400, str(st))
st, b = http("PUT", f"/group-budgets/{G}/budget", {"totalLimit": None}, A["tok"])
check("5d tracking-only limit (null) accepted", st == 200 and b.get("totalLimit") is None, str(b)[:120])
http("PUT", f"/group-budgets/{G}/budget", {"totalLimit": 1_000_000}, A["tok"])
st, b = http("PUT", f"/group-budgets/{G}/budget", {"totalLimit": 100_000}, B["tok"])
check("5e ordinary member cannot change group budget (403)", st == 403, str(st))
st, tr = http("GET", f"/group-budgets/{G}/transactions", None, B["tok"])
check("5f ledger visible to member with groupBudgetId", st == 200 and len(tr) == 2 and all(t.get("groupBudgetId") == G for t in tr))

# 6 receivable / payable lists
mine_b = [d for d in my_debts(B) if d["groupBudgetId"] == G]
check("6a B payable list has 2 debts (250000, 30000)", sorted(d["remainingAmount"] for d in mine_b if d["debtorUserId"] == B["id"]) == [30_000, 250_000], str(mine_b)[:200])
check("6b debts carry groupBudgetId and nullable eventId", all(d.get("groupBudgetId") == G and d.get("eventId") is None for d in mine_b), str(mine_b[:1]))

# 7 partial + full settlement
big = next(d for d in mine_b if d["remainingAmount"] == 250_000)
wb1, wa1 = bal(B), bal(A)
st, rec, body = pay(B, big, 100_000)
check("7a partial payment 100000 accepted", st == 200 and rec["amount"] == 100_000, f"{st} {str(rec)[:160]}")
st2, rec2 = http("POST", f"/debts/{big['id']}/payments", body, B["tok"])
check("7b same-key replay returns the same receipt", st2 == 200 and rec2["id"] == rec["id"])
check("7c exactly one receipt + one wallet mutation", psql(f"select count(*) from member_payments where debt_split_id={big['id']}") == "1" and bal(B) == wb1 - 100_000 and bal(A) == wa1 + 100_000)
st, byk = http("GET", f"/wallet-transfers/by-request-key/{body['idempotencyKey']}", None, B["tok"])
check("7d receipt recovery by request key", st == 200 and byk["id"] == rec["id"])
stale = dict(body); stale["idempotencyKey"] = str(uuid.uuid4())
st, _ = http("POST", f"/debts/{big['id']}/payments", stale, B["tok"])
check("7e stale debt version -> 409", st == 409, str(st))
sa2, sb2 = stats(A), stats(B)
check("8a repayments: A received 100000, B sent 100000", sa2["debtRepayments"]["received"] == 100_000 and sb2["debtRepayments"]["sent"] == 100_000, f"{sa2['debtRepayments']} {sb2['debtRepayments']}")
check("8b gross recorded expense unchanged by repayment (D1-A)", sa2["recordedExpenses"]["gross"] == sa["recordedExpenses"]["gross"] + 90_000, str(sa2["recordedExpenses"]))
check("8c B repayment is not an expense (gross still 0)", sb2["recordedExpenses"]["gross"] == 0)
check("8d A receivable reduced by 100000 (460000-100000=360000)", sa2["outstanding"]["receivables"] == PA["receivables"] + 460_000 - 100_000, str(sa2["outstanding"]["receivables"]))
st, an2 = http("GET", "/transactions/summary?userId=0&year="+str(YEAR)+"&month="+str(MONTH), None, A["tok"])
check("8e personal summary/budget basis unchanged by repayment", an2["totalSpending"] == a_total_before + 90_000, str(an2)[:160])
fresh = next(d for d in my_debts(B) if d["id"] == big["id"])
st, rec3, _ = pay(B, fresh, 150_000)
check("9a second payment clears remaining 150000", st == 200, f"{st} {str(rec3)[:120]}")
check("9b settled debt disappears from outstanding, stays in history", all(d["id"] != big["id"] or d["remainingAmount"] == 0 for d in my_debts(B)))
st, hist = http("GET", f"/debts/{big['id']}/payments", None, B["tok"])
check("9c receipt history retained (2 receipts)", st == 200 and len(hist) == 2, str(len(hist) if isinstance(hist, list) else hist))
sb3 = stats(B)
check("9d B payables now 30000; one counterparty remains", sb3["outstanding"]["payables"] == PB["payables"] + 30_000 and len(sb3["outstanding"]["counterparties"]) == 1 and sb3["debtRepayments"]["sent"] == 250_000, str(sb3["outstanding"])[:200])
st, _ = http("GET", f"/debts/{big['id']}/payments", None, E["tok"])
check("9e outsider cannot read receipt history", st in (403, 404), str(st))

# 10 archive protection
st, b = http("DELETE", f"/group-budgets/{G}", None, A["tok"])
check("10a archive with outstanding obligations -> 409", st == 409, f"{st} {str(b)[:120]}")
for u in (B, C):
    for d in my_debts(u):
        if d["debtorUserId"] == u["id"] and d["groupBudgetId"] == G and d["remainingAmount"] > 0:
            s, r, _ = pay(u, d, d["remainingAmount"])
            check(f"10b settle {u['name']} remaining {d['remainingAmount']}", s == 200, str(s))
check("10c no outstanding debt remains in group", all(d["remainingAmount"] == 0 for d in http("GET", f"/group-budgets/{G}/debts", None, A["tok"])[1]))
st, _ = http("DELETE", f"/group-budgets/{G}", None, A["tok"])
check("10d archive succeeds after settlement", st == 204, str(st))
st, lst = http("GET", "/group-budgets?kind=STANDALONE", None, A["tok"])
check("10e archived group leaves active list", all(x["id"] != G for x in lst))
st, b = expense(A, 1000, cat, group=G, mode="EQUAL", parts=[A["id"], B["id"]])
check("10f new expense in archived group rejected", st in (403, 404, 409), f"{st} {str(b)[:100]}")
check("10g history retained after archive (receipts/transactions rows)", int(psql(f"select count(*) from transactions where group_budget_id={G}")) == 2 and int(psql("select count(*) from member_payments")) >= 4)
sa4 = stats(A)
check("10h A gross unchanged after archive and all repayments", sa4["recordedExpenses"]["gross"] == sa["recordedExpenses"]["gross"] + 90_000 and sa4["outstanding"]["receivables"] == PA["receivables"], str(sa4["outstanding"])[:160])

# 11 member import from two source groups + independence
st, g1 = http("POST", "/group-budgets", {"name": "Nguồn 1", "tag": "FAMILY"}, A["tok"])
st, g2 = http("POST", "/group-budgets", {"name": "Nguồn 2", "tag": "WORK"}, A["tok"])
for gid, ms in ((g1["id"], (B, C)), (g2["id"], (C, D))):
    for m in ms:
        http("POST", f"/group-budgets/{gid}/members", {"userId": m["id"]}, A["tok"])
st, allg = http("GET", "/group-budgets?kind=ALL", None, A["tok"])
check("11a kind=ALL lists standalone + Event-linked", {g1["id"], g2["id"], ev["groupBudgetId"]} <= {x["id"] for x in allg} and any(x.get("eventId") for x in allg))
sel = {}
for gid in (g1["id"], g2["id"]):
    st, ms = http("GET", f"/group-budgets/{gid}/members", None, A["tok"])
    for m in ms:
        if m["userId"] != A["id"]: sel[m["userId"]] = m
check("11b dedup by userId: {B,C,D}", set(sel) == {B["id"], C["id"], D["id"]}, str(sorted(sel)))
st, ev3 = http("POST", "/trips", {"name": "Import Event", "startDate": "2026-12-10", "endDate": "2026-12-12"}, A["tok"])
out = {}
for uid in sel:
    s, _ = http("POST", f"/trips/{ev3['id']}/members", {"userId": uid}, A["tok"])
    out[uid] = s
check("11c every selected user added once (201)", set(out.values()) == {201}, str(out))
s, _ = http("POST", f"/trips/{ev3['id']}/members", {"userId": C["id"]}, A["tok"])
check("11d re-adding a member reports duplicate 409", s == 409, str(s))
st, tm = http("GET", f"/trips/{ev3['id']}/members", None, A["tok"])
roles = {m["userId"]: m["role"] for m in tm}
check("11e target roles: A OWNER, imported MEMBER (no role copy)", roles.get(A["id"]) == "OWNER" and all(roles[u] == "MEMBER" for u in sel), str(roles))
check("11f no financial data copied (target group has 0 transactions/debts)", psql(f"select count(*) from transactions where group_budget_id={ev3['groupBudgetId']}") == "0" and http("GET", f"/group-budgets/{ev3['groupBudgetId']}/debts", None, A["tok"])[1] == [])
http("DELETE", f"/group-budgets/{g2['id']}/members/{C['id']}", None, A["tok"])
st, tm2 = http("GET", f"/trips/{ev3['id']}/members", None, A["tok"])
check("12 membership independent: removing C from source leaves target membership", any(m["userId"] == C["id"] for m in tm2))
st, _ = http("POST", f"/trips/{ev3['id']}/members", {"userId": E["id"]}, B["tok"])
check("12b ordinary imported member cannot add members (403)", st == 403, str(st))

# 13 isolation of statistics
check("13 statistics are actor-scoped (E sees nothing)", stats(E)["outstanding"]["receivables"] == 0 and stats(E)["recordedExpenses"]["gross"] == 0)
st, _ = http("GET", "/finance/statistics?year="+str(YEAR), None, A["tok"])
check("13b statistics with only year -> 400", st == 400, str(st))

bad = [n for n, ok in R if not ok]
print(f"\nSUMMARY {len(R) - len(bad)}/{len(R)} PASS; FAIL: {bad}")
sys.exit(1 if bad else 0)
