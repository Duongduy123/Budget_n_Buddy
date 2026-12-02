#!/usr/bin/env python3
"""Read-only fictional demo dump; restore only into a new privately owned PostgreSQL.
Never accepts production IDs, caller-selected destination containers or credentials.
"""
import argparse
import datetime
import hashlib
import json
import pathlib
import re
import subprocess
import sys
import time
import uuid

ROOT = pathlib.Path(__file__).resolve().parents[2]
TABLES = (
    'users', 'categories', 'wallets', 'budgets', 'budget_category_limits',
    'group_budgets', 'trips', 'transactions', 'group_budget_members',
    'group_budget_category_limits', 'event_expense_splits', 'wallet_transfers',
    'member_payments', 'debt_offset_proposals', 'debt_offset_allocations',
    'flyway_schema_history',
)


def run(source_id):
    if not re.fullmatch(r'demo-[a-z0-9-]+', source_id):
        raise ValueError('Only assigned demo-* IDs are accepted')
    state = ROOT / 'backend/target/bbit-runs' / source_id / 'runtime.txt'
    record = dict(line.split('=', 1) for line in state.read_text().splitlines() if '=' in line)
    project = 'bbit-' + source_id
    if record.get('owner') != 'runtime.sh' or record.get('project') != project:
        raise ValueError('Source runtime ownership mismatch')

    def inspect(name):
        return json.loads(subprocess.check_output(['docker', 'inspect', name]))[0]

    backend = inspect(project + '-backend')
    source = inspect(project + '-postgres')
    for item, service in [(backend, 'backend'), (source, 'postgres')]:
        labels = item['Config']['Labels']
        if labels.get('com.docker.compose.project') != project or labels.get('com.docker.compose.service') != service or not item['State']['Running']:
            raise ValueError('Live source identity mismatch')
    if backend['Id'] != record['container_id']:
        raise ValueError('Backend was replaced since runtime assignment')
    source_container = source['Id']

    def sql(container, user, database, statement):
        return subprocess.check_output([
            'docker', 'exec', container, 'psql', '-X', '-U', user, '-d', database,
            '-v', 'ON_ERROR_STOP=1', '-Atc', statement,
        ])

    # Restrict this rehearsal to the known fictional eight-account fixture.
    fictional = sql(source_container, 'bbit', 'bbit',
        "SELECT count(*)=8 AND bool_and(email LIKE '%@demo.example.test') FROM users").strip()
    if fictional != b't':
        raise ValueError('Expected exactly eight fictional demo accounts')

    def snapshot(container, user, database):
        result = {}
        for table in TABLES:
            # Fixed internal table allowlist; stable JSON row ordering, same PG major.
            rows = sql(container, user, database,
                'COPY (SELECT to_jsonb(t)::text FROM public."' + table +
                '" t ORDER BY to_jsonb(t)::text) TO STDOUT')
            result[table] = {'rows': len(rows.splitlines()), 'sha256': hashlib.sha256(rows).hexdigest()}
        return result

    name = 'bbrel-restore-' + datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d%H%M%S') + '-' + uuid.uuid4().hex[:6]
    evidence = ROOT / 'docs/evidence/RELEASE-ENGINEERING' / name
    evidence.mkdir(parents=True)
    archive_dir = ROOT / 'backend/target/release-backups' / name
    archive_dir.mkdir(parents=True)
    archive = archive_dir / 'fictional-demo.dump'
    owned_id = None
    result = {'run': name, 'sourceRun': source_id, 'sourceContainer': source_container, 'status': 'FAIL'}
    try:
        before = snapshot(source_container, 'bbit', 'bbit')
        with archive.open('xb') as output, (evidence / 'dump.stderr').open('wb') as errors:
            subprocess.run(['docker', 'exec', source_container, 'pg_dump', '-U', 'bbit', '-d', 'bbit', '-Fc'], stdout=output, stderr=errors, check=True)
        if archive.stat().st_size == 0:
            raise RuntimeError('Empty archive')
        collision = subprocess.run(['docker', 'inspect', name], capture_output=True)
        if collision.returncode == 0:
            raise RuntimeError('Destination collision; nothing cleaned')
        owned_id = subprocess.check_output([
            'docker', 'run', '-d', '--name', name, '--label', 'budgetbuddy.release.restore=' + name,
            '--network', 'none', '--tmpfs', '/var/lib/postgresql/data',
            '-e', 'POSTGRES_USER=bb_restore', '-e', 'POSTGRES_DB=bb_restore',
            '-e', 'POSTGRES_PASSWORD=disposable_restore_only', '-e', 'TZ=UTC', 'postgres:16-alpine',
        ], text=True).strip()
        for _ in range(60):
            if subprocess.run(['docker', 'exec', owned_id, 'pg_isready', '-U', 'bb_restore', '-d', 'bb_restore'], capture_output=True).returncode == 0:
                break
            time.sleep(1)
        else:
            raise RuntimeError('Disposable destination not ready')
        with archive.open('rb') as data, (evidence / 'archive-list.txt').open('wb') as listing:
            subprocess.run(['docker', 'exec', '-i', owned_id, 'pg_restore', '--list'], stdin=data, stdout=listing, check=True)
        with archive.open('rb') as data, (evidence / 'restore.log').open('wb') as log:
            subprocess.run(['docker', 'exec', '-i', owned_id, 'pg_restore', '--exit-on-error', '--no-owner', '--no-acl', '-U', 'bb_restore', '-d', 'bb_restore'], stdin=data, stdout=log, stderr=subprocess.STDOUT, check=True)
        restored = snapshot(owned_id, 'bb_restore', 'bb_restore')
        after = snapshot(source_container, 'bbit', 'bbit')
        if before != after:
            raise RuntimeError('Demo financial data changed concurrently; do not claim a comparable snapshot')
        if restored != before:
            raise RuntimeError('Restored financial/schema data mismatch')
        if inspect(project + '-backend')['Id'] != backend['Id'] or inspect(project + '-postgres')['Id'] != source_container:
            raise RuntimeError('Source runtime identity changed')
        (evidence / 'verified-tables.json').write_text(json.dumps(before, indent=2))
        result.update(status='PASS', comparedTables=len(TABLES), archiveBytes=archive.stat().st_size,
            archiveSHA256=hashlib.sha256(archive.read_bytes()).hexdigest(), sourceFinancialDataUnchanged=True)
    except Exception as error:
        result['error'] = str(error)
    finally:
        result['cleanup'] = 'NOT NEEDED'
        if owned_id:
            try:
                destination = inspect(name)
                if destination['Id'] != owned_id or destination['Config']['Labels'].get('budgetbuddy.release.restore') != name:
                    result.update(status='FAIL', cleanup='REFUSED: identity mismatch')
                else:
                    cleanup = subprocess.run(['docker', 'rm', '-f', owned_id], capture_output=True)
                    result['cleanup'] = 'PASS' if cleanup.returncode == 0 else 'FAIL'
                    if cleanup.returncode != 0:
                        result['status'] = 'FAIL'
            except Exception as error:
                result.update(status='FAIL', cleanup='FAIL: ' + str(error))
        (evidence / 'result.json').write_text(json.dumps(result, indent=2) + '\n')
    print('Evidence: ' + str(evidence))
    print(json.dumps(result, indent=2))
    return 0 if result['status'] == 'PASS' else 1


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--demo-run-id', required=True)
    args = parser.parse_args()
    sys.exit(run(args.demo_run_id))
