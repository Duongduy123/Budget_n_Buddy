#!/usr/bin/env python3
"""Compose demo extension; only a demo-* runtime.sh-owned project may be extended."""
import argparse,json,os,pathlib,re,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('action',choices=['up','status','down']);p.add_argument('run_id');p.add_argument('--frontend-port',type=int,default=5556);a=p.parse_args()
if not re.fullmatch(r'demo-[a-z0-9-]+',a.run_id):p.error('Requires demo-* owned runtime')
run=ROOT/'backend/target/bbit-runs'/a.run_id
v=dict(l.split('=',1) for l in (run/'runtime.txt').read_text().splitlines() if '=' in l)
assert v['owner']=='runtime.sh' and v['project']=='bbit-'+a.run_id
env=os.environ.copy();env.update({'BBIT_PROJECT':v['project'],'BBIT_BACKEND_PORT':v['port'],'BBIT_STANDALONE_FINANCE':v['standalone_finance'],'BB_DEMO_API_URL':'http://127.0.0.1:'+str(a.frontend_port)+'/api','BB_DEMO_FRONTEND_PORT':str(a.frontend_port)})
compose=['docker','compose','-f','docker-compose.yml','-f','docker-compose.integration.yml','-f','docker-compose.demo.yml','-p',v['project']]
marker=run/'frontend-owner.json'
def output(args):return subprocess.check_output(args,cwd=ROOT,env=env,text=True).strip()
if a.action=='up':
 assert not marker.exists(),'Frontend already assigned'
 assert not output(['docker','ps','-aq','--filter','label=com.docker.compose.project='+v['project'],'--filter','label=com.docker.compose.service=frontend']),'Refuse existing frontend'
 subprocess.run(compose+['up','-d','--no-deps','--build','frontend'],cwd=ROOT,env=env,check=True)
 cid=output(compose+['ps','-q','frontend']);assert cid
 marker.write_text(json.dumps({'container':cid,'project':v['project'],'port':a.frontend_port}))
 print('Demo UI: http://127.0.0.1:'+str(a.frontend_port))
elif a.action=='status':
 print((run/'runtime.txt').read_text());print(marker.read_text() if marker.exists() else 'No demo frontend extension')
else:
 if marker.exists():
  own=json.loads(marker.read_text());cid=own['container']
  assert output(['docker','inspect','-f','{{index .Config.Labels "com.docker.compose.project"}}',cid])==v['project']
  subprocess.run(['docker','rm','-f',cid],check=True);marker.unlink()
 print('Frontend extension removed. Backend/data teardown remains: bash scripts/compose-smoke/runtime.sh down '+a.run_id)
