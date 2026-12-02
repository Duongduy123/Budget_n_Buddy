# Release Engineering checkpoint scope

Status: **Reviewed; authorized by the Human Owner for one local Release checkpoint in FINAL-INTEGRATION-RELEASE-CANDIDATE. No further approval round is required.**

Base: `370c6f5c9d98684df69d18c26aed38c8e7fb0483`; branch `feat/release-engineering`. Commit message: `chore: complete BudgetBuddy release engineering`.

## Included scope

Accepted baseline work: maintained backend/frontend fixture corrections; Maven wrapper; disposable PostgreSQL runner; browser and API automation; fictional eight-account demo; Docker/Compose; backup/restore; CI/CD and deployment guides; Release report; two reviewed result summaries. Raw files are hash-pinned below; Git normalizes line endings when staging. This manifest is included without a self-hash.

## Exclusions and evidence review

- All three modified Flutter Windows generated files, left byte-for-byte in the working tree.
- Local credentials, session/Bearer tokens, real provider configuration, `.env` files, machine settings, dependency caches, builds and runtime ownership records.
- Raw HTTP logs, screenshots, database dumps and complete run folders remain ignored local evidence; they are not committed.
- The selected JSON summaries contain counts, assertion outcomes and relative evidence paths only; no captured authentication material or ownership records.
- Fictional demo passwords are limited to demo seeding/documentation and cannot authorize production access.
- No Product source or original-checkout WIP is included. Protected runtimes and the clean owner demo are unchanged.

## Evidence boundary

Backend: 70 classes / 461 tests / 456 passed / five existing opt-in skips. Frontend: 756 passed / four skipped / one baseline header failure. Numeric diagnostic: 17 compiled-JavaScript checks passed; full Chrome financial suite UNVERIFIED. Android blocked by missing SDK. Avatar/final Product acceptance pending integration. These are accepted baseline results, not fresh integrated results.

## Included paths (76 plus this manifest)

