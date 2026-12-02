#!/usr/bin/env python3
"""Offline orchestration failures; every external process is replaced, never Docker."""
import contextlib
import io
import json
import os
import pathlib
import runpy
import subprocess
import types
import unittest
from unittest.mock import patch

ROOT = pathlib.Path(__file__).resolve().parents[3]
SCRIPT = ROOT / 'scripts/release/run_browser_smoke.py'


class BrowserWrapperFailureTest(unittest.TestCase):
    def exercise(self, failure):
        calls = []
        assigned = []

        def fake_process(args, **kwargs):
            calls.append(args)
            if len(args) > 2 and args[1] == 'scripts/compose-smoke/runtime.sh':
                action, run = args[2:4]
                if action == 'up':
                    assigned.append(run)
                    if failure == 'startup':
                        return types.SimpleNamespace(returncode=7)
                    state = ROOT / 'backend/target/bbit-runs' / run
                    state.mkdir(parents=True)
                    (state / 'runtime.txt').write_text('owner=offline-test-only\nport=58001\n')
                elif action == 'down' and failure == 'cleanup-timeout':
                    raise subprocess.TimeoutExpired(args, 1)
                elif action == 'down' and failure == 'cleanup':
                    return types.SimpleNamespace(returncode=9)
            if args[0] == 'fake-flutter' and 'web' in args and failure == 'build-timeout':
                raise subprocess.TimeoutExpired(args, 1)
            if args[0] == 'node' and failure == 'browser':
                return types.SimpleNamespace(returncode=23)
            return types.SimpleNamespace(returncode=0)

        with patch.dict(os.environ, {'FLUTTER_CMD': 'fake-flutter'}), patch('shutil.which', return_value='fake-bin'), patch('subprocess.run', side_effect=fake_process), contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit) as stopped:
                runpy.run_path(str(SCRIPT), run_name='__main__')
        self.assertEqual(stopped.exception.code, 1)
        result = json.loads((ROOT / 'docs/evidence/RELEASE-ENGINEERING' / assigned[0] / 'result.json').read_text())
        self.assertEqual(result['status'], 'FAIL')
        cleanups = [a for a in calls if 'down' in a]
        self.assertEqual(len(cleanups), 0 if failure == 'startup' else 1)
        if failure != 'startup':
            self.assertEqual(cleanups[0][-1], assigned[0])
        self.assertEqual(result['cleanupExit'], None if failure in ['startup','cleanup-timeout'] else 9 if failure == 'cleanup' else 0)

    def test_failed_startup_does_not_claim_cleanup(self):
        self.exercise('startup')

    def test_browser_failure_cleans_its_assigned_runtime(self):
        self.exercise('browser')

    def test_build_timeout_cleans_its_assigned_runtime(self):
        self.exercise('build-timeout')

    def test_cleanup_timeout_still_writes_failure_evidence(self):
        self.exercise('cleanup-timeout')

    def test_cleanup_failure_cannot_report_success(self):
        self.exercise('cleanup')


if __name__ == '__main__':
    unittest.main()
