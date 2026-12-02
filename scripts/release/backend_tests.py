#!/usr/bin/env python3
# Owned PostgreSQL regression. No caller-selected DB/container and no shared cleanup.
import argparse,datetime,hashlib,json,os,pathlib,shutil,subprocess,sys,time,uuid,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--suite',choices=['unit','postgres','legacy','all'],default='all');p.add_argument('--tests',help='Comma-separated exact class names; still uses isolated DB');a=p.parse_args()
run='bbrel-test-'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d%H%M%S')+'-'+uuid.uuid4().hex[:6]
out=ROOT/'docs/evidence/RELEASE-ENGINEERING'/run;out.mkdir(parents=True)
classes={f.stem:f for f in (ROOT/'backend/src/test/java').rglob('*Test.java')}
legacy={n for n,f in classes.items() if 'BB_LEGACY_TEST_DB_URL' in f.read_text(encoding='utf-8')}
db={n for n,f in classes.items() if any(x in f.read_text(encoding='utf-8') for x in ['@SpringBootTest','DriverManager.getConnection','Flyway.configure','BB_TEST_DB_URL','spring.datasource'])}|legacy
selected=sorted(set(a.tests.split(',')) if a.tests else (set(classes) if a.suite=='all' else legacy if a.suite=='legacy' else db-legacy if a.suite=='postgres' else set(classes)-db))
if set(selected)-set(classes):p.error('Unknown tests: '+str(set(selected)-set(classes)))
maven=os.environ.get('MAVEN_CMD') or str(ROOT/'backend'/('mvnw.cmd' if os.name=='nt' else 'mvnw'))
if not pathlib.Path(maven).is_file():maven=shutil.which('mvn')
if not maven:sys.exit('Set MAVEN_CMD or install Maven 3.9.6; no test was run.')
results=[];owned=False
tracked=subprocess.check_output(['git','-C',str(ROOT),'ls-files','--cached','--others','--exclude-standard','-z']).decode().split('\0')
manifest={p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in sorted(set(tracked)) if p and (ROOT/p).is_file()}
(out/'source-files.json').write_text(json.dumps(manifest,indent=2))
subprocess.run(['git','-C',str(ROOT),'diff','--binary','--output='+str(out/'source.patch')],check=True)

def command(args,log=None,env=None):
 if log:
  with log.open('w',encoding='utf-8') as f:return subprocess.run(args,cwd=ROOT/'backend',env=env,stdout=f,stderr=subprocess.STDOUT).returncode
 return subprocess.run(args,check=True,capture_output=True,text=True).stdout.strip()

def sql(query):return command(['docker','exec',run,'psql','-U','bb_test','-d','postgres','-v','ON_ERROR_STOP=1','-tAc',query])
try:
 # run names cannot be supplied externally; refuse before claiming ownership.
 existing=subprocess.run(['docker','container','inspect',run],capture_output=True)
 if existing.returncode==0:raise RuntimeError('Resource collision; nothing cleaned')
 command(['docker','run','-d','--name',run,'--label','budgetbuddy.release.run='+run,'--tmpfs','/var/lib/postgresql/data','-p','127.0.0.1::5432','-e','POSTGRES_USER=bb_test','-e','POSTGRES_PASSWORD=bb_local_acceptance','-e','TZ=UTC','postgres:16-alpine']);owned=True
 for _ in range(60):
  if subprocess.run(['docker','exec',run,'pg_isready','-U','bb_test'],capture_output=True).returncode==0:break
  time.sleep(1)
 else:raise RuntimeError('Disposable PostgreSQL did not become ready')
 port=command(['docker','port',run,'5432/tcp']).rsplit(':',1)[1]
 env=os.environ.copy();env.update({'BB_TEST_DB_URL':f'jdbc:postgresql://127.0.0.1:{port}/bb_test','BB_ACCEPTANCE_DB_URL':f'jdbc:postgresql://127.0.0.1:{port}/bb_test','BB_LEGACY_TEST_DB_URL':f'jdbc:postgresql://127.0.0.1:{port}/budgetbuddy_testdb','BB_TEST_DB_USER':'bb_test','BB_TEST_DB_PASSWORD':'bb_local_acceptance','BUDGETBUDDY_AI_MODE':'simulated','BUDGETBUDDY_PUSH_TRANSPORT_MODE':'simulated','TZ':'UTC'})
 for name in ([','.join(selected)] if a.suite=='unit' and not a.tests else selected):
  for database in ['bb_test','budgetbuddy_testdb']:
   sql('DROP DATABASE IF EXISTS '+database+' WITH (FORCE)');sql('CREATE DATABASE '+database)
  report=out/(name if ',' not in name else 'unit');report.mkdir()
  def mvn(test,label):
   args=[maven,'-B','-Duser.timezone=Asia/Ho_Chi_Minh','-Dtest='+test,'-Dsurefire.reportsDirectory='+str(report/label), 'test']
   source=ROOT/'backend/target/surefire-reports'
   before={p.name:p.stat().st_mtime_ns for p in source.iterdir()} if source.exists() else {}
   code=command(args,report/(label+'.log'),env)
   target=report/(label+'-reports');target.mkdir(exist_ok=True)
   if source.exists():
    for artifact in source.iterdir():
     if artifact.is_file() and before.get(artifact.name)!=artifact.stat().st_mtime_ns:shutil.copy2(artifact,target)
   return code
  # Legacy fixtures assume a migrated empty schema; isolate their destructive cleanup per class.
  bootstrap=mvn('FlywayMigrationIntegrationTest','bootstrap') if name in legacy and name!='FlywayMigrationIntegrationTest' else 0
  code=mvn(name,'test') if bootstrap==0 else bootstrap
  results.append({'class':name,'exit':code,'bootstrap_exit':bootstrap});print(name+': '+str(code),flush=True)
finally:
 if owned:
  identity=command(['docker','inspect','-f','{{index .Config.Labels "budgetbuddy.release.run"}}',run])
  if identity!=run:raise RuntimeError('Cleanup ownership mismatch')
  command(['docker','rm','-f',run])
 (out/'results.json').write_text(json.dumps({'run':run,'source':command(['git','-C',str(ROOT),'rev-parse','HEAD']),'tests':results},indent=2))
print('Evidence: '+str(out));sys.exit(1 if not results or any(r['exit'] for r in results) else 0)
