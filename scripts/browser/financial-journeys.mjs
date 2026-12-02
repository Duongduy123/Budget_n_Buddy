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
const browserPort=Number(process.env.BB_BROWSER_PORT||5560);
if(!fs.readFileSync(path.join(root,'frontend/build/web-browser-finance/main.dart.js'),'utf8').includes(apiBase))throw new Error('Rebuild Flutter Web with API_BASE_URL='+apiBase+' before running');
const output=path.join(root,'docs/evidence/RELEASE-ENGINEERING/browser-finance',new Date().toISOString().replace(/[:.]/g,'-'));
fs.mkdirSync(output,{recursive:true});
const server=http.createServer((req,res)=>{
 const target=path.resolve(root,'frontend/build/web-browser-finance','.'+decodeURIComponent(req.url.split('?')[0]));
 const allowed=path.join(root,'frontend/build/web-browser-finance')+path.sep;
 if(target!==path.join(root,'frontend/build/web-browser-finance')&&!target.startsWith(allowed)){res.writeHead(403);return res.end();}
 const file=fs.existsSync(target)&&fs.statSync(target).isFile()?target:path.join(root,'frontend/build/web-browser-finance/index.html');
 const mime={'.js':'text/javascript','.html':'text/html','.json':'application/json','.wasm':'application/wasm','.css':'text/css'};
 res.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');res.setHeader('Cache-Control','no-store');fs.createReadStream(file).pipe(res);
});
await new Promise(resolve=>server.listen(browserPort,'127.0.0.1',resolve));
const browser=await puppeteer.launch({executablePath:process.env.CHROME_EXECUTABLE||(process.platform==='win32'?'C:/Program Files/Google/Chrome/Application/chrome.exe':'/usr/bin/google-chrome'),headless:true,args:['--no-sandbox']});
const results={scope:'common MVP only; excludes avatar and final Product acceptance'};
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
 if(!process.argv[2]||['payment','both','full'].includes(process.argv[2])){
  const {context,page}=await login('payable');
  const before={debts:await read(page,'/debts/mine'),wallets:await read(page,'/wallets'),statistics:await read(page,'/finance/statistics')};
  await route(page,'debts');await snapshot(page,'debts-before');
  await click(page,'Demo household',true);await snapshot(page,'payment-form');
  let paidDebt,total=0;
  for(const [index,amount] of (process.argv[2]==='full'?[[2,null]]:[[1,20000],[2,null]])){
   if(index===2&&process.argv[2]!=='full'){
    await route(page,'debts');await snapshot(page,'debts-after-partial');
    await click(page,'Demo household',true);
   }
   const inputs=await page.$$('input');if(inputs.length!==1)throw new Error('Expected debt amount field');
   const value=amount??await page.evaluate(()=>{
    const line=Array.from(document.querySelectorAll('flt-semantics')).map(e=>e.textContent.match(/^C\u00f2n n\u1ee3 ([\d.]+) /)).find(Boolean);
    if(!line)throw new Error('Remaining debt not rendered');return Number(line[1].replaceAll('.',''));
   });
   await inputs[0].click();await delay(250);await page.keyboard.down('Control');await page.keyboard.press('a');await page.keyboard.up('Control');await inputs[0].press('Backspace');await inputs[0].type(String(value),{delay:60});if(await inputs[0].evaluate(e=>e.value)!==String(value))throw new Error('Payment amount input not settled');
   await click(page,'vi nguon',true);await page.waitForSelector('[role=menuitem]');await click(page,'Everyday',true);
   await click(page,'xem lai thanh toan');await snapshot(page,'payment-review-'+index);
   const response=page.waitForResponse(r=>/\/api\/debts\/\d+\/payments$/.test(r.url())&&r.request().method()==='POST',{timeout:15000}).catch(error=>({waitError:error}));
   await click(page,'xac nhan thanh toan');const httpResponse=await response;if(httpResponse.waitError)throw httpResponse.waitError;
   if(![200,201].includes(httpResponse.status()))throw new Error('Payment rejected '+httpResponse.status()+' '+await httpResponse.text());
   const receipt=await httpResponse.json();if(receipt.amount!==value||!receipt.debtId)throw new Error('Receipt mismatch');
   if(paidDebt&&paidDebt!==receipt.debtId)throw new Error('Full repayment selected a different debt');paidDebt=receipt.debtId;total+=value;
   await delay(1500);
   const debt=(await read(page,'/debts/mine')).find(d=>d.id===paidDebt);
   const initial=before.debts.find(d=>d.id===paidDebt);
   if(!debt||debt.remainingAmount!==initial.remainingAmount-total)throw new Error('Debt read-back mismatch');
   if(index===1&&debt.remainingAmount<=0)throw new Error('Partial payment was not partial');
   if(index===2&&debt.remainingAmount!==0)throw new Error('Full repayment did not settle');
   const request=JSON.parse(httpResponse.request().postData());
   const recovered=await read(page,'/wallet-transfers/by-request-key/'+request.idempotencyKey);
   if(recovered.id!==receipt.id)throw new Error('Receipt lookup mismatch');
   fs.writeFileSync(path.join(output,'payment-'+index+'-readback.json'),JSON.stringify({receipt,debt},null,2));
   await snapshot(page,'payment-result-'+index);results[index===1?'partialPayment':'fullRepayment']=true;fs.writeFileSync(path.join(output,'result.json'),JSON.stringify(results,null,2));
  }
  const after={wallets:await read(page,'/wallets'),statistics:await read(page,'/finance/statistics')};
  const balance=x=>x.reduce((sum,w)=>sum+w.balance,0);
  if(balance(before.wallets)-balance(after.wallets)!==total||after.statistics.recordedExpenses.gross!==before.statistics.recordedExpenses.gross)throw new Error('Wallet/gross read-back mismatch');
  fs.writeFileSync(path.join(output,'payment-finance-readback.json'),JSON.stringify({before,after,total},null,2));
  if(process.argv[2]!=='full')results.partialPayment=true;results.fullRepayment=true;results.receiptRecoveryReadback=true;results.repaymentPreservesGross=true;
  await context.close();
 }
 if(!process.argv[2]||['import','both'].includes(process.argv[2])){
  const {context,page}=await login('organizer');
  const me=await read(page,'/auth/me');const groups=await read(page,'/group-budgets?kind=ALL');
  const sources=groups.filter(g=>['Demo household','Demo source group'].includes(g.name));
  if(sources.length!==2)throw new Error('Expected two source groups');
  const before={};const expected=new Set([me.id]);
  for(const g of sources){before[g.id]=await read(page,'/group-budgets/'+g.id+'/members');for(const m of before[g.id])expected.add(m.userId);}
  await route(page,'trips');await snapshot(page,'events-before');await click(page,'tao su kien');await snapshot(page,'event-create-form');
  const name='Browser imported Event '+Date.now();const input=(await page.$$('input'))[0];await input.click();await delay(200);await input.type(name,{delay:35});
  await click(page,'them thanh vien tu nhom khac',true);await snapshot(page,'import-sources');
  await click(page,'Demo household');await click(page,'Demo source group');await snapshot(page,'import-candidates');
  await click(page,'chon tat ca',true);await snapshot(page,'import-selection');
  await click(page,'tao chuyen di');await delay(3500);await snapshot(page,'import-results');
  const trip=(await read(page,'/trips')).find(t=>t.name===name);if(!trip)throw new Error('Created Event missing');
  const members=await read(page,'/trips/'+trip.id+'/members');
  if(members.length!==expected.size||new Set(members.map(m=>m.userId)).size!==expected.size||members.some(m=>!expected.has(m.userId)))throw new Error('Imported members not deduplicated union');
  if(sources.some(g=>g.id===trip.groupBudgetId))throw new Error('Event reused source group');
  for(const g of sources){if(JSON.stringify(await read(page,'/group-budgets/'+g.id+'/members'))!==JSON.stringify(before[g.id]))throw new Error('Source membership changed');}
  fs.writeFileSync(path.join(output,'import-readback.json'),JSON.stringify({trip,members,sourceMembers:before,expectedUserIds:[...expected]},null,2));
  results.multiGroupImport=true;results.independentEventGroup=true;results.sourceMembershipsUnchanged=true;results.uniqueImportedMembers=members.length;
  await click(page,'xong');await snapshot(page,'events-after-import');await context.close();
 }

 if(!process.argv[2]||['settlement','both'].includes(process.argv[2])){
  const owner=await login('organizer');const page=owner.page;
  const existing=await read(page,'/group-budgets?kind=ALL');
  const household=existing.find(g=>g.name==='Demo household');
  const payable=(await read(page,'/group-budgets/'+household.id+'/members')).find(m=>m.name==='Payable Member');
  if(!payable)throw new Error('Fictional member fixture missing');
  async function fixtureWrite(route,body){return page.evaluate(async({route,body})=>{
   const csrf=await (await fetch(window.__bbApiBase+'/auth/csrf',{credentials:'include'})).json();
   const response=await fetch(window.__bbApiBase+route,{method:'POST',credentials:'include',headers:{'Content-Type':'application/json','X-XSRF-TOKEN':csrf.token},body:JSON.stringify(body)});
   if(!response.ok)throw new Error('Fixture setup rejected '+response.status);return response.json();
  },{route,body});}
  const group=await fixtureWrite('/group-budgets',{name:'Browser settlement group '+Date.now(),tag:'FRIENDS'});
  await fixtureWrite('/group-budgets/'+group.id+'/members',{userId:payable.userId});
  await page.reload({waitUntil:'networkidle0'});await enable(page);await delay(1500);await click(page,'nhom chi tieu');
  await click(page,group.name,true);await click(page,'them chi tieu');await click(page,'nhap thu cong',true);
  const initialStats=await read(page,'/finance/statistics');
  const amountInput=await page.$('input[aria-label="0"]');await amountInput.click();await delay(250);await amountInput.type('40000',{delay:60});
  const description=await page.$('input[aria-label^="V"]');await description.type('Browser shared settlement expense',{delay:30});
  await click(page,'chon danh muc');await page.waitForSelector('[role=menuitem]');await (await page.$('[role=menuitem]')).click();await delay(500);
  await snapshot(page,'shared-expense-review');
  const saved=page.waitForResponse(r=>r.url().endsWith('/api/transactions')&&r.request().method()==='POST',{timeout:15000}).catch(error=>({waitError:error}));
  await click(page,'luu');const savedResponse=await saved;if(savedResponse.waitError)throw savedResponse.waitError;
  if(savedResponse.status()!==201)throw new Error('Shared expense rejected '+savedResponse.status());
  const submitted=JSON.parse(savedResponse.request().postData());
  if(submitted.splitMode!=='EQUAL'||submitted.participantUserIds.length!==2||submitted.groupBudgetId!==group.id)throw new Error('Explicit shared allocation missing');
  await delay(1500);
  const ledger=await read(page,'/group-budgets/'+group.id+'/transactions');if(ledger.length!==1||ledger[0].amount!==40000)throw new Error('Shared expense missing in read-back');
  const shares=await read(page,'/group-budgets/'+group.id+'/transactions/'+ledger[0].id+'/splits');
  if(shares.length!==2||shares.some(s=>s.shareAmount!==20000))throw new Error('Equal shares mismatch');
  const afterExpense=await read(page,'/finance/statistics');
  if(afterExpense.recordedExpenses.gross-initialStats.recordedExpenses.gross!==40000)throw new Error('Gross recorded expense mismatch');
  fs.writeFileSync(path.join(output,'shared-expense-readback.json'),JSON.stringify({submitted,ledger,shares,initialStats,afterExpense},null,2));
  results.sharedEqualExpense=true;
  async function archive(expected){
   await click(page,'quan ly nhom');await click(page,'luu tru nhom');
   const pending=page.waitForResponse(r=>r.url().endsWith('/api/group-budgets/'+group.id)&&r.request().method()==='DELETE',{timeout:15000}).catch(error=>({waitError:error}));
   await click(page,'luu tru');const response=await pending;if(response.waitError)throw response.waitError;
   if(response.status()!==expected)throw new Error('Archive status '+response.status()+', expected '+expected);await delay(1000);
  }
  await archive(409);
  if(!(await read(page,'/group-budgets')).some(g=>g.id===group.id))throw new Error('Unsettled group disappeared');
  await snapshot(page,'archive-blocked');results.archiveBlockedWhileOwed=true;
  const debtor=await login('payable');const debtorPage=debtor.page;
  await route(debtorPage,'groups');await click(debtorPage,group.name,true);await click(debtorPage,'cong no cua toi trong nhom');await click(debtorPage,group.name,true);
  const input=(await debtorPage.$$('input'))[0];await input.click();await delay(250);await debtorPage.keyboard.down('Control');await debtorPage.keyboard.press('a');await debtorPage.keyboard.up('Control');await input.press('Backspace');await input.type('20000',{delay:60});
  await click(debtorPage,'vi nguon',true);await debtorPage.waitForSelector('[role=menuitem]');await click(debtorPage,'Everyday',true);await click(debtorPage,'xem lai thanh toan');
  const sent=debtorPage.waitForResponse(r=>/\/api\/debts\/\d+\/payments$/.test(r.url())&&r.request().method()==='POST',{timeout:15000}).catch(error=>({waitError:error}));
  await click(debtorPage,'xac nhan thanh toan');const paid=await sent;if(paid.waitError)throw paid.waitError;
  if(![200,201].includes(paid.status()))throw new Error('Settlement rejected '+paid.status());
  const receipt=await paid.json();await delay(1500);
  const debt=(await read(debtorPage,'/debts/mine')).find(d=>d.id===receipt.debtId);
  if(debt.remainingAmount!==0||receipt.amount!==20000||debt.groupBudgetId!==group.id)throw new Error('Settlement read-back mismatch');
  await snapshot(debtorPage,'shared-settlement-receipt');
  const beforeArchive=await read(page,'/finance/statistics');current=page;await archive(204);
  const afterArchive=await read(page,'/finance/statistics');
  if((await read(page,'/group-budgets')).some(g=>g.id===group.id)||beforeArchive.recordedExpenses.gross!==afterArchive.recordedExpenses.gross)throw new Error('Archive lost gross/history');
  const historicalDebt=(await read(debtorPage,'/debts/mine')).find(d=>d.id===debt.id);
  const key=JSON.parse(paid.request().postData()).idempotencyKey;
  const recovered=await read(debtorPage,'/wallet-transfers/by-request-key/'+key);
  if(!historicalDebt||historicalDebt.remainingAmount!==0||recovered.id!==receipt.id)throw new Error('Historical debt/receipt unavailable after archive');
  fs.writeFileSync(path.join(output,'settlement-archive-readback.json'),JSON.stringify({group,receipt,historicalDebt,beforeArchive,afterArchive},null,2));
  await snapshot(page,'archived-after-settlement');results.archiveAfterSettlement=true;results.archivePreservesGrossAndReceipt=true;
  await debtor.context.close();await owner.context.close();
 }
 results.status='PASS';console.log('PASS '+JSON.stringify(results));
}catch(error){results.status='FAIL';results.error=String(error);if(current&&!current.isClosed())await snapshot(current,'failure');throw error;}
finally{
 fs.writeFileSync(path.join(output,'result.json'),JSON.stringify(results,null,2));
 console.log('Evidence: '+output);await browser.close();await new Promise(r=>server.close(r));
}
