#!/usr/bin/env python3
"""Read-only HTTP checks in an ephemeral owned frontend container; requires assigned demo run."""
import argparse,json,os,pathlib,subprocess,time,urllib.request,uuid
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--run-id',required=True);p.add_argument('--frontend-image',required=True);a=p.parse_args()
v=dict(l.split('=',1) for l in (ROOT/'backend/target/bbit-runs'/a.run_id/'runtime.txt').read_text().splitlines() if '=' in l)
assert v['owner']=='runtime.sh' and v['project']=='bbit-'+a.run_id
project=v['project'];network=project+'_default'
def cmd(*args):return subprocess.check_output(['docker',*args],text=True).strip()
assert cmd('network','inspect','-f','{{index .Labels "com.docker.compose.project"}}',network)==project
name='bbrel-web-'+uuid.uuid4().hex[:12];owned=False;result={}
try:
 cmd('run','-d','--name',name,'--label','budgetbuddy.release.run='+name,'--network',network,'-p','127.0.0.1::80',a.frontend_image);owned=True
 port=cmd('port',name,'80/tcp').rsplit(':',1)[1];origin='http://127.0.0.1:'+port
 for _ in range(30):
  try:
   with urllib.request.urlopen(origin+'/healthz',timeout=2) as r:assert r.status==200
   break
  except Exception:time.sleep(1)
 else:raise RuntimeError('Frontend health failed')
 for route in ['/','/groups/example','/api/health']:
  with urllib.request.urlopen(origin+route,timeout=10) as r:result[route]={'status':r.status,'type':r.headers.get('Content-Type'),'cache':r.headers.get('Cache-Control')}
 assert 'html' in result['/groups/example']['type']
 with urllib.request.urlopen(origin+'/main.dart.js') as r:assert 'no-cache' in r.headers['Cache-Control']
finally:
 if owned:
  assert cmd('inspect','-f','{{index .Config.Labels "budgetbuddy.release.run"}}',name)==name
  cmd('rm','-f',name)
out=ROOT/'docs/evidence/RELEASE-ENGINEERING'/('container-check-'+name+'.json');out.write_text(json.dumps(result,indent=2));print(str(out))
