#!/usr/bin/env python3
"""Disposable local HTTPS/proxy/release-policy check; never targets a deployment."""
import argparse,datetime,http.client,json,os,pathlib,re,shutil,socket,ssl,subprocess,time,uuid
ROOT=pathlib.Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--backend-image',required=True);p.add_argument('--frontend-image',required=True);a=p.parse_args()
name='bbrel-https-'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d%H%M%S')+'-'+uuid.uuid4().hex[:6]
state=ROOT/'backend/target'/name;state.mkdir();out=ROOT/'docs/evidence/RELEASE-ENGINEERING'/name;out.mkdir()
with socket.socket() as probe:probe.bind(('127.0.0.1',0));port=probe.getsockname()[1]
host='rc.budgetbuddy.example';openssl=shutil.which('openssl') or ('C:/Program Files/Git/usr/bin/openssl.exe' if os.name=='nt' else None)
if not openssl:raise RuntimeError('Existing OpenSSL tooling is required')
with (out/'certificate-generation.log').open('wb') as log:subprocess.run([openssl,'req','-x509','-newkey','rsa:2048','-nodes','-days','1','-keyout',str(state/'key.pem'),'-out',str(state/'cert.pem'),'-subj','/CN='+host,'-addext','subjectAltName=DNS:'+host+',IP:127.0.0.1'],stdout=log,stderr=subprocess.STDOUT,check=True)
(state/'empty-fcm.json').write_text('')
(state/'nginx.conf').write_text('events {}\nhttp { server { listen 443 ssl; ssl_certificate /tls/cert.pem; ssl_certificate_key /tls/key.pem; client_max_body_size 6m; location / { proxy_pass http://frontend:80; proxy_set_header Host $http_host; proxy_set_header X-Forwarded-Host $http_host; proxy_set_header X-Forwarded-Proto https; proxy_set_header X-Forwarded-Port '+str(port)+'; } } }\n')
overlay='services:\n'
for service in ['postgres','backend','frontend','edge']:
 overlay+='  '+service+':\n    labels:\n      budgetbuddy.release.https: '+name+'\n'
 if service=='edge':
  overlay+='    image: nginx:1.28-alpine\n    entrypoint: ["nginx"]\n    command: ["-g", "daemon off;"]\n    ports: !override ["127.0.0.1:'+str(port)+':443"]\n    volumes: !override\n      - "'+(state/'nginx.conf').as_posix()+':/etc/nginx/nginx.conf:ro"\n      - "'+state.as_posix()+':/tls:ro"\n'
(state/'overlay.yml').write_text(overlay)
env=os.environ.copy();env.update(PUBLIC_HOST=host+':'+str(port),POSTGRES_USER='bb_https',POSTGRES_PASSWORD='disposable_https_only',BACKEND_IMAGE=a.backend_image,FRONTEND_IMAGE=a.frontend_image,BUDGETBUDDY_AI_MODE='simulated',BUDGETBUDDY_PUSH_TRANSPORT_MODE='simulated',FCM_CREDENTIALS_FILE=(state/'empty-fcm.json').as_posix(),CLOUDINARY_CLOUD_NAME='',CLOUDINARY_API_KEY='',CLOUDINARY_API_SECRET='',BUDGETBUDDY_AI_GEMINI_API_KEY='')
compose=['docker','compose','-f','docker-compose.production.yml','-f',str(state/'overlay.yml'),'-p',name]
def call(args,**kw):return subprocess.run(args,cwd=ROOT,env=env,**kw)
assert not subprocess.check_output(['docker','ps','-aq','--filter','label=com.docker.compose.project='+name]).strip(),'Collision; nothing started'
config=json.loads(subprocess.check_output(compose+['config','--format','json'],cwd=ROOT,env=env))
assert not config['services']['backend'].get('ports') and not config['services']['postgres'].get('ports')
assert config['services']['backend']['environment']['SPRING_PROFILES_ACTIVE']=='postgres,release'
assert all(v['host_ip']=='127.0.0.1' for v in config['services']['edge']['ports'])
context=ssl.create_default_context(cafile=str(state/'cert.pem'))
class LocalHttps(http.client.HTTPSConnection):
 def connect(self):self.sock=context.wrap_socket(socket.create_connection(('127.0.0.1',port),timeout=10),server_hostname=self.host)
def request(method,path,body=None,headers=None):
 connection=LocalHttps(host,port,context=context);connection.request(method,path,body=body,headers=headers or {});response=connection.getresponse();data=response.read();code=response.status;response_headers=response.getheaders();connection.close();return code,data,response_headers
