import fs from 'node:fs';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import YAML from 'yaml';
const root=path.resolve(import.meta.dirname,'../..');
const workflows=['.github/workflows/ci.yml','.github/workflows/delivery.yml'];
for(const f of workflows){
 const doc=YAML.parse(fs.readFileSync(path.join(root,f),'utf8'));
 if(!doc.on||!doc.jobs)throw new Error('Missing workflow keys '+f);
 if(Object.values(doc.jobs).some(j=>j['continue-on-error']||j.steps?.some(s=>s['continue-on-error'])))throw new Error('Unexpected ignored failure '+f);
 for(const job of Object.values(doc.jobs)){
  for(const step of job.steps||[]){
   if(step.run?.includes('| tee ')&&!step.run.includes('set -o pipefail'))throw new Error('Pipeline can mask a failed check: '+f);
  }
 }
 console.log('YAML parsed: '+f);
}
const env={...process.env,PUBLIC_HOST:'budget.example.com',POSTGRES_USER:'validation_only',POSTGRES_PASSWORD:'not_a_real_secret',BACKEND_IMAGE:'example/backend:commit',FRONTEND_IMAGE:'example/frontend:commit',BUDGETBUDDY_AI_MODE:'simulated',BUDGETBUDDY_PUSH_TRANSPORT_MODE:'simulated',FCM_CREDENTIALS_FILE:'/tmp/not-a-real-fcm.json',BBIT_PROJECT:'bbit-config-validation',BBIT_BACKEND_PORT:'58001',BB_DEMO_API_URL:'http://127.0.0.1:58001/api',BB_DEMO_FRONTEND_PORT:'58002'};
function render(files){
 const args=['compose',...files.flatMap(f=>['-f',f]),'config','--format','json'];
 const r=spawnSync('docker',args,{cwd:root,env,encoding:'utf8'});
 if(r.status!==0)throw new Error('Compose render failed: '+r.stderr);
 return JSON.parse(r.stdout);
}
const production=render(['docker-compose.production.yml']);
if(production.services.postgres.ports?.length||production.services.backend.ports?.length)throw new Error('Production DB/backend exposed');
if(production.services.backend.environment.SPRING_PROFILES_ACTIVE!=='postgres,release')throw new Error('Wrong release profile');
const demo=render(['docker-compose.yml','docker-compose.integration.yml','docker-compose.demo.yml']);
if(demo.services.postgres.ports?.length)throw new Error('Demo DB exposed');
if(demo.services.backend.env_file?.length)throw new Error('Developer env inherited');
fs.writeFileSync(path.join(root,'docs/evidence/RELEASE-ENGINEERING/config-validation.json'),JSON.stringify({workflows,productionServices:Object.keys(production.services),demoServices:Object.keys(demo.services),databasePublic:false,backendPublic:false,profile:production.services.backend.environment.SPRING_PROFILES_ACTIVE},null,2));
console.log('Compose topology checks passed (placeholder configuration only; no startup).');
