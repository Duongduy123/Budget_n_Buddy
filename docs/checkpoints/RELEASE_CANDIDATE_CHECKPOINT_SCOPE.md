# Release candidate checkpoint scope

Status: **Reviewed; local checkpoint explicitly authorized by FINAL-INTEGRATION-RELEASE-CANDIDATE. No further approval round.**

Parent integration: `596a53b37d35239fab6c2064cca1c3d09566d097`, which preserves Release `8c057c421ae7834b3e679a885e1c64fbc2be0161` and Product `edb8cbf1ec7bd89e76e79c7ac74fc8603b6d1cb1`. Message: `chore: prepare BudgetBuddy release candidate`.

## Review boundary

Application source/native configuration/dependencies exactly equal Product. Historical V1-V19 migrations and original financial/header assertions are preserved. Included: permanent Product tests and adapted secure-store fixtures; migration/OpenAPI checks; owned browser/HTTPS tooling; non-sensitive deterministic image/numeric fixtures; fail-closed mobile build guard; CI synchronization; current source/status/demo/deployment/reference documentation and six sanitized evidence summaries. The missing JSON API artifact was derived from Product committed YAML and structurally matched to the real runtime.

Excluded: three Flutter Windows generated files; actual environment/credential/provider files; TLS private material, keystores, tokens/cookies; runtime ownership records; screenshots/HTTP logs/XML/dumps; caches/builds; original/Product worktree WIP. Raw evidence is retained locally without staging. Only fictional demo credentials are documented. Secret-pattern review of intended files found no captured credentials.

## Validation and readiness

Fresh integrated backend: 73 classes / 498 tests / 493 passed / five existing opt-in skips. Flutter: clean analysis, 786 passed / four skips / zero failures; original header assertion passes. API/security/notification: 63/53/61 all pass. Product avatar/migration/provider-double tests, focused browser and verified local HTTPS pass. Seventeen numeric diagnostic checks and separate 24/17 compiled-Web subsets pass; full Chrome remains blocked after a bounded DDC-loading attempt. Android/device/provider/public-deployment checks remain unverified; raw YAML key ordering varies without structural drift. Final clean demo is separate on 5558 and left running. Baseline/protected containers were already stopped before this assignment; their stopped state and original resources are preserved. No push, registry publication or public deployment.

## Included files (50 plus this manifest)

