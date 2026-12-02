#!/usr/bin/env python3
"""Committed-spec comparison and restart determinism on an owned test-rc backend."""
import argparse,datetime,hashlib,json,pathlib,re,subprocess,sys,time,urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--run-id',required=True);a=p.parse_args()
if not re.fullmatch(r'test-rc-[a-z0-9-]+',a.run_id):p.error('Only test-rc-* owned targets')
v=dict(l.split('=',1) for l in (ROOT/'backend/target/bbit-runs'/a.run_id/'runtime.txt').read_text().splitlines() if '=' in l)
assert v['owner']=='runtime.sh' and v['project']=='bbit-'+a.run_id
live=json.loads(subprocess.check_output(['docker','inspect',v['project']+'-backend']))[0]
assert live['Id']==v['container_id'] and live['Config']['Labels']['com.docker.compose.project']==v['project']
out=ROOT/'docs/evidence/RELEASE-ENGINEERING'/('rc-openapi-'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%SZ'));out.mkdir()
origin='http://127.0.0.1:'+v['port']
def export(label):
 for suffix,name in [('', 'json'),('.yaml','yaml')]:
  with urllib.request.urlopen(origin+'/v3/api-docs'+suffix,timeout=30) as response:(out/(label+'.'+name)).write_bytes(response.read())
 with (out/(label+'-check.txt')).open('wb') as log:subprocess.run([sys.executable,str(ROOT/'docs/api/check_openapi.py'),str(out/(label+'.json')),'--committed',str(ROOT/'docs/api/openapi.json')],stdout=log,stderr=subprocess.STDOUT,check=True)
export('before')
subprocess.run(['docker','restart',live['Id']],check=True,capture_output=True)
for _ in range(90):
 try:
  with urllib.request.urlopen(origin+'/api/health',timeout=2) as response:
   if response.status==200:break
 except Exception:pass
 time.sleep(1)
else:raise RuntimeError('Owned backend did not return healthy')
export('after')
a_doc=json.loads((out/'before.json').read_bytes());b_doc=json.loads((out/'after.json').read_bytes())
assert a_doc==b_doc,'JSON structure changed across restart'
raw_yaml_match=(out/'before.yaml').read_bytes()==(out/'after.yaml').read_bytes()
code="import fs from 'node:fs';import YAML from './scripts/browser/node_modules/yaml/dist/index.js';process.stdout.write(JSON.stringify(process.argv.slice(1).map(p=>YAML.parse(fs.readFileSync(p,'utf8')))));"
yaml_docs=json.loads(subprocess.check_output(['node','--input-type=module','-e',code,str(out/'before.yaml'),str(out/'after.yaml')],cwd=ROOT))
assert yaml_docs[0]==yaml_docs[1]==a_doc,'YAML structural drift'
canonical_before=json.dumps(a_doc,sort_keys=True,ensure_ascii=False).encode()
canonical_after=json.dumps(b_doc,sort_keys=True,ensure_ascii=False).encode()
assert canonical_before==canonical_after
result={'status':'PASS_STRUCTURAL','paths':len(a_doc['paths']),'operations':sum(m in ['get','post','put','patch','delete'] for path in a_doc['paths'].values() for m in path),'committedStructuralMatch':True,'restartJsonStructuralMatch':True,'canonicalJsonDeterministic':True,'restartYamlStructuralMatch':True,'restartYamlByteMatch':raw_yaml_match,'backendContainerIdUnchanged':json.loads(subprocess.check_output(['docker','inspect',v['project']+'-backend']))[0]['Id']==live['Id']}
(out/'result.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result));print('Evidence: '+str(out))
