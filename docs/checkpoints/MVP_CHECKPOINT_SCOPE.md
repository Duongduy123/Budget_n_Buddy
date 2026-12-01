# Proposed integrated MVP checkpoint scope

Status: AWAITING HUMAN OWNER APPROVAL. Prepared 2026-12-02; no staging, commit or worktree creation performed.

Base: `92b9a444a627f24a7c93cddbe9931485ceae8c90`, branch `integration/monorepo`.

Purpose: preserve monorepo consolidation and the complete MVP-FINAL-DELIVERY implementation as one local common baseline for the assigned release/product worktrees. Includes source, V19, safe examples, Flutter dependency lock, focused tests, runtime opt-in and the retained live-journey script. Existing historical reports retain their scope; this checkpoint does not certify release readiness.

Proposed commit message: `chore: checkpoint integrated monorepo MVP delivery`.

## Included paths

101 reviewed changed/new paths below, plus this approval manifest (no self-hash). M/A hashes are raw working-file SHA-256 values; P is the approved partial-file content described below. These hashes are for detecting drift before staging; Git line-ending normalization may produce different blob hashes. Any later application change requires review before inclusion. Files absent from this list must not be added automatically.

| Change | Path | SHA-256 |
|---|---|---|
| M | `AGENTS.md` | `d381e14bc4ce83e1a22eca0826773ff276990b0126ea7f733c5a9190670ef510` |
| M | `README.md` | `35979245d38e00bff5daca72a054e953fd9310c7a09da77001ecd3c836b2bbe5` |
| M | `backend/.env.example` | `ab9b4137dbce5b5e4a49a8957875175fb0f7c40a63a4294577a8aad34769a299` |
| A | `backend/AGENTS.md` | `23427a25154eadb53dda50a21c368120d3a5605deb2aa392769cb331a1744286` |
| M | `backend/README.md` | `4ab31c44dee46d665a7c885dfbd4c1ed9aa422babaed047cbed9748e507e9f8c` |
| M | `backend/src/main/java/com/budgetbuddy/ai/AiBuddyService.java` | `153d5351f7dd4e9dd514a96b2508f1b5155f14c281e87db191659831959e405e` |
| M | `backend/src/main/java/com/budgetbuddy/auth/AuthService.java` | `bf1cd0ff2916f8330bc593fecf0124d5ac2ed8e0a755e05e56c95fa32baad30c` |
| M | `backend/src/main/java/com/budgetbuddy/event/GroupFinancialLifecycle.java` | `52b6adec35eebdb2d5559c651076951c949e1acb9e9d43e6618e9502a0cb76df` |
| A | `backend/src/main/java/com/budgetbuddy/finance/FinanceStatisticsController.java` | `e47624c029dc6e89570103271683f95d09784dae35e8b49edf083d14e4174b59` |
| A | `backend/src/main/java/com/budgetbuddy/finance/FinanceStatisticsDto.java` | `85ec2e903c6b0a28c9ba754282b778dae47f835fa2f438b98541a87ea6c7afec` |
| A | `backend/src/main/java/com/budgetbuddy/finance/FinanceStatisticsService.java` | `e4caf5a95ee9afee2dc958e8606fcb8b68f242501dc0878857f453ee59a2cd61` |
| M | `backend/src/main/java/com/budgetbuddy/payment/DebtOffsetService.java` | `1868aab38ba94f817760ee59a408f2578ee622fd5c9cf642f46b449e700426f2` |
| M | `backend/src/main/java/com/budgetbuddy/payment/MemberPaymentService.java` | `c0bcbc7aab658cff48542f03524c28249a61c90c6c7239454d485695b0a1471b` |
| M | `backend/src/main/java/com/budgetbuddy/transaction/TransactionRepository.java` | `b73406fdafb44c6fbac23687c3eabb64524f9a6f7fec6b1a5064a1ad2c90a392` |
| M | `backend/src/main/resources/application.properties` | `f66da5cecd6d584f242789d95c9a71bf921989a6ed0fcb442bffbc4e9a6c59f1` |
| A | `backend/src/main/resources/db/migration/V19__repair_system_category_names.sql` | `420778186ce6c49ca3cf264679adb2150f6e446fbf92f0138b5b15ce4ae53d7a` |
| M | `backend/src/test/java/com/budgetbuddy/FlywayMigrationIntegrationTest.java` | `d06176dd2e3dc9cfe0ef51d6b4acf1d91ca75d23b642a1bcd6a978d50915e1c3` |
| A | `backend/src/test/java/com/budgetbuddy/ai/AiBuddyAmountParsingTest.java` | `83bae188ecb8f8ff8a935db88e5903e9ba274fb736c907f06adb60abf27c6323` |
| A | `backend/src/test/java/com/budgetbuddy/category/SystemCategoryNameRepairMigrationPostgresTest.java` | `2d751288397ff9a4b164699c97b67668e7d58ca78f00b8afa6208bbbe02e303d` |
| A | `backend/src/test/java/com/budgetbuddy/finance/FinanceStatisticsPostgresTest.java` | `24a124cc14fc7cb1438a8841471efc29a45dea1c7e06b833005dbe8675a8235a` |
| A | `backend/src/test/java/com/budgetbuddy/payment/VietnameseNotificationPostgresTest.java` | `18a8278e8e9bf82beeff681c67a8e6c543e3fcc8f865dfdd8d6c7eff5c9945ba` |
| M | `docker-compose.integration.yml` | `6fdc25c664a7a81bbcc58e5d765329fafc93f5afe7bdad2eee0206037a9c04f4` |
| A | `docs/CONTEXT_INDEX.md` | `62c6845fbd93426d21ce0e810e7d0392d281a80fff86b872c52888fe35266053` |
| M | `docs/FRONTEND-BACKEND-CONTRACT.md` | `ebd9b280d60912a94f2e5b18b10f046df357dd53e94f705296b86e6444ab30b6` |
| M | `docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md` | `b1dbe35d983894472ad5f1b8d620f6895a5478a42b4f22ab4a3ec3a65e2e7518` |
| A | `docs/MONOREPO_MIGRATION_REPORT.md` | `7b2deb1dd2e7f8c1624991d192925eb2a301f3e5f1abeb30e7b0f59a1dc454f2` |
| A | `docs/MVP_FINAL_DELIVERY_REPORT.md` | `5f8433f8bb094e79979e2a241d78b1b77def75b1cb691d607078639130fcb216` |
| A | `docs/MVP_FINAL_EXTENSION_PLAN.md` | `8a0fde3a496894a5f08b8df4b589a65532d9865509e022b71040b122fe345a9c` |
| A | `docs/PROJECT_CONTEXT.md` | `122b16bfa4c777387602dfb6996d70758a0e1de1dbf0b617ad7cc493dde10a08` |
| A | `docs/PROJECT_STATUS.md` | `62d2366a4683fc7df0aa5759c6c4b032ed4886feeba9f29aab710386271ade6e` |
| A | `docs/evidence/MVP-FINAL/live_journeys.py` | `3de0403aa912171bb09dec383996bf53c57fa218a02d8a882444d17e1d8904a6` |
| M | `docs/group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md` | `84e89c464f57c855b9bb4a6aee53b327457ba87ee4641a6585aedc6f52764c36` |
| M | `docs/group-budget/GROUP_BUDGET_IMPLEMENTATION_PLAN.md` | `4a0e4f463b167e01acbe7f6c99feef58b7584bc6be3333db268138d6280ca52e` |
| M | `docs/group-budget/GROUP_BUDGET_TECHNICAL_DESIGN.md` | `70a7b7729beaaf0cea61389f6cdf2c7d9b002d6a94166b1c9a7a7c2dab06e434` |
| A | `frontend/AGENTS.md` | `7d6179ea613655cfa700e04ad2cdb389b93e03de36e011690354f2b9757c903a` |
| M | `frontend/README.md` | `c4dd0b3b7f0cc07d4617ddeb76fc63234e002ebd9c023788dc9989055afcdd39` |
| M | `frontend/docs/backend-reference/README.md` | `3e5160c10c9e7ed933c9efc597bc7be97df14a255913f65c3b184912ec24bee0` |
| M | `frontend/lib/app.dart` | `4e83ad1d5eb3de16f391a526e4bff9c599671338fa95fe0fe5cec33dd8f1c4de` |
| P | `frontend/lib/core/constants/api_constants.dart` | `7e69534a0a0e5c7c9b50d5fa9b40f66f0f6c0f6377b6e407b6d8f76e9b7a19d4` |
| M | `frontend/lib/core/constants/app_routes.dart` | `6eb109616661963fb809e11cfae702833ae0a09566ca3f37d3f31adce782d1d1` |
| M | `frontend/lib/core/utils/financial_refresh.dart` | `97abdc577b2ec2d991846f673981c1c12adc7c5fe4cdb6cb248808c0802065d8` |
| A | `frontend/lib/core/widgets/bb_page_width.dart` | `1d2f0b3b5a7d8d4dcf32f9c602fe1ca343a1040a7a32c7f98eeda5e16ce7ace6` |
| M | `frontend/lib/core/widgets/transaction_tile.dart` | `7673f9eea4978c2f5f606fab87ad609f53b67d967cf19c17b52b31e561d25bda` |
| M | `frontend/lib/data/repos/api_budget_repo.dart` | `6dcec288a548b59a9eee668a32d71987f52b6a20d3a81ff46f946c9b7171d735` |
| A | `frontend/lib/data/repos/api_finance_statistics_repo.dart` | `a2a84222d4cc0f3338f46320e90741d8e836e86ae37c0b81da00000c4b309a34` |
| A | `frontend/lib/data/repos/api_group_budget_repo.dart` | `1fb65639513df3b2248441074a4d4d159a35bdf7fb7bb665a8d2e52382aee1ef` |
| M | `frontend/lib/data/repos/api_transaction_repo.dart` | `462376eb68aaca7607c6a2ca18abc1bd54a29057ee9b54e57fe343b5959b395f` |
| A | `frontend/lib/domain/entities/finance_statistics.dart` | `9acc05cb0124aa5c97ae0699c05d727db51e7cbb3c0df2f150e01d5a6ef5c16e` |
| A | `frontend/lib/domain/entities/group_budget.dart` | `31caa4028573f7cae4360b1e4adf5befa8cd81194af525a76483012c6834f46d` |
| M | `frontend/lib/domain/entities/transaction.dart` | `86287bcf76baff81b59ecb4dc913671d0a35d30038e13eba4249cbd87c2b61d9` |
| A | `frontend/lib/domain/repos/finance_statistics_repo.dart` | `203ce04b20bcbf94f2d7ba096f8150ab0763311d6711eebc8d04337a258d0708` |
| A | `frontend/lib/domain/repos/group_budget_repo.dart` | `aa037819fab0986717aea3e4206322a4d748e7f6c3312817be108d86b4ab086b` |
| M | `frontend/lib/domain/repos/transaction_repo.dart` | `eaea031455a7cfe4a191798591b73cec00d59ff3a0edbb9221119b8f458fbda0` |
| M | `frontend/lib/domain/usecases/budget_usecases.dart` | `a886b7dfe83c2b1db273d290b891f4db41d75fd72a2976de3d686e7f338e1fe0` |
| M | `frontend/lib/features/budgets/presentation/controllers/budget_controller.dart` | `b06e34c542928663742f9fd22ab4d45af3efbb2ee2c0aeeb2517377215acff44` |
| M | `frontend/lib/features/budgets/presentation/pages/budgets_page.dart` | `1205f0e7f7f0b308c1d12fcb5c4c2418f62558363bd922c1a91ad1d28b10b279` |
| M | `frontend/lib/features/budgets/presentation/widgets/category_limits_dialog.dart` | `be5cc32d23aedfcc38d9b8804c59cdb847f19d9c4d430f1581ec7c770a3a8722` |
| M | `frontend/lib/features/dashboard/presentation/pages/dashboard_page.dart` | `b1ff9cba0e8eb0587d6aff9a69514d4543916501efd040cae4d38e8a616d5af3` |
| A | `frontend/lib/features/finance/presentation/controllers/finance_statistics_controller.dart` | `cb993227bfa0201849e95e9fa5a5268e735e641340c1b883e4d5193959712ebd` |
| M | `frontend/lib/features/finance/presentation/pages/personal_finance_page.dart` | `d7cb5cf0029522205ed89e0a445c58a06aca8b3dc3586088f83955c76bb1a42d` |
| A | `frontend/lib/features/finance/presentation/widgets/finance_statistics_section.dart` | `04b413202c7d0a80ee6c82fc0c09becff4229459b1b97e90e42fb52321597226` |
| A | `frontend/lib/features/groups/presentation/controllers/group_budget_controller.dart` | `bf63df2605151a8bab357f8ec7a5cb53bb3bbd34329b979a8ceff85b5d8a5717` |
| A | `frontend/lib/features/groups/presentation/controllers/group_workspace_controller.dart` | `61b1daaac854015045dfba7c306ec3f4706e6a09c128c04f55021c10e7126370` |
| A | `frontend/lib/features/groups/presentation/controllers/member_import_controller.dart` | `392840d46bdf9cc21a8ef071348b7434761a2236f3af9fc3db3316400919a33a` |
| A | `frontend/lib/features/groups/presentation/group_errors.dart` | `d01415c877ccb859cc64c6b288d8d660785370f2eecfca04964ea87fc26f386d` |
| A | `frontend/lib/features/groups/presentation/pages/group_detail_route.dart` | `6b83fee406f8a6429d61e4aab1dd07a3e43443da8f021e627a4216c71b71b61c` |
| A | `frontend/lib/features/groups/presentation/pages/groups_page.dart` | `d129d1125a3706cfe3aa6ec9d66781ad109694e389cba203cbfff79f4b0a6930` |
| A | `frontend/lib/features/groups/presentation/widgets/member_import_widgets.dart` | `36d1f57220cda4287a134b62781bac577a9578a66b79a90631b3655cfcf44bfa` |
| M | `frontend/lib/features/notifications/presentation/notification_target.dart` | `bae570b8a63ae53ee4177a638144931600e93292143e9071c8bef91cdf819a80` |
| M | `frontend/lib/features/payments/presentation/pages/debts_page.dart` | `bba0aeb953a7bd859aafe1bc897162f7efb9c153e2848b5eb93ad7b7d71f4301` |
| M | `frontend/lib/features/payments/presentation/pages/payment_page.dart` | `50d89e0eece7a4713a791f7cf8189c3319d4782cdc406d16bac54ec80e9d49f6` |
| M | `frontend/lib/features/transactions/presentation/controllers/transaction_controller.dart` | `14ab148abe81691d6f80d7a1ee458081ea5f741657f4243c55513a10ed5acb09` |
| M | `frontend/lib/features/transactions/presentation/pages/candidate_review_page.dart` | `ef20197add7aa8e767bb80f1ee070128426ff896138f089cdace6cfa95bd1949` |
| M | `frontend/lib/features/transactions/presentation/pages/record_expense_page.dart` | `252944828acd9ee6867878d484e7a642486452d4f0f47eb81cde4710463f8c96` |
| M | `frontend/lib/features/transactions/presentation/pages/transactions_page.dart` | `c51819bceccbba9cc2fbd1bac40229f5fcbc43aaf53a48a31e0f259d2a322bb1` |
| M | `frontend/lib/features/transactions/presentation/widgets/activity_signature_chart.dart` | `2e2fcfa46f59d353ac7af92e14a097518a534bb752d5be274d0806b075d8cf15` |
| M | `frontend/lib/features/trips/presentation/controllers/trip_controller.dart` | `3add149c5dfa30a706ba85d9e7b6c16d6190be29b74d4ccf0fc116921afae754` |
| A | `frontend/lib/features/trips/presentation/pages/group_detail_page.dart` | `dc3ea5f184607c32686a0222a278a8d4edd96962602f52f2e4a02baf7cfbfa79` |
| M | `frontend/lib/features/trips/presentation/pages/trip_detail_page.dart` | `1956a2422d11f68f3573177fc1922c4fbc4011312fc2ceb4dabf10d68f583874` |
| M | `frontend/lib/features/trips/presentation/widgets/add_trip_sheet.dart` | `3189e4d88f1bb79197d3027c24f930e7222154029082882954772e64af31f90a` |
| M | `frontend/plans/NEXT_SESSION.md` | `fd004ddc5fb9de4abad179704dc2ee4a1a5b23c41dde16da32ff24a4fcd65f77` |
| M | `frontend/plans/PROGRESS.md` | `59f7688d41abfc7d46ab68e96a5bf7792d3b496f357ccc47f7f107f961907490` |
| M | `frontend/pubspec.lock` | `159acbe533d3a6353c2340cdc3fc66b803c5157c8393e9dc3151963e9081e258` |
| M | `frontend/pubspec.yaml` | `756d4219e3c2ad49ab993a2a9f9ff2ac0fbbd6820a7668b7ef6529504d015e03` |
| M | `frontend/test/activity_luminous_test.dart` | `af885b6867c39b60e9bfc6b99a891e030bd113e610d8cd4c206f8c60c5c0a96c` |
| M | `frontend/test/event_expense_entry_test.dart` | `904661ee306ec9a410c20672bfaa4a935ccfb4d0a800204a88fc377edbd40e8a` |
| M | `frontend/test/event_workspace_test.dart` | `b7e5a9d3da5794eb9e63220655a270603d82fe0b9db64f4ea8f4f6acf8ef243f` |
| A | `frontend/test/finance_statistics_test.dart` | `b7b99bd567fc2680a59a4264950968e41ff6065db4dfe84dd2ab304c6081a70c` |
| A | `frontend/test/group_budget_test.dart` | `d3cb373b66fdae4c6a91a03395fa9fa73f7c048657b1c19cac4b900598e06618` |
| A | `frontend/test/group_workspace_ui_test.dart` | `765fd43de87e9893f64eed842a39b33ebd1c136dbc10d68bacff2d78a8d870cc` |
| M | `frontend/test/p3_final_06a_test.dart` | `2efc05c6a510f9cca5e1883c5087ff6fdbf7e3699c31eca135dcb00ec1bc890b` |
| M | `frontend/test/persistent_header_test.dart` | `cc07ae02053106b816c0f4996161f56bbe6258518d0ac10612f781bed63dd740` |
| A | `frontend/test/phase4_ui_test.dart` | `3bdfb70af2e01488643e1b00bc0533b11683213fc5bcd3c422d3811655c33bf7` |
| A | `frontend/test/request_counts_test.dart` | `e353396066e289f8abbf70c61b028c80280ecbf5a8085599458d516d3771b24c` |
| A | `frontend/test/support/fake_group_budget_repo.dart` | `ddc5caee783e72df76c68527aa0c01e4c01c934abaa175c0420b95979c7c9061` |
| A | `frontend/test/support/mock_finance_statistics_repo.dart` | `69e810c5a9fcc75d86f67680f954d2e791ce41055471c69c5b1e2d7b97825fdd` |
| M | `frontend/test/support/mock_transaction_repo.dart` | `4f6e6affbc9fa4d37c24fb4d1522e8cdf7170c243e878e4cfb23fbe2971eb607` |
| A | `frontend/test/support/recording_api.dart` | `3a4b522cc3af6456f011b3eba6b8f95a556c3c8a6928ac97af5d37b97ef622f6` |
| M | `frontend/test/widget_test.dart` | `8864d4e57330dfaeeacedada55c832c216988a8627bab8baad84b62a30005c8f` |
| M | `scripts/compose-smoke/runtime.sh` | `16c41dc4a2eae582d6202e6618dd0e50d70a51d13091a7813a5a335f0b94384b` |
| M | `scripts/compose-smoke/smoke.py` | `dbdd3aff9a3439d76d5457bc959a9558f1d3b1ec8a956fead935003377f4ad4b` |

