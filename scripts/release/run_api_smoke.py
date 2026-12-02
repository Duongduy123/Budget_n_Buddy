#!/usr/bin/env python3
"""One fresh owned API acceptance runtime; preserve evidence and always clean only its own run."""
import datetime,json,os,pathlib,shutil,subprocess,sys,uuid
ROOT=pathlib.Path(__file__).resolve().parents[2]
run='test-api-'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d%H%M%S')+'-'+uuid.uuid4().hex[:6]
out=ROOT/'docs/evidence/RELEASE-ENGINEERING'/run;out.mkdir(parents=True)
bash=shutil.which('bash')
if os.name=='nt':bash=str(pathlib.Path(os.environ['ProgramFiles'])/'Git/bin/bash.exe')
env=os.environ.copy();env['BBIT_STANDALONE_FINANCE']='true';started=False;primary=1;cleanup=None
def call(args,log):
 with (out/log).open('w',encoding='utf-8') as f:return subprocess.run(args,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT).returncode
try:
 if call([bash,'scripts/compose-smoke/runtime.sh','up',run],'startup.log')!=0:raise RuntimeError('Owned startup failed; see evidence')
 started=True
 record=ROOT/'backend/target/bbit-runs'/run/'runtime.txt';(out/'runtime.txt').write_bytes(record.read_bytes())
 v=dict(l.split('=',1) for l in record.read_text().splitlines() if '=' in l)
 env.update({'BBIT_PROJECT':v['project'],'BBIT_BACKEND_PORT':v['port'],'PYTHONIOENCODING':'utf-8'})
 primary=call([sys.executable,'scripts/release/api_journeys.py','http://127.0.0.1:'+v['port']+'/api',v['project']],'journeys.log')
 if primary==0:primary=call([sys.executable,'scripts/release/export_openapi.py','http://127.0.0.1:'+v['port'],str(out/'openapi.json')],'openapi.log')
finally:
 if started:cleanup=call([bash,'scripts/compose-smoke/runtime.sh','down',run],'teardown.log')
 (out/'result.json').write_text(json.dumps({'run':run,'acceptanceExit':primary,'cleanupExit':cleanup},indent=2))
print('Evidence: '+str(out));sys.exit(0 if primary==0 and cleanup==0 else 1)