result={'run':name,'status':'FAIL','tlsCertificateValidation':'ENABLED; temporary local certificate trusted explicitly','publicDeployment':False};attempted=False
try:
 attempted=True
 with (out/'startup.log').open('wb') as log:call(compose+['up','-d'],stdout=log,stderr=subprocess.STDOUT,check=True)
 for _ in range(90):
  try:
   if request('GET','/api/health')[0]==200:break
  except Exception:pass
  time.sleep(1)
 else:raise RuntimeError('Local HTTPS release stack did not become healthy')
 assert request('GET','/')[0]==200 and request('GET','/groups/123')[0]==200
 code,data,headers=request('GET','/api/auth/csrf');assert code==200
 cookies=[v for k,v in headers if k.lower()=='set-cookie' and v.startswith('SESSION=')];assert cookies
 cookie=cookies[-1];lower=cookie.lower();assert 'secure' in lower and 'httponly' in lower and 'samesite=lax' in lower
 token=json.loads(data)['token'];cookie=cookie.split(';',1)[0]
 headers={'Content-Type':'application/json','Cookie':cookie,'Origin':'https://'+host+':'+str(port)}
 body=json.dumps({'name':'TLS test','email':uuid.uuid4().hex+'@https.example.test','password':'TestOnly!2026'})
 assert request('POST','/api/auth/register',body,headers)[0]==403
 headers['X-XSRF-TOKEN']=token;code,data,response_headers=request('POST','/api/auth/register',body,headers);assert code==200
 session=next(v.split(';',1)[0] for k,v in response_headers if k.lower()=='set-cookie' and v.startswith('SESSION='));headers['Cookie']=session
 assert request('GET','/api/auth/me',headers={'Cookie':session})[0]==200
 without={'Cookie':session,'Content-Type':'application/json'};assert request('PUT','/api/auth/me',json.dumps({'name':'TLS test'}),without)[0]==403
 assert request('PUT','/api/auth/me',json.dumps({'name':'TLS updated'}),headers)[0]==200
 boundary='rc-local-'+uuid.uuid4().hex;png=(ROOT/'scripts/release/fixtures/avatar.png').read_bytes()
 upload=('--'+boundary+'\r\nContent-Disposition: form-data; name="file"; filename="avatar.png"\r\nContent-Type: image/png\r\n\r\n').encode()+png+('\r\n--'+boundary+'--\r\n').encode()
 headers['Content-Type']='multipart/form-data; boundary='+boundary
 assert request('POST','/api/auth/me/avatar',upload,headers)[0]==503
 # Exactly 5 MiB plus multipart overhead must reach the backend; one byte more is 413.
 head,tail=upload.split(png,1)
 assert request('POST','/api/auth/me/avatar',head+png+bytes(5*1024*1024-len(png))+tail,headers)[0]==503
 assert request('POST','/api/auth/me/avatar',head+png+bytes(5*1024*1024-len(png)+1)+tail,headers)[0]==413
 backend=subprocess.check_output(compose+['ps','-q','backend'],cwd=ROOT,env=env,text=True).strip()
 docs=subprocess.run(['docker','exec',backend,'wget','-S','-O-','http://127.0.0.1:8081/v3/api-docs'],capture_output=True)
 assert docs.returncode!=0 and b'401' in docs.stderr
 result.update(status='PASS',sameOriginRouting=True,healthAndDeepRoute=True,secureHttpOnlySameSiteCookie=True,cookieCsrfRejectionAndSuccess=True,multipartProxyToUnconfigured503=True,fiveMiBWithMultipartOverheadAccepted=True,oversizeMultipartRejected413=True,releaseDocsDenied=True,backendAndDatabasePrivate=True)
except Exception as error:result['error']=str(error)
finally:
 if attempted:
  ids=subprocess.check_output(['docker','ps','-aq','--filter','label=com.docker.compose.project='+name],text=True).split()
  owned=all(json.loads(subprocess.check_output(['docker','inspect',cid]))[0]['Config']['Labels'].get('budgetbuddy.release.https')==name for cid in ids)
  if not owned:result.update(status='FAIL',cleanup='REFUSED: ownership mismatch')
  else:
   with (out/'cleanup.log').open('wb') as log:cleanup=call(compose+['down','-v'],stdout=log,stderr=subprocess.STDOUT).returncode
   result['cleanup']='PASS' if cleanup==0 else 'FAIL'
   if cleanup:result['status']='FAIL'
 (out/'result.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2));print('Evidence: '+str(out));raise SystemExit(0 if result['status']=='PASS' else 1)
