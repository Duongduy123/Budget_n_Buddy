#!/usr/bin/env python3
"""API-only fictional demo data; requires an empty runtime.sh-owned demo-* database."""
import argparse,datetime,http.cookiejar,json,pathlib,re,subprocess,urllib.request,uuid,time
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--environment',required=True,choices=['demo']);p.add_argument('--run-id',required=True);a=p.parse_args()
if not re.fullmatch(r'demo-[a-z0-9-]+',a.run_id):p.error('Only demo-* run IDs are allowed')
values=dict(line.split('=',1) for line in (ROOT/'backend/target/bbit-runs'/a.run_id/'runtime.txt').read_text().splitlines() if '=' in line)
project='bbit-'+a.run_id
assert values['owner']=='runtime.sh' and values['project']==project and values['standalone_finance']=='true'
base='http://127.0.0.1:'+str(int(values['port']))+'/api'
def docker(*args):return subprocess.check_output(['docker',*args],text=True).strip()
for c in [project+'-postgres',project+'-backend']:
 assert docker('inspect','-f','{{index .Config.Labels "com.docker.compose.project"}}',c)==project
assert docker('exec',project+'-postgres','psql','-U','bbit','-d','bbit','-tAc','SELECT count(*) FROM users')=='0','Requires fresh empty DB'
out=ROOT/'docs/evidence/RELEASE-ENGINEERING'/('seed-'+a.run_id+'-'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%SZ'));out.mkdir(parents=True)
password='DemoOnly!2026'
users={}
def api(u,method,path,body=None):
 headers={'Content-Type':'application/json'}
 if u:headers['Authorization']='Bearer '+u['token']
 with urllib.request.urlopen(urllib.request.Request(base+path,headers=headers,method=method,data=None if body is None else json.dumps(body).encode()),timeout=30) as response:
  raw=response.read();return json.loads(raw) if raw else None
for key,name in [('new','New User'),('personal','Personal Planner'),('limits','Budget Explorer'),('owner','Group Owner'),('payable','Payable Member'),('creditor','Receivable Member'),('organizer','Event Organizer'),('settled','Settled Historian')]:
 jar=http.cookiejar.CookieJar();opener=urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar));csrf=json.load(opener.open(base+'/auth/csrf'))
 body={'name':name,'email':key+'@demo.example.test','password':password}
 r=json.load(opener.open(urllib.request.Request(base+'/auth/register',method='POST',data=json.dumps(body).encode(),headers={'Content-Type':'application/json','X-XSRF-TOKEN':csrf['token']})))
 users[key]={'id':r['user']['id'],'token':r['token'],'name':name,'email':body['email']}
for key,u in users.items():
 if key!='new':u['wallet']=api(u,'POST','/wallets',{'name':'Everyday','balance':2000000,'defaultWallet':True})['id']
u=users['personal'];api(u,'POST','/wallets',{'name':'Savings','balance':500000})
cat=next(c['id'] for c in api(u,'GET','/categories') if c.get('userId') is None)
custom=api(u,'POST','/categories',{'name':'Demo hobbies','isActive':True})['id']
today=datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=7))).date();previous=today.replace(day=1)-datetime.timedelta(days=1)
def expense(u,amount,group=None,shares=None,date=None,category=None,split_mode=None):
 body={'amount':amount,'categoryId':category or cat,'date':str(date or today)+'T10:00:00','walletId':u['wallet'],'inputSource':'MANUAL'}
 if group:
  body.update({'groupBudgetId':group,'splitMode':split_mode or ('MANUAL' if shares else 'EQUAL'),'participantUserIds':list(shares) if shares else [u['id']]})
  if shares and body['splitMode']=='MANUAL':body['splitAmounts']={str(k):v for k,v in shares.items()}
 return api(u,'POST','/transactions',body)
expense(u,120000,category=custom);expense(u,80000);expense(u,50000,date=previous)
for key,limit in [('personal',1000000),('limits',200000)]:
 api(users[key],'POST','/budgets',{'year':today.year,'month':today.month,'totalLimit':limit,'categoryLimits':[{'categoryId':cat,'limit':100000}]})
expense(users['limits'],220000)
def group(owner,name,members,limit=1000000):
 g=api(owner,'POST','/group-budgets',{'name':name,'tag':'FRIENDS','totalLimit':limit})
 for member in members:api(owner,'POST',f"/group-budgets/{g['id']}/members",{'userId':member['id']})
 return g
