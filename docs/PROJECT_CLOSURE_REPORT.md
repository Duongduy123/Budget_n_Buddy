# Final project closure

2026-12-02 (Asia/Saigon). The accepted integrated candidate is **4cc20c13496bbb01f5f48e5dd3e7bfd8303a6e9e**. This closure changes documentation and publication metadata only; it does not reopen implementation.

## Source and publication identity

Common MVP 370c6f5c9d98684df69d18c26aed38c8e7fb0483; Release 8c057c421ae7834b3e679a885e1c64fbc2be0161; Product edb8cbf1ec7bd89e76e79c7ac74fc8603b6d1cb1; integration 596a53b37d35239fab6c2064cca1c3d09566d097; accepted candidate 4cc20c13496bbb01f5f48e5dd3e7bfd8303a6e9e. The documentation checkpoint containing this report is identified exactly in the final owner handoff, avoiding a self-referential hash.

Verified intended repository: https://github.com/Duongduy123/Budget_n_Buddy; remote default branch main. Publication branch: feat/release-engineering. Intended annotated candidate tag: v1.0.0-rc.1 (never moved or overwritten). Official-branch integration depends on remote ancestry/protection checks; exact remote commit, PR and Actions results belong in the final handoff after publication. At report authoring, remote CI is NOT RUN for this documentation checkpoint; local equivalents are not remote success.

## Consolidation and retained validation

README now provides the official overview, architecture/stack, repository map, safe quick start, Docker/demo/test/API commands, CI/mobile status, security notes and deferred scope. Current context/status/index and agent guidance distinguish this authorized closure from historical restrictions. All 19 report-reference chapters remain available in their logical reading order, with V20 as current schema and older models explicitly historical. Canonical domain/API contracts are preserved, not duplicated.

The project scope includes personal/group/Event finance, membership, exact splits, debts/repayments/receipts, archive/history, persisted notifications, provider adapters, avatars and secure authentication storage. D1-A gross recorded expense accounting and D2-A deferral of Wallet Movement History remain unchanged. No production logic, migration, test or operational build input changes are intended.

Retained accepted evidence: backend 73 classes / 498 tests / 493 passed / five opt-in skips; Flutter clean analysis and 786 passed / four skips; live API/security/simulated notifications 63/53/61 all pass. Avatar/provider-double, V19-to-V20 preservation, focused browser and local verified-TLS checks pass. See [candidate report](RELEASE_CANDIDATE_REPORT.md), [case catalog](testing/TEST_CASE_CATALOG.md) and [execution guide](testing/TEST_EXECUTION_GUIDE.md). No consolidated regression is repeated for this documentation-only closure.

## Publication review

A bounded review covers intended files, reachable local history after remote fetch, credential patterns, large blobs, workflows and local runtime isolation. It is not proof of complete secret absence. The scan inspected 2,518 reachable blobs: private-key markers were generated RSA test fixtures, and the historical compiled-Web Google API-key match was Firebase public client configuration, not a server/provider secret. It is absent from current tracked files. Five historical build blobs exceed 50 MiB but remain below GitHub's 100 MiB individual-file limit; no builds are currently tracked. Historical build bloat is retained rather than rewritten. Remote main is not an ancestor of this candidate, so official integration will use a pull request instead of overwriting independent remote work. Actual sensitive historical blobs block publication and require explicit remediation, without printing secrets or rewriting history broadly. Generated Windows files, local settings, runtime records, caches/builds and signing/provider material remain excluded. Fictional demo credentials are intentionally limited to disposable demo/test use.

## Demo, documentation and limitations

Final local integrated demo: http://127.0.0.1:5558; demo-rc-20261202-01, eight-account dataset. [Accounts and walkthroughs](demo/DEMO_ACCOUNTS.md). It is a local runtime, not a permanent hosted endpoint. No mutation tests target it. The baseline demo remains preserved in its pre-existing stopped state; original/Product worktrees, protected containers/volumes and backups remain untouched.

Report writing starts at [report-reference index](report-reference/README.md); current context is [PROJECT_CONTEXT](PROJECT_CONTEXT.md) and [CONTEXT_INDEX](CONTEXT_INDEX.md). Raw historical results keep their source identities.

Full Chrome financial-suite execution remains unverified after its bounded harness timeout. The 17 JavaScript numeric checks and separate 24/17 compiled-Web subsets are distinct evidence. Android SDK/device, real platform secure storage, real Cloudinary/FCM/AI and public deployment are not verified. Raw YAML key order varies, while structural/canonical OpenAPI exports are stable. UI latency/frame/startup claims remain unverified.

Future Development remains [the approved deferred scope](report-reference/19-future-development.md): Wallet Movement History/cash flow, shared funds/group wallets/contributions, cross-Event fund allocation/transfers, advanced forecasting and allocated-share Personal Budget accounting. No new designs are added.

Deployment prerequisites remain an accepted source/image identity, selected server/domain and public TLS, private PostgreSQL, explicit origins/provider modes, restricted secrets and release signing, representative populated-data migration/backup/restore rehearsal, monitoring and rollback. [Deployment](deployment/DEPLOYMENT_GUIDE.md) and [CI/CD](deployment/CI_CD_GUIDE.md) contain procedures. Source publication does not authorize public application deployment, paid provisioning, image publication or provider activation.
