# Release verification evidence

The [release report](../../MVP_RELEASE_ENGINEERING_REPORT.md) is the result index. Raw logs, XML, screenshots, runtime records, patches and JSON manifests stay in this directory locally; the CI jobs upload their own outputs as artifacts. Raw output is ignored to prevent accidentally committing thousands of generated files. No failed run was removed.

Baseline checkpoint: `370c6f5c9d98684df69d18c26aed38c8e7fb0483`. Final source hashes: `release-source-manifest.json`; tracked delta: `release.patch`; preservation/worktree verification: `preservation-final.json`.

Verified baseline: 456 backend passes / 5 existing opt-in skips, 756 native frontend passes / 4 skips / 1 retained failure, 17 compiled-JavaScript numeric checks passed; full Chrome financial suite UNVERIFIED, 63 API journeys, owned cleanup and both Docker builds. Product Hardening was not imported; its final integrated acceptance remains pending.

Clean owner demo: `demo-release-20261202-03`; UI `http://127.0.0.1:5557`, API `http://127.0.0.1:62284/api`. Read-backs: `seed-demo-release-20261202-03-20261202T033620Z/`. Do not mutate it when running browser regression; assign a separate disposable runtime.

Follow-up: fictional-demo restore rehearsal passed for 16 financial/schema tables with unchanged source and owned destination cleanup. Backup helper checks passed 15 fake-Docker assertions. No successful baseline suite was rerun.

Additional baseline browser steps now pass: partial/full repayment, multi-source member import, equal shared expense and archive before/after settlement, with authoritative read-backs (`browser-finance-consolidated.json`). The separate browser-test runtime was removed; the owner demo is unchanged. Five new wrapper failure/cleanup tests pass offline (`browser-wrapper-offline-final.txt`).
