#!/usr/bin/env python3
"""Offline-storage HTTP avatar contract for a completed Product runtime. No real provider keys."""
import argparse,base64,http.cookiejar,json,pathlib,subprocess,sys,urllib.error,urllib.request,uuid
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--run-id',required=True);a=p.parse_args()
if not a.run_id.startswith('test-') or not all(c.islower() or c.isdigit() or c=='-' for c in a.run_id):p.error('Use an owned test-* runtime')
v=dict(l.split('=',1) for l in (ROOT/'backend/target/bbit-runs'/a.run_id/'runtime.txt').read_text().splitlines() if '=' in l)
assert v['owner']=='runtime.sh' and v['project']=='bbit-'+a.run_id
config=json.loads(subprocess.check_output(['docker','inspect',v['project']+'-backend'],text=True))[0]
assert config['Id']==v['container_id']
assert not any(e.split('=',1)[1] for e in config['Config']['Env'] if e.startswith(('CLOUDINARY_CLOUD_NAME=','CLOUDINARY_API_KEY=','CLOUDINARY_API_SECRET='))),'This test requires absent provider credentials'
base='http://127.0.0.1:'+v['port']+'/api';jar=http.cookiejar.CookieJar();opener=urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))
csrf=json.load(opener.open(base+'/auth/csrf'))
registration=urllib.request.Request(base+'/auth/register',method='POST',data=json.dumps({'name':'Avatar contract','email':str(uuid.uuid4())+'@avatar.example.test','password':'TestOnly!2026'}).encode(),headers={'Content-Type':'application/json','X-XSRF-TOKEN':csrf['token']})
token=json.load(opener.open(registration))['token']
def request(method,path,body=None,mime='application/json',authorized=True):
 h={'Content-Type':mime}
 if authorized:h['Authorization']='Bearer '+token
 try:
  with urllib.request.urlopen(urllib.request.Request(base+path,method=method,data=body,headers=h),timeout=20) as r:return r.status,json.loads(r.read())
 except urllib.error.HTTPError as e:return e.code,json.loads(e.read())
boundary='bb-avatar-contract-'+uuid.uuid4().hex
png=base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl6VQAAAABJRU5ErkJggg==')
body=('--'+boundary+'\r\nContent-Disposition: form-data; name="file"; filename="avatar.png"\r\nContent-Type: image/png\r\n\r\n').encode()+png+('\r\n--'+boundary+'--\r\n').encode()
before=request('GET','/auth/me')[1]
anonymous=request('POST','/auth/me/avatar',body,'multipart/form-data; boundary='+boundary,False)[0]
assert anonymous in [401,403]
status,error=request('POST','/auth/me/avatar',body,'multipart/form-data; boundary='+boundary)
assert status==503,'Avatar endpoint must report unconfigured storage (requires completed Product source)'
after=request('GET','/auth/me')[1];assert after.get('avatarUrl')==before.get('avatarUrl')
status,removed=request('DELETE','/auth/me/avatar');assert status==200 and removed.get('avatarUrl') is None
print('PASS avatar auth, unconfigured-provider failure preservation and idempotent remove (no real provider call)')