## Partial-file rule

`P` = `frontend/lib/core/constants/api_constants.dart`: include GroupBudget route helpers and the finance-statistics endpoint only. Exclude the newly added blank line, `Current-user avatar` comment and `authMeAvatar` getter between `authMe` and `transactions`. Removing only that new avatar block from the current bytes exactly reproduces the recorded MVP hash in the table. Stage that reviewed partial content through the index after approval while preserving the complete working file. No source file was edited during preparation.

## Excluded dirty/untracked paths at inspection

Preserve these in the original checkout. Product-hardening changes belong in the Product worktree after creation, under their own assignment; no reset/stash/deletion or automatic transfer is approved here.

| Path | Preserved raw SHA-256 |
|---|---|
| `backend/pom.xml` | `4a92ca620b6951a8bec2b169e6c622e3b8ed3005b8cc326b2dd75fd675ca403b` |
| `backend/src/main/java/com/budgetbuddy/auth/UserEntity.java` | `71dd7dfb4debb118ceb6de808c5767d294bf089336bfbbe5860b77a5dbd87336` |
| `backend/src/main/java/com/budgetbuddy/common/exception/GlobalExceptionHandler.java` | `de23aeda343a1be3ffb24746b2ce2952a80bb4ab5b7d9c489c0071cb0221cc25` |
| `backend/src/main/java/com/budgetbuddy/push/FcmPushSender.java` | `5e9015638bb2095c08e89fca579b7bbdd16e0a111ed7efbb286f7cb6ed0ae89b` |
| `frontend/windows/flutter/generated_plugin_registrant.cc` | `e6f3e420c09cd0687117d137cb039aff4e2311103faabbc58317fb2e0b2874cb` |
| `frontend/windows/flutter/generated_plugin_registrant.h` | `dbc11635d7b1ba1887adf40df5b83d634e9c3ab0bee34510c71528bb4d73602a` |
| `frontend/windows/flutter/generated_plugins.cmake` | `96651e22f875c7056c938a64b94463b283f6ed58954e9282f4d308299ebfe800` |
| `backend/src/main/resources/db/migration/V20__user_avatar_asset.sql` | `b2ffcece3e3911865a016ffdeb15c0473358f232f8e170edabee2408cf770728` |
| `docs/HARDENING_SHARED_INTERFACE.md` | `31d84f183fd018f8a7147ff7d705a4bb8debf2d316335dc4eb0a1f8b6a351538` |
| `docs/evidence/MVP-HARDENING/bea_security_checks.py` | `7553ace4d989af6e2e8c6692f0ad175cd348e74cf6efda80b8a4a8cca05ef51d` |
| `docs/evidence/MVP-HARDENING/bea_security_checks.run1.txt` | `a5d7a47604bf12eb6b9bb3b3eb3e30732119ba90f957b12fea2567e3b6e3d876` |
| `docs/report-reference/01-product-overview-and-mvp-scope.md` | `2f472fa73deeebef697bcb14aefac1ec1c82c38748ad0a9df6efc644592dff5f` |
| `docs/report-reference/02-directory-structure.md` | `db48086bb3038d0ca31655fed8afbff072ecadfbedf82483a073695d5960530b` |
| `docs/report-reference/03-system-architecture.md` | `d5f1af6968fc8a552a3d8acf776b6d814abeebb730eb38fa5c347e743ed4464e` |
| `docs/report-reference/04-backend-module-architecture.md` | `b2d8cd9c29d86a2a949a53afa833c15d7d9a48e65c2bbe9f0ea513fa915d28cc` |
| `frontend/android/app/build.gradle.kts` | `4b9cd2998ca79b38628e775e7b735851b178d0ba5403e4ddc0e05ce696c27246` |
| `frontend/android/app/src/debug/AndroidManifest.xml` | `c3a2de262a11b2e7f49b66cf7acc7920d097cf2f2adb0a9196b260b88e84d0e3` |
| `frontend/android/app/src/debug/res/xml/network_security_config.xml` | `17f07fda15b6ae6921309fbbc787a8ee01c7389a0340a46a1b78b1247e76857a` |
| `frontend/android/app/src/main/AndroidManifest.xml` | `578619f99d1c3f2b783007e6a446380d30c9288deef400c0782267cc4fc40dad` |
| `frontend/android/app/src/main/kotlin/com/budgetbuddy/budget_buddy/MainActivity.kt` | `5c8025824aafda2443dc79ca2019a893be7f69980817c11bae3a0916eb5aa1f7` |
| `frontend/android/app/src/profile/AndroidManifest.xml` | `c3a2de262a11b2e7f49b66cf7acc7920d097cf2f2adb0a9196b260b88e84d0e3` |
| `frontend/android/app/src/profile/res/xml/network_security_config.xml` | `17f07fda15b6ae6921309fbbc787a8ee01c7389a0340a46a1b78b1247e76857a` |
| `frontend/ios/Runner/Info.plist` | `a0225e22ca36c6ed58c504441d894665e6d2148ddc1563449ba0e5b82340d8f4` |

