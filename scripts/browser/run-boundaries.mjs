import http from 'node:http';
import path from 'node:path';
import fs from 'node:fs';
import {spawn} from 'node:child_process';
const root=path.resolve(import.meta.dirname,'../..');
const mode=process.argv[2];if(!['exact','transfer'].includes(mode))throw new Error('Use exact or transfer');
const webRoot=path.join(root,'frontend/build/web-'+mode);
const server=http.createServer((req,res)=>{
 const target=path.resolve(webRoot,'.'+decodeURIComponent(req.url.split('?')[0]));
 if(target!==webRoot&&!target.startsWith(webRoot+path.sep)){res.writeHead(403);return res.end();}
 const file=fs.existsSync(target)&&fs.statSync(target).isFile()?target:path.join(webRoot,'index.html');
 res.setHeader('Content-Type',({'.html':'text/html','.js':'text/javascript','.json':'application/json','.wasm':'application/wasm'})[path.extname(file)]||'application/octet-stream');fs.createReadStream(file).pipe(res);
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
try{
 const child=spawn(process.execPath,[path.join(root,'frontend/test/web/run_exact_number_web.js'),'http://127.0.0.1:'+server.address().port,String(mode==='exact'?24:17),'120000'],{
  stdio:'inherit',env:{...process.env,NODE_PATH:path.join(root,'scripts/browser/node_modules')}
 });
 const exit=await new Promise(resolve=>child.on('exit',resolve));process.exitCode=exit??1;
}finally{await new Promise(resolve=>server.close(resolve));}
