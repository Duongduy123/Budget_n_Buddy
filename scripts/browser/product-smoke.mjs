import puppeteer from 'puppeteer-core';
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
const root=path.resolve(import.meta.dirname,'../..');
if(process.argv[2]&&!['both','payment','full','import','settlement'].includes(process.argv[2]))throw new Error('Use both, payment, full, import or settlement');
const runId=process.env.BB_BROWSER_RUN_ID;
if(!runId||!/^demo-browser-[a-z0-9-]+$/.test(runId))throw new Error('Set BB_BROWSER_RUN_ID to an assigned disposable demo/browser-test runtime');
const record=Object.fromEntries(fs.readFileSync(path.join(root,'backend/target/bbit-runs',runId,'runtime.txt'),'utf8').trim().split('\n').map(line=>{const at=line.indexOf('=');return [line.slice(0,at),line.slice(at+1)];}));
if(record.owner!=='runtime.sh'||record.project!=='bbit-'+runId)throw new Error('Runtime ownership mismatch');
const live=JSON.parse(execFileSync('docker',['inspect',record.project+'-backend'],{encoding:'utf8'}))[0];
if(live.Id!==record.container_id||live.Config.Labels['com.docker.compose.project']!==record.project||!live.State.Running)throw new Error('Live runtime identity mismatch');
const apiBase='http://127.0.0.1:'+record.port+'/api';
const browserPort=Number(process.env.BB_BROWSER_PORT||5600);
if(!fs.readFileSync(path.join(root,'frontend/build/web-rc-browser/main.dart.js'),'utf8').includes(apiBase))throw new Error('Rebuild Flutter Web with API_BASE_URL='+apiBase+' before running');
const output=path.join(root,'docs/evidence/RELEASE-ENGINEERING/rc-browser',new Date().toISOString().replace(/[:.]/g,'-'));
fs.mkdirSync(output,{recursive:true});
const server=http.createServer((req,res)=>{
 const target=path.resolve(root,'frontend/build/web-rc-browser','.'+decodeURIComponent(req.url.split('?')[0]));
 const allowed=path.join(root,'frontend/build/web-rc-browser')+path.sep;
 if(target!==path.join(root,'frontend/build/web-rc-browser')&&!target.startsWith(allowed)){res.writeHead(403);return res.end();}
 const file=fs.existsSync(target)&&fs.statSync(target).isFile()?target:path.join(root,'frontend/build/web-rc-browser/index.html');
 const mime={'.js':'text/javascript','.html':'text/html','.json':'application/json','.wasm':'application/wasm','.css':'text/css'};
 res.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');res.setHeader('Cache-Control','no-store');fs.createReadStream(file).pipe(res);
});
await new Promise(resolve=>server.listen(browserPort,'127.0.0.1',resolve));
const browser=await puppeteer.launch({executablePath:process.env.CHROME_EXECUTABLE||(process.platform==='win32'?'C:/Program Files/Google/Chrome/Application/chrome.exe':'/usr/bin/google-chrome'),headless:true,args:['--no-sandbox']});
const results={scope:'integrated Product and Release; unconfigured real storage'};
let current;
const delay=ms=>new Promise(r=>setTimeout(r,ms));
async function snapshot(page,name){
 fs.writeFileSync(path.join(output,name+'.txt'),await page.evaluate(()=>Array.from(document.querySelectorAll('flt-semantics,input')).map(e=>({role:e.getAttribute('role'),label:e.getAttribute('aria-label'),text:e.textContent,value:e.value})).filter(e=>e.role||e.label).map(e=>JSON.stringify(e)).join('\n')));
 await page.screenshot({path:path.join(output,name+'.png'),fullPage:false});
}
async function click(page,text,prefix=false){
 const handle=await page.evaluateHandle(({text,prefix})=>{
  const norm=s=>(s||'').normalize('NFD').replace(/\p{M}/gu,'').replace(/[\u0111\u0110]/g,'d').toLowerCase().replace(/\s+/g,' ').trim();
  return Array.from(document.querySelectorAll('flt-semantics')).filter(e=>{
   const value=norm(e.getAttribute('aria-label')||e.textContent),rect=e.getBoundingClientRect();
   return rect.width>0&&(value===norm(text)||(prefix&&value.startsWith(norm(text))));
  }).sort((a,b)=>(a.textContent.length-b.textContent.length))[0];
 },{text,prefix});
 const element=handle.asElement();if(!element)throw new Error('Missing UI control '+text);
 await element.click();await delay(800);
}
async function enable(page){
 await page.waitForFunction(()=>document.querySelector('flt-semantics-placeholder, flt-semantics'),{timeout:30000});
 const placeholder=await page.$('flt-semantics-placeholder');if(placeholder)await placeholder.evaluate(e=>e.click());await delay(2000);
 await page.evaluate(url=>{window.__bbApiBase=url},apiBase);
}
async function login(key){
 const context=await browser.createBrowserContext();const page=await context.newPage();current=page;
 await page.setViewport({width:390,height:844,deviceScaleFactor:1});
 await page.goto('http://127.0.0.1:'+browserPort,{waitUntil:'networkidle0'});await enable(page);
 const inputs=await page.$$('input');
 for(const [field,value] of [[inputs[0],key+'@demo.example.test'],[inputs[1],'DemoOnly!2026']]){
  await field.click();await delay(250);await field.type(value,{delay:40});
 }
 await click(page,'dang nhap');await delay(3000);
 return {context,page};
}
async function read(page,route){return page.evaluate(async route=>{
 const r=await fetch(window.__bbApiBase+route,{credentials:'include'});
 if(!r.ok)throw new Error('Read-back '+route+' failed '+r.status);return r.json();
},route);}
async function route(page,target){
 await page.goto('http://127.0.0.1:'+browserPort+'/#/'+target,{waitUntil:'networkidle0'});await enable(page);await delay(1500);
}
try{
 const context=await browser.createBrowserContext();const page=await context.newPage();current=page;
 await page.setViewport({width:390,height:844,deviceScaleFactor:1});
 const resume=process.env.BB_RC_BROWSER_FROM||'skeleton';if(!['skeleton','financial','avatar','recovery'].includes(resume))throw new Error('Invalid resume scope');results.resume=resume;let paused=resume==='skeleton';const waiting=[];
 await page.setRequestInterception(true);
 page.on('request',request=>{
  if(paused&&request.method()==='GET'&&request.url().startsWith(apiBase)&&/\/(wallets|transactions|trips|budgets|notifications|finance\/statistics)(\?|$|\/)/.test(request.url()))waiting.push(request);
  else request.continue().catch(()=>{});
 });
 await page.goto('http://127.0.0.1:'+browserPort,{waitUntil:'networkidle0'});await enable(page);
 async function fillLogin(key){const fields=await page.$$('input');if(fields.length!==2)throw new Error('Login fields missing');
  for(const [field,value] of [[fields[0],key+'@demo.example.test'],[fields[1],'DemoOnly!2026']]){await field.click();await delay(250);await field.type(value,{delay:45});}
  const logged=page.waitForResponse(r=>r.url().endsWith('/api/auth/login')&&r.request().method()==='POST',{timeout:30000}).catch(error=>({waitError:error}));
  await click(page,'dang nhap');if((await logged).status()!==200)throw new Error('UI login rejected');
  await page.waitForFunction(()=>Array.from(document.querySelectorAll('flt-semantics')).some(e=>e.textContent.trim()==='Nh\u00f3m chi ti\u00eau'),{timeout:20000});}
 await fillLogin('owner');if(resume==='skeleton'){await delay(800);
 await snapshot(page,'initial-delayed-skeleton');
 const skeleton=await page.evaluate(()=>Array.from(document.querySelectorAll('flt-semantics')).some(e=>/\u0110ang t\u1ea3i/.test((e.getAttribute('aria-label')||'')+e.textContent)));
 if(!waiting.length||!skeleton)throw new Error('Controlled initial load did not expose skeleton semantics');
 results.controlledInitialSkeleton=true;paused=false;await Promise.all(waiting.map(r=>r.continue().catch(()=>{})));await page.waitForNetworkIdle({idleTime:800,timeout:25000});await snapshot(page,'loaded-home');}else{await page.waitForNetworkIdle({idleTime:800,timeout:25000});}
 if(!['avatar','recovery'].includes(resume)){
 const initial=await read(page,'/finance/statistics');
 await click(page,'nhom chi tieu');await click(page,'tao nhom chi tieu');
 const name='RC representative group '+Date.now();const field=(await page.$$('input'))[0];await field.click();await delay(250);await field.type(name,{delay:25});
 const created=page.waitForResponse(r=>r.url().endsWith('/api/group-budgets')&&r.request().method()==='POST');await click(page,'tao nhom');if((await created).status()!==201)throw new Error('Group create rejected');
 const group=(await read(page,'/group-budgets')).find(g=>g.name===name);if(!group)throw new Error('Group read-back missing');
 await click(page,'them chi tieu');await click(page,'nhap thu cong',true);
 await (await page.$('input[aria-label="0"]')).click();await delay(250);await (await page.$('input[aria-label="0"]')).type('12000',{delay:50});
 await (await page.$('input[aria-label^="V"]')).type('RC representative expense',{delay:25});await click(page,'chon danh muc');await page.waitForSelector('[role=menuitem]');await delay(300);await (await page.$('[role=menuitem]')).click();await delay(900);
 const saved=page.waitForResponse(r=>r.url().endsWith('/api/transactions')&&r.request().method()==='POST');await click(page,'luu');if((await saved).status()!==201)throw new Error('Expense save rejected');await delay(1000);
 const ledger=await read(page,'/group-budgets/'+group.id+'/transactions');const after=await read(page,'/finance/statistics');
 if(ledger.length!==1||ledger[0].amount!==12000||after.recordedExpenses.gross-initial.recordedExpenses.gross!==12000)throw new Error('Representative financial mutation mismatch');
 fs.writeFileSync(path.join(output,'financial-readback.json'),JSON.stringify({group,ledger,initial,after},null,2));results.representativeFinancialMutation=true;}
 if(resume!=='recovery'){
 // Fresh Web restore must use the HttpOnly session rather than a persisted Bearer.
 await page.goto('http://127.0.0.1:'+browserPort+'/#/');await page.reload({waitUntil:'networkidle0'});await enable(page);await delay(1800);
 const beforeAvatar=await read(page,'/auth/me');await click(page,'ho so ca nhan');await click(page,'doi anh dai dien',true);await snapshot(page,'avatar-sheet');
 const chooser=page.waitForFileChooser({timeout:15000});await click(page,'thu vien');await (await chooser).accept([path.join(root,'scripts/release/fixtures/avatar.png')]);await delay(1200);await snapshot(page,'avatar-selected-preview');
 const upload=page.waitForResponse(r=>r.url().endsWith('/api/auth/me/avatar')&&r.request().method()==='POST');await click(page,'luu anh dai dien');const response=await upload;
 if(response.status()!==503)throw new Error('Expected configured-absent 503, got '+response.status());await delay(700);
 const headers=response.request().headers();if(!headers['x-xsrf-token']||headers.authorization)throw new Error('Restored Web multipart did not use cookie/CSRF');
 const afterAvatar=await read(page,'/auth/me');if(afterAvatar.id!==beforeAvatar.id||afterAvatar.avatarUrl!==beforeAvatar.avatarUrl)throw new Error('Failed upload changed authoritative avatar');
 const localAuthKeys=await page.evaluate(()=>Object.keys(localStorage).filter(k=>/auth[_\.]token|auth_token/.test(k)));
 if(localAuthKeys.length)throw new Error('Web persisted an authentication token');
 await snapshot(page,'avatar-unconfigured-error');fs.writeFileSync(path.join(output,'avatar-readback.json'),JSON.stringify({status:503,actor:afterAvatar.id,avatarUnchanged:true,cookieCsrf:true,bearerAbsent:true,localAuthKeysAbsent:true},null,2));
 results.browserFileSelection=true;results.multipartCookieCsrf=true;results.unconfiguredAvatarPreserved=true;results.webTokenNotPersisted=true;}
 // Only this disposable browser-test database is expired; owner demo is a different project.
 execFileSync('docker',['exec',record.project+'-postgres','psql','-U','bbit','-d','bbit','-v','ON_ERROR_STOP=1','-c','UPDATE spring_session SET expiry_time=0,last_access_time=0'],{stdio:'pipe'});
 await page.reload({waitUntil:'networkidle0'});await enable(page);await page.waitForFunction(()=>document.querySelectorAll('input').length===2,{timeout:15000});await snapshot(page,'expired-session-login');
 await fillLogin('new');await page.waitForNetworkIdle({idleTime:800,timeout:25000});const me=await read(page,'/auth/me');const stats=await read(page,'/finance/statistics');
 if(me.email!=='new@demo.example.test'||stats.recordedExpenses.gross!==0)throw new Error('Recovery/account isolation mismatch');
 const text=await page.evaluate(()=>document.body.textContent);if(text.includes('Group Owner'))throw new Error('Old actor data visible');
 await snapshot(page,'new-account-home');fs.writeFileSync(path.join(output,'account-recovery-readback.json'),JSON.stringify({email:me.email,gross:stats.recordedExpenses.gross},null,2));
 results.sessionExpiryRecovery=true;results.accountSwitchIsolation=true;results.status='PASS';console.log('PASS '+JSON.stringify(results));await context.close();
}catch(error){results.status='FAIL';results.error=String(error);if(current&&!current.isClosed())await snapshot(current,'failure');throw error;}
finally{fs.writeFileSync(path.join(output,'result.json'),JSON.stringify(results,null,2));console.log('Evidence: '+output);await browser.close();await new Promise(r=>server.close(r));}