Also excluded: ignored `.env`/credentials, service accounts, user-machine settings (`.agentsroom/`, `.claude/`, `.vscode/`), generated SDK/platform state, `backend/target/`, `frontend/build/`, `.dart_tool/`, local databases, logs, caches, legacy `frontend-v2/`, ZIP archives and existing runtime ownership records. Already tracked baseline files outside this change list remain inherited from HEAD; the checkpoint is not a repository-wide cleanup.

The excluded backend POM dependency, avatar entity, global exception handler, push-sender changes, V20, mobile files and hardening documents appeared during this live inspection and belong to Product Hardening, not MVP-FINAL-DELIVERY. They must not leak into the MVP baseline. Shared files that later acquire hardening hunks must be split by a reviewed patch or cause a stop; the entire current file must not be staged indiscriminately.

The three Flutter Windows generated files are explicitly excluded even where Git's content diff is empty after line-ending normalization. Keep their original bytes. `frontend/pubspec.lock` is included: it is the reproducible application dependency lock, with the SDK localization dependency added by MVP delivery.

## Review and execution gate

The index was empty at inspection. No Flyway migration before V19 is changed. Basic changed-file whitespace check passes; application tests were not rerun for checkpoint preparation. Pattern scanning of selected paths found no private-key, service-account JSON, Google API-key or GitHub-token format. This limited scan is not a complete secret audit; fictional test passwords and safe example values remain intentional. The live-journey script contains disposable-account generation and runtime parameters, not captured session credentials.

After explicit approval: recheck this manifest against current bytes; stage only these exact paths and the manifest, applying the P partial-file rule; inspect cached scope/whitespace and excluded-file preservation; create the local checkpoint; create both branches/worktrees from its exact SHA. Verify identical starting commits and complete MVP files. No push/deploy. No runtime operation during checkpoint/worktree preparation. Preserve `mvp-final-01` and all protected resources.

Assigned destinations:

- `D:/HCMUT/K261/dath-cnpm/ass/BudgetBuddy_Release`, branch `feat/release-engineering`.
- `D:/HCMUT/K261/dath-cnpm/ass/BudgetBuddy_Product`, branch `feat/product-hardening`.

Both destination paths and branch names were absent at inspection. Worktree creation outside the current writable root may require filesystem escalation after approval; no such action has been attempted.
