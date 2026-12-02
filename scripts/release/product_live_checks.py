#!/usr/bin/env python3
"""Run committed Product checks only against a verified disposable test-rc runtime."""
import argparse,datetime,json,os,pathlib,re,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--run-id',required=True);p.add_argument('--suite',choices=['security','notifications'],required=True);a=p.parse_args()
if not re.fullmatch(r'test-rc-[a-z0-9-]+',a.run_id):p.error('Only newly owned test-rc-* runtimes are allowed')
v=dict(l.split('=',1) for l in (ROOT/'backend/target/bbit-runs'/a.run_id/'runtime.txt').read_text().splitlines() if '=' in l)
assert v['owner']=='runtime.sh' and v['project']=='bbit-'+a.run_id
live=json.loads(subprocess.check_output(['docker','inspect',v['project']+'-backend']))[0]
assert live['Id']==v['container_id'] and live['Config']['Labels']['com.docker.compose.project']==v['project']
os.environ.update(BBIT_PROJECT=v['project'],BBIT_BACKEND_PORT=v['port'],BBIT_STANDALONE_FINANCE=v['standalone_finance'])
script=ROOT/'docs/evidence/MVP-HARDENING'/('bea_'+a.suite.replace('notifications','notification')+'_checks.py')
today=datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=7)))
source=script.read_text(encoding='utf-8').replace('2026-12-02',today.date().isoformat()).replace('"year": 2026','"year": '+str(today.year)).replace('"month": 12','"month": '+str(today.month))
sys.stdout.reconfigure(encoding='utf-8');sys.argv=[str(script),'http://127.0.0.1:'+v['port']+'/api',v['project']]
exec(compile(source,str(script),'exec'),{'__name__':'__main__','__file__':str(script)})
