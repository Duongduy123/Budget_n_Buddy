#!/usr/bin/env python3
"""Fresh owned baseline browser acceptance; never uses the owner-inspection demo."""
import datetime
import json
import os
import pathlib
import shutil
import socket
import subprocess
import sys
import uuid

ROOT = pathlib.Path(__file__).resolve().parents[2]
mode = os.environ.get('BB_BROWSER_CASES', 'finance')
if mode not in ['finance', 'product']:
    sys.exit('BB_BROWSER_CASES must be finance or product')
flutter = os.environ.get('FLUTTER_CMD') or shutil.which('flutter')
if not flutter:
    sys.exit('Set FLUTTER_CMD or put the pinned Flutter SDK on PATH; no runtime started')
bash = str(pathlib.Path(os.environ['ProgramFiles']) / 'Git/bin/bash.exe') if os.name == 'nt' else shutil.which('bash')
if not bash or not shutil.which('node'):
    sys.exit('Bash and Node are required; no runtime started')
run = 'demo-browser-' + datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d%H%M%S') + '-' + uuid.uuid4().hex[:6]
out = ROOT / 'docs/evidence/RELEASE-ENGINEERING' / run
out.mkdir(parents=True)
with socket.socket() as probe:
    probe.bind(('127.0.0.1', 0))
    browser_port = probe.getsockname()[1]
env = os.environ.copy()
env.pop('BB_RC_BROWSER_FROM', None)
env.update(BBIT_STANDALONE_FINANCE='true', BBIT_ALLOWED_ORIGINS='http://127.0.0.1:' + str(browser_port),
    BB_BROWSER_RUN_ID=run, BB_BROWSER_PORT=str(browser_port), PYTHONIOENCODING='utf-8')
result = {'run': run, 'status': 'FAIL', 'cleanupExit': None}
started = False


def command(args, log, cwd=ROOT, timeout=1200):
    with (out / log).open('wb') as output:
        code = subprocess.run(args, cwd=cwd, env=env, stdout=output, stderr=subprocess.STDOUT, timeout=timeout).returncode
    if code:
        raise RuntimeError(log + ' exit ' + str(code))


try:
    command([bash, 'scripts/compose-smoke/runtime.sh', 'up', run], 'startup.log')
    started = True
    record = ROOT / 'backend/target/bbit-runs' / run / 'runtime.txt'
    (out / 'runtime.txt').write_bytes(record.read_bytes())
    values = dict(line.split('=', 1) for line in record.read_text().splitlines() if '=' in line)
    command([sys.executable, 'scripts/demo/seed_demo.py', '--environment', 'demo', '--run-id', run], 'fixture.log')
    command([flutter, 'pub', 'get', '--enforce-lockfile'], 'flutter-pub.log', ROOT / 'frontend')
    command([flutter, 'build', 'web', '--release', '--no-pub', '--no-web-resources-cdn',
        '--dart-define=API_BASE_URL=http://127.0.0.1:' + values['port'] + '/api',
        '--output', 'build/web-rc-browser' if mode == 'product' else 'build/web-browser-finance'], 'web-build.log', ROOT / 'frontend')
    command(['node', 'scripts/browser/product-smoke.mjs'] if mode == 'product' else ['node', 'scripts/browser/financial-journeys.mjs', 'both'], 'browser.log', timeout=600)
    result['status'] = 'PASS'
except Exception as error:
    result['error'] = str(error)
finally:
    if started:
        try:
            with (out / 'teardown.log').open('wb') as output:
                cleanup = subprocess.run([bash, 'scripts/compose-smoke/runtime.sh', 'down', run], cwd=ROOT,
                    env=env, stdout=output, stderr=subprocess.STDOUT, timeout=180).returncode
            result['cleanupExit'] = cleanup
            if cleanup:
                result['status'] = 'FAIL'
        except Exception as error:
            result.update(status='FAIL', cleanupError=str(error))
    (out / 'result.json').write_text(json.dumps(result, indent=2) + '\n')
print('Evidence: ' + str(out))
sys.exit(0 if result['status'] == 'PASS' else 1)