| Path | Raw SHA-256 |
|---|---|
| `.github/workflows/ci.yml` | `a79661bfab78a0cb24eeaf2713c563969d869726aa40917bf08f712550be3538` |
| `.github/workflows/delivery.yml` | `4f2cb0ba6dd8950cc2ebe12b4186a1484d17279e8fecb7eeb005bf151a5e6be1` |
| `.gitignore` | `332f5e733f811cb54c831858192130ea00dc026969ab4aa47f4fe0adcca498a5` |
| `backend/.dockerignore` | `bf07203ab3f22f470f2b72d2b77e300460c6e0239d9e2aeaf8d23e5afcc9dcda` |
| `backend/.mvn/wrapper/maven-wrapper.properties` | `27680bba1b7cb13995c30ccbf6f3ac15b218cb6c11aebda19e52e3fd6e65d15e` |
| `backend/Dockerfile` | `8ffe409a2878f7ef798f0e5ee4fe538fbc9b0678b36e946d43c8f7798a8e15b5` |
| `backend/mvnw` | `cae96cef89ebea3531221f4ae17c23cf8edf67d00eae8306d4186ae1bbed4d02` |
| `backend/mvnw.cmd` | `46eedb8419bd14fe70d5bb2916d7b6f51806e51b39d5b76a42610384ca929c1c` |
| `backend/src/test/java/com/budgetbuddy/AlertAndNotificationPersistenceIntegrationTest.java` | `5a9401cb4f7b24db1fb59a766c930860e610333f793f4b42fa7b13b7877b7307` |
| `backend/src/test/java/com/budgetbuddy/AlertEvaluationEngineIntegrationTest.java` | `602139cc9ed9d50df69258c91049c03b970bfc804eb69621e350733db53dd3a3` |
| `backend/src/test/java/com/budgetbuddy/AlertEvaluationJobEnqueueIntegrationTest.java` | `f2234da5fae894af7985f6d6551871681409e67fafb12de6feb9e895c803d2bb` |
| `backend/src/test/java/com/budgetbuddy/AlertEvaluationWorkerIntegrationTest.java` | `8c99c7d7a43e7365592806bc03ae56b967fa2aaaffbd9cbc710aaac03a612f41` |
| `backend/src/test/java/com/budgetbuddy/BudgetAndTransactionPersistenceIntegrationTest.java` | `d4917cbe2297a7dce455489d08f829d2c8de080b1072f80209dff9b325e599bb` |
| `backend/src/test/java/com/budgetbuddy/BudgetControllerHttpIntegrationTest.java` | `c06295ab57bcf2eefc18f97b56a83756e8cb8114ff0c3b48ccb8488d1f0b208f` |
| `backend/src/test/java/com/budgetbuddy/CategoryControllerTest.java` | `5be3e6fb123ff409670ba7783805f5611723b570fa7da7b1848889d73035e3d0` |
| `backend/src/test/java/com/budgetbuddy/FinancialConsistencyPostgresTest.java` | `32cea0d79e0af8d20eefa5d758bfea1d088aa333c8315442c139d5de4ea96e61` |
| `backend/src/test/java/com/budgetbuddy/FlywayMigrationIntegrationTest.java` | `d1addf10627ac16abde819e2dfd0f597b663d44302da478a531f873b1694d7f5` |
| `backend/src/test/java/com/budgetbuddy/ForecastAlertIntegrationTest.java` | `7d4f4a8690ebf9247e2fca847ce07a533f04f97ed2856dcd34a1a7f15fddea04` |
| `backend/src/test/java/com/budgetbuddy/GroupBudgetAlertIntegrationTest.java` | `3833a0e5323cf50aafc40b12849aa5cf58da8b5d601cf0d4af47702e17bb23f0` |
| `backend/src/test/java/com/budgetbuddy/M1AuthenticationAcceptanceTest.java` | `82155d90c3e767942d55139b8905de3e43fa80bba576043dfd9e55b9bbf9bc0e` |
| `backend/src/test/java/com/budgetbuddy/MilestoneHttpAcceptanceTest.java` | `cb96eb0cbfabe83770030801db069f07882285fc904cfeee62c71e4d3468cfaf` |
| `backend/src/test/java/com/budgetbuddy/NotificationControllerHttpIntegrationTest.java` | `6436cdd2a768ae92ff4c3edab475013538fd2760d092c01d08149f450750039b` |
| `backend/src/test/java/com/budgetbuddy/PaymentFoundationMigrationPostgresTest.java` | `1056b56541fbab51e08c8f2466f826febc0df8c76ba8628ed73ccfced8018e5d` |
| `backend/src/test/java/com/budgetbuddy/PushDeliveryIntegrationTest.java` | `8b849f1df1950391b59bc5bdd2d5c28624efe3efee7f262d607b79ce20ac35f0` |
| `backend/src/test/java/com/budgetbuddy/PushLeasePostgresTest.java` | `c5375184a9cc397c7caee15674ac893fd2dd6beffaf7daf3a4e6d3ebaf40f73e` |
| `backend/src/test/java/com/budgetbuddy/PushSubscriptionHttpIntegrationTest.java` | `25ff2b790e02d8936f6851aea12e9afcc38e0852349d0e84fab2cb31f63e5456` |
| `backend/src/test/java/com/budgetbuddy/RestartPersistencePostgresTest.java` | `c3ca81d032e745debef4f29f970936097cfa46774b1d85bd41b38b3e2040c7dd` |
| `backend/src/test/java/com/budgetbuddy/TripAndGroupBudgetPersistenceIntegrationTest.java` | `c4e92d6fa559ac24cf9fb550815bfb3dcc54ce4604a44527953d59f377505291` |
| `backend/src/test/java/com/budgetbuddy/TripAndGroupBudgetServiceIntegrationTest.java` | `eef96a3afcb86114a69d91fadec371eceadd20fa57a2400277ba3a7236c7c29c` |
| `backend/src/test/java/com/budgetbuddy/TripControllerHttpIntegrationTest.java` | `64e9cdb051f351899d4c7288a53901f48fcf7e2d46926446b00b81d128c24b70` |
| `backend/src/test/java/com/budgetbuddy/UserAndCategoryPersistenceIntegrationTest.java` | `bd957f6a336eab09a015ae206ecb06e5c9595f57ebaed06c9fe76fd50f2a6670` |
| `backend/src/test/java/com/budgetbuddy/ai/DailyPlanPostgresTest.java` | `07b7ff180183a722dcbade8d794e63ce915c320ae407df0210931fe129ce12c9` |
| `backend/src/test/java/com/budgetbuddy/event/GroupExpensePostgresAcceptanceTest.java` | `71b7078f0d464afe081feb3aa75926f00a105ceef7adffa0e16bfeeb89f92f5c` |
| `backend/src/test/java/com/budgetbuddy/event/MemberPaymentPostgresTest.java` | `956da8739c6c5734d769b8b5b00cf61b5790f2a93bcf70d7f009fc9eb5d35c45` |
| `deploy/Caddyfile` | `12d7f7b8facc0fcd5c52ce96ec6597c00726dbf66884c244936ac6d65da7fdf3` |
| `deploy/production.env.example` | `a537d8b1a7872a87da3a0660dffb63da9226b1742fcd0f4813ba68880edb5330` |
| `docker-compose.demo.yml` | `eb3dd1c5575c311b89688d1f44ce3512341f43851f52bd6e08668107f526d079` |
| `docker-compose.production.yml` | `36094d021d4ba4517e72ca2159a58d09d21a18ad3ad08bcb9da6c7277f088e27` |
| `docs/CONTEXT_INDEX.md` | `261df3655c532ddab94e725dc5b838773bdedc4f15093f5218c7993b5b1ae5b7` |
| `docs/MVP_RELEASE_ENGINEERING_REPORT.md` | `c9ddece9d30b09d74dbd7eb65e1c0ec343635260fa86cf64dd86ef98926abaf2` |
| `docs/PROJECT_STATUS.md` | `78cd82d8c5224825d14ae543cf76f7df14966208f1c4611c91c6f7ce4780c792` |
| `docs/demo/DEMO_ACCOUNTS.md` | `f9fae64b9e2b9adada1930e1dcb59ccba087aef804f157676b9ae3485e1f3aa0` |
| `docs/deployment/CI_CD_GUIDE.md` | `110aa78f7e781607aad18b6cff13c61f41054ca0c1b1f87d702f2a9ca9d195df` |
| `docs/deployment/DEPLOYMENT_GUIDE.md` | `cd466448209e825f6f0ec08c99e40cb804017ca4f1a7204ad285136d963fbd5e` |
| `docs/evidence/RELEASE-ENGINEERING/.gitignore` | `050bf970e682235836d9da08d39b5177fbb457ce337d4c7fbf2656083a0ce631` |
| `docs/evidence/RELEASE-ENGINEERING/README.md` | `feb91d7e1b0603dfc791f1c9d0c9655027f5a214fd7c19667bee4233ceb33a1b` |
| `docs/evidence/RELEASE-ENGINEERING/backend-consolidated.json` | `9af747138cef7da6964fe44ec272cd6147a3b1e52cee77dcc5032472913f7bc3` |
| `docs/evidence/RELEASE-ENGINEERING/browser-finance-consolidated.json` | `7e4ab03b7bb31ff07b5f7f4b5e9adedc102b8f6872d5fc9cf269f88765eb2de0` |
| `docs/testing/PRODUCTION_DEFECTS.md` | `8ec8f50e37244f4ef71790b4c9d2156ba313a6e01ac0062acb9bb8ab90c574ec` |
| `docs/testing/TEST_CASE_CATALOG.md` | `b5b1409a0835f6cb431603791cfc7a8e98b736b0e8e28f729ac1210e7be2c0de` |
| `docs/testing/TEST_EXECUTION_GUIDE.md` | `d842ed311b7fe9d6d1647788ba2d32a79fe90151ddf11c017ea76e6a765345bf` |
| `frontend/.dockerignore` | `97906f3d3629f6ccb8e7ec5e7f438e9dd2b5a8047ac374dffc28dc13aadda48d` |
| `frontend/Dockerfile` | `a3023665cef6176240ca018ef0b0fe8850c01f5fc4c443af5c395263d030a5c3` |
| `frontend/nginx.conf` | `c3210b277a4d85c59fe40f8f4ccc56a82ead96a8c3b3fa99ad278f53b3160fd1` |
| `frontend/test/financial_boundary_closure_test.dart` | `6270b7c322878797ec8ac259ea3d67bac3c7bd8683be6b56c63e1d6a7caa389a` |
| `frontend/test/financial_response_boundary_test.dart` | `a9d7fb1ca985ec12ec62c43ce3637a43c06fbaa386fd24deef5fc201f35a3076` |
| `scripts/browser/.gitignore` | `853bdb9e4c430bb46f05289d0d2c37d6b99128f78ab80d4fa929c50af733be90` |
| `scripts/browser/demo-smoke.mjs` | `a293ee809edfbe9774181c9f98760ad31f5d64757a938c4c65bc704c9eaa9a37` |
| `scripts/browser/financial-journeys.mjs` | `411f14dface5f542f3a371ae04f3fb91999e1580a7731574e27f9f23c1b85d5a` |
| `scripts/browser/package-lock.json` | `bf78df31eae13b61b65a299444766c49ed0321f5703a033fdf78338f7416211d` |
| `scripts/browser/package.json` | `9c6d563fefa6d18eee59b9a453c300eb3da368839dace041888edaa1d7d06f79` |
| `scripts/browser/run-boundaries.mjs` | `350d69846cfb68484ee7d1ea139bdf246e6775fe3ade219552e89e8fc6e21ea6` |
| `scripts/browser/validate-config.mjs` | `47890b3a0cbe167a6b911fdfb74360119b505a287dd5005fed3d3b4a406f99e8` |
| `scripts/demo/frontend_runtime.py` | `118e907d77e3f06d903227dcd7fec7e0660f4c3e34456153972e356bb752cf44` |
| `scripts/demo/seed_demo.py` | `f05dd21113f46686e3f63489f18ee654642b7f8dd50ed7a39c6856d195f438fe` |
| `scripts/release/api_journeys.py` | `b9d37998d4b1270ab4530241e73691e43c3ebf1bda070d842fc7382984932235` |
| `scripts/release/avatar_http_contract.py` | `25b0269412cfb1de45d23d1e509b59138d4f8a7cdb5f0143221a48986996f4e3` |
| `scripts/release/backend_tests.py` | `92da2fa96f792c97ffafffa83eecb29237f4a348e8176ef393e8e42375173572` |
| `scripts/release/backup.sh` | `630aa649c34f27aa4a8407fdc0d0120aa4695ed7a9dc635f4e9c06bf64da16e3` |
| `scripts/release/export_openapi.py` | `223ab806e2a842f512fab62af0d30ca2612f3628001cd6815003f12b51f78528` |
| `scripts/release/rehearse_restore.py` | `05ea35db28439018bc8f9da8999d60dcd7a34323b0b01c4411107de95d7649db` |
| `scripts/release/run_api_smoke.py` | `dac3db268011e9141c820a20e6530f4515298c5d8d842a325f73b59416f5ae3c` |
| `scripts/release/run_browser_smoke.py` | `38631dc16c0df525a0993f2c049a1f2dfa6089e5dc6d9f20d702f990dfa6718b` |
| `scripts/release/testing/test-backup.sh` | `13267e577c23b8c85b134c9f28979db52cd7853793ee687d9f2582d17c83cb99` |
| `scripts/release/testing/test_browser_wrapper.py` | `0f347cd0fe5ed511db4a572da399eaa1af41b3f0372dedbfb50cdf864751f2ab` |
| `scripts/release/verify_containers.py` | `faefa2d7ecd4774f9d5f801c7f76cd701b86ce8a78f9c1418c65e570ab0ef4d7` |
