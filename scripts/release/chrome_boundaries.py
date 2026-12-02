#!/usr/bin/env python3
"""One bounded attempt of the existing full Chrome financial-boundary test files."""
import datetime,hashlib,json,os,pathlib,shutil,subprocess,sys,time
ROOT=pathlib.Path(__file__).resolve().parents[2]
flutter=os.environ.get('FLUTTER_CMD') or shutil.which('flutter')
if not flutter:sys.exit('Pinned Flutter is required; tests NOT RUN')
tests=sorted((ROOT/'frontend/test').glob('*financial*boundary*test.dart'))
assert len(tests)==3,'Review changed suite membership explicitly'
out=ROOT/'docs/evidence/RELEASE-ENGINEERING'/('rc-chrome-'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%SZ'));out.mkdir()
command=[flutter,'test','--platform','chrome','--no-pub','--concurrency=1','--timeout=60s','--reporter','expanded','--verbose',*[str(p.relative_to(ROOT/'frontend')) for p in tests]]
result={'files':[p.name for p in tests],'hashes':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in tests},'timeoutSeconds':240,'status':'UNVERIFIED'}
with (out/'chrome.log').open('wb') as log:
 process=subprocess.Popen(command,cwd=ROOT/'frontend',stdout=log,stderr=subprocess.STDOUT)
 try:
  code=process.wait(timeout=240);result['exit']=code
  result['status']='PASS' if code==0 else 'FAIL'
 except subprocess.TimeoutExpired:
  result['status']='BLOCKED';result['reason']='Existing Chrome/DDC test harness did not finish within 240 seconds'
  # The PID is this Popen invocation; never enumerate or kill unrelated Flutter/Chrome.
  if os.name=='nt':subprocess.run(['taskkill','/PID',str(process.pid),'/T','/F'],stdout=log,stderr=subprocess.STDOUT)
  else:process.terminate()
  try:process.wait(timeout=15)
  except subprocess.TimeoutExpired:process.kill();process.wait()
text=(out/'chrome.log').read_text(encoding='utf-8',errors='replace')
if result['status']=='PASS' and 'All tests passed!' not in text:result.update(status='UNVERIFIED',reason='No complete success summary')
(out/'result.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2));print('Evidence: '+str(out));sys.exit(0 if result['status']=='PASS' else 1)