| Path | Raw SHA-256 |
|---|---|
| `.github/workflows/ci.yml` | `d71b5be464e9f9363a4fddaf85b189b983fb292552bb9f5190b43211cf963025` |
| `.github/workflows/delivery.yml` | `2300227d726fcc9a2ba0449bb5f918ba3dd936ee870504bb68c0ebe6a1a32d5b` |
| `.gitignore` | `caf7ee86e52976dc067a1b0185b3fdfbf7ebc24009e84b17b69566d5dc157a82` |
| `AGENTS.md` | `90cc584a0c49ccd3976326b29b5f01061109ee4a5436e3dd26e1448626149bc0` |
| `backend/AGENTS.md` | `9a17d27d503ef7e29219b5b17cbb65e64f381bf8aa7e29924afd23daa7bf5c9b` |
| `backend/src/test/java/com/budgetbuddy/FcmPushSenderTest.java` | `0e829094d7800bf24d03652b03d33caa9c1c0406b537bd5142e7cfcfe30144a8` |
| `backend/src/test/java/com/budgetbuddy/FlywayMigrationIntegrationTest.java` | `ed5f18cd6e2f296e64fba55c02e1ac92492fcb6fb6937267b9dad4610151b8ec` |
| `backend/src/test/java/com/budgetbuddy/auth/avatar/AvatarImageValidatorTest.java` | `b0036f80d834adde45a7f5be5d6a8b3de0db8aef4bc61911beca714a5e8004ed` |
| `backend/src/test/java/com/budgetbuddy/auth/avatar/AvatarMigrationPostgresTest.java` | `fcf0122fd801bf82c9a0922947f5967fda96ecba442cacef848d7950071b6b6a` |
| `backend/src/test/java/com/budgetbuddy/auth/avatar/AvatarPostgresTest.java` | `23540781b9063c582652e449b34b4a65bfe3007f5dc91cb1d55d61c7f788708b` |
| `backend/src/test/java/com/budgetbuddy/auth/avatar/TestImages.java` | `cbeb29b5c236b025903a5a1346bc6a2821c35696c598af3864a155c3cf5e485e` |
| `docs/CONTEXT_INDEX.md` | `d39f718494bc2712678163254910608942fa7f29fb39389072d90f3b959e304a` |
| `docs/MVP_RELEASE_ENGINEERING_REPORT.md` | `6f8036bda8d466c8d97f9a9705226711e89d1357ec81e0df5a8a05d178da0d9d` |
| `docs/PROJECT_CONTEXT.md` | `badca43954d7da60ad522c34b13b0d957ab5b1eb0f07456729d7d3ea02e358bf` |
| `docs/PROJECT_STATUS.md` | `5fb0bb2292f7a14218f7f82a17f73110f8933056d9ed2e1b12dd5a8b95e29719` |
| `docs/RELEASE_CANDIDATE_REPORT.md` | `f5133f006691d099791f7f64051319cec58157ccd93f419c9fa10857083d8710` |
| `docs/api/openapi.json` | `fdfc07264f270748c146b8213f21042f43690c3d78e94453c73440de39c536fe` |
| `docs/demo/DEMO_ACCOUNTS.md` | `93fefbf6691e2cbda60d370fd29e4804b1ce72345f8648b53d79a48369263c8e` |
| `docs/deployment/CI_CD_GUIDE.md` | `2712874454fd58264b8ca0ab0a3ce08920c3d25aa2725374accb2cd73adedd12` |
| `docs/deployment/DEPLOYMENT_GUIDE.md` | `9d16a0b57736a6b3d2c21bc67e7e4ed8265bfa9d40518dc3668a61a605adf290` |
| `docs/evidence/RELEASE-ENGINEERING/RC_HTTPS_SUMMARY.json` | `dc75b339ea98fd380c983274819df3d21a6f789624b3bf786291f3596da92ab6` |
| `docs/evidence/RELEASE-ENGINEERING/RC_OPENAPI_SUMMARY.json` | `7a949fed68b536ab6816ecee06299fa3029f4d75c0a8b5cb3ae1482f4d97e388` |
| `docs/evidence/RELEASE-ENGINEERING/RC_VALIDATION_INPUTS.json` | `d61edb885e4d312c6de8c0010d6474318cb439fbcd366a1eda7433e74d463303` |
| `docs/evidence/RELEASE-ENGINEERING/RC_VALIDATION_SUMMARY.json` | `9209c124b4a2cbaf35ca420cfc5e42789a944d2d6cf71c780f9c5dd0086dcddf` |
| `docs/evidence/RELEASE-ENGINEERING/rc-backend-results.json` | `306280d1f859c6c973be35ec019745c44e8c1c634ae106adc813af1874bcad5c` |
| `docs/evidence/RELEASE-ENGINEERING/rc-browser-results.json` | `20691ca3a2272aa762370ca4ac4015561419269fb663693ea7defca56d451967` |
| `docs/report-reference/README.md` | `4a32c7bb225924085b62539be36daf9cf3ae1f0e448e59e6fc5d5bb1a754183c` |
| `docs/testing/PRODUCTION_DEFECTS.md` | `02eb083dd8785be8206267f0e4bf8259391cf430f06d1c5540fa6dfbe1c188e9` |
| `docs/testing/TEST_CASE_CATALOG.md` | `17f575464e0a5aaab04b898583f1cbcca3510f00d320fe69c327021f410a6987` |
| `docs/testing/TEST_EXECUTION_GUIDE.md` | `984d0e127c846425ee826262a7061d30617997bac6f58d491b98bd09e884f2b5` |
| `frontend/AGENTS.md` | `c4694b92eef7e71ddddf22a3314d3335f10e8bc2ac457f9b697e65fa3d08c600` |
| `frontend/test/account_logout_test.dart` | `769e47694cc9155bd9687748031099f799e571bf8e2505899b1ad0ce4f62df84` |
| `frontend/test/auth_persistence_test.dart` | `f1f974d257c7ba5a69178ba336fe8644beb131190f1ce36a359208371c4f5436` |
| `frontend/test/product_loading_test.dart` | `21470b5da6b9ad5098e11b91c56542dee05f6c0e8e2b2fdd683e7bc5ec176b21` |
| `frontend/test/product_transport_test.dart` | `e692034416a6c3b393d0e6a11ce02c53bd23121c3b6dcd50f10184d02fe8efa1` |
| `frontend/test/secure_token_store_test.dart` | `af641b7c2e2869e5cc2559d6de57dede75ee11f4937cf691783ddf419b2e407e` |
| `frontend/test/support/controlled_auth_token_store.dart` | `6a3dcc0a47406685b80592df52d5b1acd6d03fa93cc690fa06a38c182d854b9b` |
| `scripts/browser/product-smoke.mjs` | `06b01ec36b8d9fa7790f2e627f07d090519795b39b537f9a498cd0311071a99b` |
| `scripts/compose-smoke/smoke.py` | `2645d472bc7920a992bb86984459ca6b18b650578f2d3f94562ce9cd91667634` |
| `scripts/demo/frontend_runtime.py` | `912334d7f4550201d69dbb15c68a38d090a9a4f193a0b6b3e2a97e277e634b54` |
| `scripts/release/android_release.py` | `bfd966be38e49b2997e7f1a42d7658c149e157c9505b282ac517b4c907a03e30` |
| `scripts/release/check_openapi_runtime.py` | `ae795a0e0fcf0176565678c07bd907001d81ca444aca5fc639c18163dba88ed5` |
| `scripts/release/chrome_boundaries.py` | `4c3baefd18ceae3e04b36aa45767292fc0a2ebeb96338964efe58d6331ff7644` |
| `scripts/release/export_openapi.py` | `73eca66867632489e3d257d15735a6cce026c8c52d8e3c9a3c3956b88cb83f2e` |
| `scripts/release/fixtures/avatar.png` | `bf9e78fe54a2975f24d9bf5989073cc6eeccde0128233dac0f15da80c30c49fb` |
| `scripts/release/fixtures/numeric_probe.dart` | `486fb43700617ab406b60d83c678e5efae1c3518945640ccd1df8f1af12fbb31` |
| `scripts/release/https_probe.py` | `e522a866886c54fa0b50f40424220af8e5e0cd3f08d9c09a568a7e7da26205e2` |
| `scripts/release/product_live_checks.py` | `0347781bf934457ad828defdec54d494d9fe11819db2de0551cd96859811c0b3` |
| `scripts/release/run_browser_smoke.py` | `7db78f94dac0a3e4fc89ee9b1232b58d0b42d22c8ae3994108a0ccf71665b5e3` |
| `scripts/release/testing/test_android_release.py` | `98ac2c68843a0f92a75031dc8902970ecd4443c7870bd4866d886ff1fcffbbdd` |