owner,payable,creditor,organizer,settled=[users[k] for k in ['owner','payable','creditor','organizer','settled']]
g1=group(owner,'Demo household',[payable,creditor,organizer]);g2=group(organizer,'Demo source group',[payable,settled],None)
api(owner,'PUT',f"/group-budgets/{g1['id']}/budget/categories/{cat}",{'limit':400000})
expense(owner,300000,g1['id'],{owner['id']:100000,payable['id']:200000})
expense(creditor,200000,g1['id'],{creditor['id']:50000,payable['id']:150000})
def debt(u,gid):return [d for d in api(u,'GET','/debts/mine') if d['groupBudgetId']==gid and d['debtorUserId']==u['id'] and d['remainingAmount']>0]
def pay(u,d,amount):
 dest=api(u,'GET',f"/debts/{d['id']}/receiving-wallet")
 body={'recipientUserId':d['creditorUserId'],'fromWalletId':u['wallet'],'toWalletId':dest['walletId'],'amount':amount,'idempotencyKey':str(uuid.uuid4()),'expectedDebtVersion':d['version'],'expectedRoutingVersion':dest['routingVersion']}
 receipt=api(u,'POST',f"/debts/{d['id']}/payments",body)
 assert api(u,'GET','/wallet-transfers/by-request-key/'+body['idempotencyKey'])['id']==receipt['id']
pay(payable,next(d for d in debt(payable,g1['id']) if d['creditorUserId']==creditor['id']),50000)
history=group(settled,'Demo settled history',[payable]);expense(settled,100000,history['id'],{settled['id']:50000,payable['id']:50000},split_mode='EQUAL')
pay(payable,debt(payable,history['id'])[0],50000);api(settled,'DELETE',f"/group-budgets/{history['id']}")
event=api(organizer,'POST','/trips',{'name':'Demo gathering','startDate':str(today),'endDate':str(today+datetime.timedelta(days=2)),'totalLimit':800000})
ids=set()
for g in [g1,g2]:ids.update(m['userId'] for m in api(organizer,'GET',f"/group-budgets/{g['id']}/members"))
for uid in sorted(ids-{organizer['id']}):api(organizer,'POST',f"/trips/{event['id']}/members",{'userId':uid})
expense(organizer,90000,event['groupBudgetId'],{organizer['id']:30000,owner['id']:30000,payable['id']:30000})
time.sleep(2)
snapshot={}
for key,u in users.items():
 notices=api(u,'GET','/notifications')
 if notices:api(u,'PATCH',f"/notifications/{notices[0]['id']}/read")
 snapshot[key]={'name':u['name'],'email':u['email'],'demoPassword':password,'wallets':api(u,'GET','/wallets'),'statistics':api(u,'GET',f'/finance/statistics?year={today.year}&month={today.month}'),'debts':api(u,'GET','/debts/mine'),'groups':api(u,'GET','/group-budgets?kind=ALL'),'budget':api(u,'GET',f'/budgets/month?year={today.year}&month={today.month}')}
assert snapshot['new']['statistics']['recordedExpenses']['gross']==0
assert snapshot['owner']['statistics']['recordedExpenses']['gross']==300000
assert snapshot['creditor']['statistics']['debtRepayments']['received']==50000
assert snapshot['payable']['statistics']['recordedExpenses']['gross']==0
assert not any(g['id']==history['id'] for g in snapshot['settled']['groups'])
(out/'accounts.json').write_text(json.dumps(snapshot,ensure_ascii=False,indent=2),encoding='utf-8')
lines=['# Verified demo read-backs','',f'Run {a.run_id}, period {today.year}-{today.month:02d}, API {base}. Fictional password: {password}.','',
'| Account | Wallet balances | Gross | Receivable | Payable | Repaid received/sent |','|---|---|---|---|---|---|']
for key,s in snapshot.items():
 st=s['statistics'];lines.append('| '+s['email']+' | '+', '.join(str(w['balance']) for w in s['wallets'])+' | '+str(st['recordedExpenses']['gross'])+' | '+str(st['outstanding']['receivables'])+' | '+str(st['outstanding']['payables'])+' | '+str(st['debtRepayments']['received'])+'/'+str(st['debtRepayments']['sent'])+' |')
(out/'DEMO_ACCOUNTS_VERIFIED.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
print('Demo verified: '+str(out))
