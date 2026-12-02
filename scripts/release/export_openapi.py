#!/usr/bin/env python3
import argparse,json,pathlib,urllib.request,subprocess,sys
p=argparse.ArgumentParser();p.add_argument('base_url');p.add_argument('output');a=p.parse_args()
with urllib.request.urlopen(a.base_url.rstrip('/')+'/v3/api-docs',timeout=30) as r: spec=json.load(r)
assert spec.get('openapi','').startswith('3.')
assert '/api/finance/statistics' in spec['paths']
assert any('group-budgets' in s for s in spec['paths'])
path=pathlib.Path(a.output);path.parent.mkdir(parents=True,exist_ok=True);path.write_text(json.dumps(spec,ensure_ascii=False,indent=2,sort_keys=True),encoding='utf-8')
print('Exported '+str(len(spec['paths']))+' paths')

root=pathlib.Path(__file__).resolve().parents[2]
subprocess.run([sys.executable,str(root/"docs/api/check_openapi.py"),str(path),"--committed",str(root/"docs/api/openapi.json")],check=True)
