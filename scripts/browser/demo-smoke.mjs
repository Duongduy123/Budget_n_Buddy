import puppeteer from 'puppeteer-core';
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
const root=path.resolve(import.meta.dirname,'../..');
const runId=process.env.BB_BROWSER_RUN_ID;
if(!runId||!/^demo-browser-[a-z0-9-]+$/.test(runId))throw new Error('Set BB_BROWSER_RUN_ID to an assigned disposable demo/browser-test runtime');
const record=Object.fromEntries(fs.readFileSync(path.join(root,'backend/target/bbit-runs',runId,'runtime.txt'),'utf8').trim().split('\n').map(line=>{const at=line.indexOf('=');return [line.slice(0,at),line.slice(at+1)];}));
if(record.owner!=='runtime.sh'||record.project!=='bbit-'+runId)throw new Error('Runtime ownership mismatch');
const live=JSON.parse(execFileSync('docker',['inspect',record.project+'-backend'],{encoding:'utf8'}))[0];
if(live.Id!==record.container_id||live.Config.Labels['com.docker.compose.project']!==record.project||!live.State.Running)throw new Error('Live runtime identity mismatch');
const apiBase='http://127.0.0.1:'+record.port+'/api';
const browserPort=Number(process.env.BB_BROWSER_PORT||5556);
if(!fs.readFileSync(path.join(root,'frontend/build/web/main.dart.js'),'utf8').includes(apiBase))throw new Error('Rebuild Flutter Web with API_BASE_URL='+apiBase+' before running');
const output=path.join(root,'docs/evidence/RELEASE-ENGINEERING/browser',new Date().toISOString().replace(/[:.]/g,'-'));
fs.mkdirSync(output,{recursive:true});
const server=http.createServer((req,res)=>{
 const target=path.resolve(root,'frontend/build/web','.'+decodeURIComponent(req.url.split('?')[0]));
 const allowed=path.join(root,'frontend/build/web')+path.sep;
 if(target!==path.join(root,'frontend/build/web')&&!target.startsWith(allowed)){res.writeHead(403);return res.end();}
 const file=fs.existsSync(target)&&fs.statSync(target).isFile()?target:path.join(root,'frontend/build/web/index.html');
 const mime={'.js':'text/javascript','.html':'text/html','.json':'application/json','.wasm':'application/wasm','.css':'text/css'};
 res.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');res.setHeader('Cache-Control','no-store');fs.createReadStream(file).pipe(res);
});
await new Promise(resolve=>server.listen(browserPort,'127.0.0.1',resolve));
const browser=await puppeteer.launch({executablePath:process.env.CHROME_EXECUTABLE||'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true,args:['--no-sandbox']});
try{
 const page=await browser.newPage();await page.setViewport({width:390,height:844,deviceScaleFactor:1});
 await page.goto('http://127.0.0.1:'+browserPort,{waitUntil:'networkidle0'});
 await page.evaluate(url=>{window.__bbApiBase=url;},apiBase);
 await page.waitForSelector('flt-semantics-placeholder',{timeout:30000});
 await page.evaluate(()=>document.querySelector('flt-semantics-placeholder').click());
 await new Promise(r=>setTimeout(r,2000));
 const snapshot=async(name)=>{
  fs.writeFileSync(path.join(output,name+'.txt'),await page.evaluate(()=>Array.from(document.querySelectorAll('flt-semantics,input,button')).map(e=>({tag:e.tagName,role:e.getAttribute('role'),label:e.getAttribute('aria-label'),text:e.textContent,value:e.value})).filter(e=>e.label||e.role||e.tag==='INPUT').map(e=>JSON.stringify(e)).join('\n')));
  await page.screenshot({path:path.join(output,name+'.png'),fullPage:true});
 };
 await snapshot('login');
 const clickText=async(text)=>{
  const handle=await page.evaluateHandle(t=>Array.from(document.querySelectorAll('flt-semantics')).find(e=>(e.getAttribute('aria-label')===t||e.textContent.trim()===t||(e.getAttribute('role')==='button'&&e.textContent.trim().startsWith(t+'\n')))&&e.getBoundingClientRect().width>0),text);
  const element=handle.asElement();if(!element)throw new Error('Missing UI control '+text);await element.click();await new Promise(r=>setTimeout(r,700));
 };
 const inputs=await page.$$('input');if(inputs.length!==2)throw new Error('Login fields missing');
 await inputs[0].click();await new Promise(r=>setTimeout(r,250));await inputs[0].type('owner@demo.example.test',{delay:40});await inputs[1].click();await new Promise(r=>setTimeout(r,250));await inputs[1].type('DemoOnly!2026',{delay:70});
 if(await inputs[1].evaluate(e=>e.value)!=='DemoOnly!2026')throw new Error('Password input not settled');
 await clickText('\u0110\u0103ng nh\u1eadp');await page.waitForFunction(()=>Array.from(document.querySelectorAll('flt-semantics')).some(e=>e.textContent.trim()==='Nh\u00f3m chi ti\u00eau'),{timeout:15000});await snapshot('owner-home');
 await clickText('Nh\u00f3m chi ti\u00eau');await snapshot('group-list');
 await clickText('T\u1ea1o nh\u00f3m chi ti\u00eau');await snapshot('create-group');
 const createdName='Browser group '+Date.now();
 const groupInputs=await page.$$('input');await groupInputs[0].click();await new Promise(r=>setTimeout(r,250));await groupInputs[0].type(createdName,{delay:50});if(await groupInputs[0].evaluate(e=>e.value)!==createdName)throw new Error('Group name not settled');
 const creation=page.waitForResponse(r=>r.url().endsWith('/api/group-budgets')&&r.request().method()==='POST');
 await clickText('T\u1ea1o nh\u00f3m');if((await creation).status()!==201)throw new Error('Group creation failed');
 const groupRead=await page.evaluate(async()=>{
  const r=await fetch(window.__bbApiBase+'/group-budgets',{credentials:'include'});
  return {status:r.status,body:await r.json()};
 });
 if(groupRead.status!==200||!groupRead.body.some(g=>g.name===createdName&&g.eventId==null))throw new Error('Created group missing in API read-back');
 const created=groupRead.body.find(g=>g.name===createdName);
 fs.writeFileSync(path.join(output,'created-group-readback.json'),JSON.stringify(created,null,2));
 await snapshot('created-group-detail');await clickText('Th\u00eam chi ti\u00eau');await snapshot('expense-source');await clickText('Nh\u1eadp th\u1ee7 c\u00f4ng');await snapshot('expense-form');
 await (await page.$('input[aria-label="0"]')).click();await new Promise(r=>setTimeout(r,150));
 await (await page.$('input[aria-label="0"]')).type('12000',{delay:60});
 await (await page.$('input[aria-label^="V"]')).type('Browser expense',{delay:50});
 await clickText('Ch\u1ecdn danh m\u1ee5c');await snapshot('category-picker');
 await (await page.$('[role="menuitem"]')).click();await new Promise(r=>setTimeout(r,400));
 const saveResponse=page.waitForResponse(r=>r.url().endsWith('/api/transactions')&&r.request().method()==='POST');await clickText('L\u01b0u');if((await saveResponse).status()!==201)throw new Error('Expense save failed');await new Promise(r=>setTimeout(r,700));await snapshot('expense-saved');
 const ledger=await page.evaluate(async(id)=>{
  const r=await fetch(window.__bbApiBase+'/group-budgets/'+id+'/transactions',{credentials:'include'});return {status:r.status,body:await r.json()};
 },created.id);
 if(ledger.status!==200||ledger.body.length!==1||ledger.body[0].amount!==12000||ledger.body[0].groupBudgetId!==created.id)throw new Error('Expense read-back mismatch');
 fs.writeFileSync(path.join(output,'expense-readback.json'),JSON.stringify(ledger,null,2));
 await clickText('Qu\u1ea3n l\u00fd nh\u00f3m');await snapshot('manage-group');await clickText('L\u01b0u tr\u1eef nh\u00f3m');await snapshot('archive-confirm');
 const beforeArchive=await page.evaluate(async()=>{const r=await fetch(window.__bbApiBase+'/finance/statistics',{credentials:'include'});return r.json();});
 const archiveResponse=page.waitForResponse(r=>r.url().endsWith('/api/group-budgets/'+created.id)&&r.request().method()==='DELETE');
 await clickText('L\u01b0u tr\u1eef');if((await archiveResponse).status()!==204)throw new Error('Archive failed');
 await new Promise(r=>setTimeout(r,700));await snapshot('archived-list');
 const afterArchive=await page.evaluate(async(id)=>{
  const groups=await (await fetch(window.__bbApiBase+'/group-budgets',{credentials:'include'})).json();
  const statistics=await (await fetch(window.__bbApiBase+'/finance/statistics',{credentials:'include'})).json();
  return {absent:!groups.some(g=>g.id===id),statistics};
 },created.id);
 if(!afterArchive.absent||afterArchive.statistics.recordedExpenses.gross!==beforeArchive.recordedExpenses.gross)throw new Error('Archive changed gross/history');
 fs.writeFileSync(path.join(output,'archive-readback.json'),JSON.stringify(afterArchive,null,2));
 await clickText('Quay l\u1ea1i');await new Promise(r=>setTimeout(r,4500));await clickText('H\u1ed3 s\u01a1 c\u00e1 nh\u00e2n');await snapshot('profile');
 await page.mouse.move(200,600);await page.mouse.wheel({deltaY:900});await new Promise(r=>setTimeout(r,700));
 await clickText('\u0110\u0103ng xu\u1ea5t');
 await page.waitForFunction(()=>document.querySelectorAll('input').length===2,{timeout:15000});
 const switched=await page.$$('input');
 await switched[0].click();await new Promise(r=>setTimeout(r,250));await switched[0].type('new@demo.example.test',{delay:50});
 await switched[1].click();await new Promise(r=>setTimeout(r,250));await switched[1].type('DemoOnly!2026',{delay:70});
 await clickText('\u0110\u0103ng nh\u1eadp');await page.waitForFunction(()=>Array.from(document.querySelectorAll('flt-semantics')).some(e=>e.textContent.includes('New User')),{timeout:15000});
 const switchedRead=await page.evaluate(async()=>{
  return {me:await (await fetch(window.__bbApiBase+'/auth/me',{credentials:'include'})).json(),statistics:await (await fetch(window.__bbApiBase+'/finance/statistics',{credentials:'include'})).json(),text:document.body.textContent};
 });
 if(switchedRead.me.email!=='new@demo.example.test'||switchedRead.statistics.recordedExpenses.gross!==0||switchedRead.text.includes('Group Owner'))throw new Error('Account isolation failed');
 fs.writeFileSync(path.join(output,'switched-readback.json'),JSON.stringify({email:switchedRead.me.email,statistics:switchedRead.statistics},null,2));
 await snapshot('new-user-home');
 fs.writeFileSync(path.join(output,'result.json'),JSON.stringify({viewport:{width:390,height:844},groupCreated:true,expenseCreated:true,archivePreservedGross:true,accountSwitch:true},null,2));





 console.log('Saved mobile browser inspection to '+output);
}finally{await browser.close();await new Promise(r=>server.close(r));}
