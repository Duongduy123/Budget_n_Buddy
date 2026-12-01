# Budget&Buddy — P3-FINAL Implementation Handoff (UI/UX checkpoint)

**Date:** 2026-11-30 · **Branch:** `refactor/duy/theme`. The whole 05A–06B.1 implementation, tests, reports and screenshots were committed and pushed by the repository owner as `3283eee`; this file was corrected afterwards (see §9).
**Purpose:** close the visual implementation phase and give frontend–backend integration a stable starting point.
**Status:** UI **implementation approved and locked** by the product owner. **Live backend integration: pending (NOT VERIFIED). Performance verification (P3-FINAL-07): pending, not started.** This file supersedes `P3_FINAL_REVIEW_HANDOFF.md` for everything after 05A; it does not repeat design specs.
Documentation only: no source, test or dependency was changed while writing it, and no analyze/test/browser run was repeated.

---

## 1. Approved designs and locked components

| Area | Approved design | Notes |
|---|---|---|
| Home | Serene Aurora | unchanged since 03 |
| Activity | Aqua Pearl | sticky filter strip is opaque when scrolled (06A) |
| Wallet | Design 3, Aurora Aqua | header theme-aware in dark mode (06A) |
| Profile | Sage Porcelain | unchanged |
| Event list | Golden Horizon | whole-card hover/focus/press state layer (06A) |
| **Event Details** | **Golden Journey Workspace** | cover hero, Golden Horizon budget summary, tabs Tổng quan / Thành viên / Chi tiêu, fixed "Thêm chi tiêu" action, management menu (06B) |
| Finance | Glacier Teal | unchanged |
| Navigation | Shared dock on Wallet and Event list; **none** on Event Details (dedicated bottom action) | 05A / 06B |
| **Expense entry** | **One unified flow**: dock "+" and Event Details open the same four-option selector | 06B.1 |

**Locked — change only with a new authorization:** Login; `FinancialCardSurface` and its P3.2 parts; production typography; 430 dp shell (`BbCanvasShell`); dock internals; page recipes in `docs/design/PAGE_ATMOSPHERE_RECIPES.md`; the Golden Journey reference (`docs/references/BudgetBuddy-Golden-Journey-Workspace.html` plus three PNGs). Rules that still hold: no runtime `BackdropFilter`, no new dependencies, no idle animation.

### Event Details behaviour (locked)
- **Leader badge** "Trưởng nhóm": verified in code (`trip_detail_page.dart:503`): `_isLeader(m) = m.role == 'OWNER' || m.isOwner`. **There is no precedence between the two signals: either one makes the member a leader** (logical OR). `TripMember.fromJson` (`trip.dart`) sets `isOwner = json['isOwner'] ?? (role == 'OWNER')`, so an explicit backend `isOwner: false` does not demote a member whose role is `OWNER`, and an explicit `isOwner: true` promotes a member whose role is not `OWNER`. List position and `createdBy` are never used. The same predicate gates "Chỉnh sửa ngân sách" and hides the remove action on the leader row. Not changed. Open question for integration: confirm the backend never sends `isOwner: true` for non-OWNER members.
- **Budget summary:** with a limit it shows total, spent, remaining, %, "Dự kiến/người" (labelled as not a debt). With a null/0 limit it is **tracking-only** (no remaining, no %). Over budget shows "Vượt ngân sách".
- **Money semantics:** only `outstandingPayable` ("Còn nợ") and `outstandingReceivable` ("Chờ nhận") are debt. `netBalance` and `fairShare` are never shown as debt. Inactive members appear under "Đã rời nhóm".
- **Data disclosure:** a small "Dữ liệu demo" chip appears only when the data source provides no event-wide ledger (mock/session mode).
- **Management menu:** "Chỉnh sửa ngân sách" (leader only, a UI decision; backend stays the authority) and "Xóa sự kiện" with confirmation.

### Unified expense entry (locked)
- Event Details → `AddExpenseModeSheet.show(context, tripId: <event id>)` → same four options (Nhập thủ công, Quét hóa đơn, Giọng nói, Phân tích văn bản).
- `RecordExpensePage` with an event context: project dropdown preselected with the real event and disabled; "Đánh dấu là" forced to the existing value `Chi tiêu sự kiện` and disabled; save always sends the locked `tripId` (plus `paidByUserId`). AI candidates carry no event field, so AI output cannot override it.
- Save → `TransactionController.addTransaction` → `POST /api/transactions`. "Lưu & thêm tiếp" keeps the context. After return, Event Details reloads ledger and member summaries silently and keeps the selected tab.
- The global flow (dock "+") is unchanged: editable, defaults to "Chi tiêu cá nhân".

## 2. Implementation status

| Task | Verdict | Report |
|---|---|---|
| P3-FINAL-01 … 05A | completed | `P3_FINAL_REVIEW_HANDOFF.md` |
| 05A Event shared dock | PASS, approved | `P3_FINAL_REVIEW_HANDOFF.md` §3 |
| 06 Independent review | PARTIAL; findings listed, **not all fixed** | `P3_FINAL_06_REVIEW_REPORT.md` |
| 06A Task A: **only the three confirmed defects** (Wallet dark header, Event card state layer, Activity sticky strip) | approved | `P3_FINAL_06A_TASK_A_REPORT.md` |
| 06B Task B (Golden Journey Workspace) | PARTIAL PASS, approved | `P3_FINAL_06B_TASK_B_REPORT.md` |
| 06B.1 Unified expense entry | PARTIAL PASS, approved | `P3_FINAL_06B1_REPORT.md` |
| **06C / 06C.1 Persistent Context Header + shared navigation** | **UI implementation ACCEPTED** (06C: PARTIAL PASS; 06C.1 scoped: PASS) | `P3_FINAL_06C_REPORT.md` |
| **07 Performance** | **NOT STARTED, blocked** | `docs/tasks/07_performance-regression.md` |

**06A scope:** 06A fixed the selected, user-confirmed defects only. Other 06 review findings were **not** fixed and remain open (dark-mode section titles P2-5, weekly chart label collision at 430 dp, and the P2/P3 items in the 06 report). See §6.

## 3. Relevant source files

| Purpose | File |
|---|---|
| Event Details page (~2,100 lines) | `lib/features/trips/presentation/pages/trip_detail_page.dart` |
| Event workspace state (loading/ready/error, stale-response guard) | `lib/features/trips/presentation/controllers/event_workspace_controller.dart` (new) |
| Shared cover rule + backdrop (list and details) | `lib/features/trips/presentation/widgets/event_cover.dart` (new) |
| Event list (state layer, cover delegation) | `lib/features/trips/presentation/pages/trips_page.dart` |
| Shared expense form (event lock) | `lib/features/transactions/presentation/pages/record_expense_page.dart` |
| Four-option selector (unchanged) | `AddExpenseModeSheet` (in the transactions widgets) |
| Activity sticky strip | `lib/features/transactions/presentation/pages/transactions_page.dart` |
| Wallet header | `lib/features/wallets/presentation/pages/wallets_page.dart` |
| **06C** shared layout / navigation | `lib/core/widgets/persistent_page_layout.dart` (new `BbPersistentPage`, `BbHeaderPart`), `lib/core/navigation/header_actions.dart` (new `HeaderActions`, `HomeShellRegistry`), `lib/core/widgets/brand_header.dart` (default handlers, `part`), `home_shell.dart` (registers handle); pages: `dashboard_page.dart`, `personal_finance_page.dart`, `trips_page.dart`, `trip_detail_page.dart`, `profile_page.dart`; tests `test/persistent_header_test.dart` (24), `test/widget_test.dart` (3 finder lines) |
| Entities | `lib/domain/entities/trip.dart` (`EventMemberSummary`), `transaction.dart` (`Transaction.fromJson`) |
| Repos | `lib/domain/repos/trip_repo.dart` (`getEventTransactions`, `getMemberSummaries`), `data/repos/api_trip_repo.dart`, `data/repos/mock_trip_repo.dart` (returns `null`) |
| Tests | `test/p3_final_06a_test.dart` (3), `test/event_workspace_test.dart` (13), `test/event_expense_entry_test.dart` (7), `test/trip_api_test.dart` (fake repo updated) |

## 4. Latest validation evidence (as reported at the end of 06B.1; not re-run for this checkpoint)

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | **222/222** pass |
| Browser (mock-data release build, exact-size iframes) | Event Details at 360×800, 390×844, 430×932, 1280×800; selector from Event Details, locked form, cancel, 390×844 and 1280×800; no console errors |
| Evidence folders | `docs/screenshots/p3-final-06/`, `-06a/`, `-06b/`, `-06b1/` (plus earlier `-05a/`) |

## 5. Remaining integration limitations

1. **Live backend expense submission is NOT VERIFIED.** No authenticated event expense was ever sent to a real backend. Evidence is the published OpenAPI schema, fake-repo tests (exactly one transaction with `tripId` and `paidByUserId`) and unchanged request shape versus the legacy sheet.
2. **Live event ledger and member summaries are NOT VERIFIED.** `GET /events/{id}/transactions` and `/members/summary` were checked against OpenAPI only. Outstanding payable/receivable, historical members and the real-ledger path (no "Dữ liệu demo" chip) are exercised only with fakes.
3. **OCR and voice end-to-end browser verification is incomplete.** The image picker and microphone dialogs cannot be driven in the test browser; those modes are covered by code inspection and by opening the form with image/voice drafts. A real browser save was also not completed (typing into Flutter web fields was unreliable); saving is covered by widget tests.
4. **Event listing settlement data source.** `trips_page.dart` still computes settlement from the signed-in user's personal transactions, not the event-wide ledger, so list-level settlement can differ from Event Details.
5. Mock mode has no event-wide data: Event Details falls back to the session-local list and discloses "Dữ liệu demo".
6. The event ledger endpoint has no pagination in OpenAPI; the UI pages locally (40 rows + "Xem thêm").
7. Backend wallet capacity (8) is enforced only in the frontend; not confirmed on the server.
8. No UI to edit event name or dates (none existed before). Budget-edit gate for the leader only is a UI decision to confirm.

## 6. Known technical debt

| Item | Detail |
|---|---|
| **Legacy expense sheet still has an active consumer** | `AddTransactionSheet` (`lib/features/transactions/presentation/widgets/add_transaction_sheet.dart`) is no longer used by Event Details but `ai_expense_sheet.dart` still calls it (lines ~285 and ~520). It was therefore not deleted. |
| **Category encoding on the legacy path** | The legacy sheet shows corrupted category labels (mis-encoded text). The unified form reads categories from the category controller and is not affected; paths through the legacy sheet still are. Not investigated further. |
| **Shared selector dark-mode readability** | The `AddExpenseModeSheet` option titles are dark on dark in dark mode, in the global flow as well. Dark mode was not redesigned. |
| **Dark-mode section titles** | Home, Event, Finance and some Profile row titles are dark-on-dark; identical in the pre-migration baseline (P2-5 in the 06 report). Light recipe surfaces stay light in dark mode by design. |
| **Note suffix** | When a form is classified as an event expense, the form appends "Chi tiêu sự kiện" to the note (existing behaviour, left alone). |
| **Weekly chart label collision at 430 dp** | Pre-existing, found in 06. |
| **Navigation back-stack** | Dock taps from Wallet/Event list clear the stack and rebuild `HomeShell`. |
| **Parity limits** | No numeric pixel diff against the HTML references; ribbon/arc geometry is a visual match only; no WCAG contrast measurement; text scale beyond default not tested. |
| **Legacy classification default** | `ExpenseDraft.markAs` defaults to personal; the event lock overrides it only when an event is set (a regression that the browser caught, now tested). |

## 6A. P3-FINAL-06C additions (persistent header)
**Status (06G checkpoint):** UI implementation **ACCEPTED**. Live backend integration **PENDING**. Standalone GroupBudget integration **PENDING**. P3-FINAL-07 performance verification **NOT STARTED**. Accepted test evidence (run by the implementer at the 06C.1 candidate, not re-run for the checkpoint): `flutter analyze` clean; `flutter test` 248/248 (222 prior + 24 persistent-header + 2 dark-mode). Evidence: compact set in `docs/screenshots/p3-final-06c/` and `-06c1/` (kept in Git); the full 140-file set plus the scratch browser scripts is archived outside the repository at `D:\HCMUT\K261\dath-cnpmss\evidence-archive\p3-final-06c\` (local only, not in Git).
06C.1 additionally fixed: dark-mode titles in the fixed headers (Finance, Event list, Profile name) and both 1.5x overflows (Event-list budget row, Profile theme toggle); the earlier note about those two pre-existing overflows below is historical.
Design and fallback policy: `docs/design/PAGE_ATMOSPHERE_RECIPES.md` §8. Report: `docs/P3_FINAL_06C_REPORT.md`. New technical notes:
- At 1.5x text two **pre-existing** overflows exist on untouched widgets (identical on the pre-06C baseline): the Event-list budget-card row (`trips_page.dart`, 7 px at 360 dp) and the Profile theme-toggle row (`profile_page.dart`, 6.5-33 px). Not fixed (out of 06C scope).
- A pinned `SliverPersistentHeader` at the top of the viewport does not receive `overlapsContent`; the Event Details tab backing uses `shrinkOffset > 0`.
- Browser pinned-tab evidence used mock data (short lists); the long-list (30 rows) pinned behaviour is covered by widget tests with measured coordinates.
- Header proportions were measured in the browser with production fonts; widget tests use test fonts that are wider, so the fallback triggers more often there.
- Backend ownership flags (GB-01/GB-02: `owner`/`isOwner` derived from role) were not re-verified live; frontend ownership handling is unchanged.

## 7. Pending: GroupBudget domain generalization

Deliberately **not implemented**: no standalone GroupBudget, no schema or API-contract change, no Home "Nhóm chi tiêu" routing change. Event Details is the only group-spending surface today. When the domain model is generalized (an Event is currently the group container), expect to revisit: `EventWorkspaceController`, `EventMemberSummary`, the Event list settlement source, the leader/budget-edit permission, and the `Chi tiêu sự kiện` classification value. Needs a backend decision first.

## 8. Deferred: performance verification (P3-FINAL-07)

Not started and still blocked until explicitly authorized. No frame-time, jank, memory or shader measurements exist for any of the six pages or the new Event Details (large page, tabs inside a pinned header, up to 40 rows plus "Xem thêm"). Cold start and the occasional blank first iframe load seen in 05A are uninvestigated.

## 9. Git checkpoint (corrected 2026-11-30)

| Item | Fact (inspected with git) |
|---|---|
| Implementation commit | `3283eee` "add trip management, transaction recording features, and phase 3 final documentation and tests", author `galery`, 2026-11-30. 116 files, +4,171 / −617. It contains all 11 modified source/test files, the 2 new source files, the 3 new test files, the reports, the design-doc additions, the Golden Journey references **and all 88 screenshots**. |
| Remote | `origin/refactor/duy/theme` already points at `3283eee` (pushed by the owner, not by this assistant). |
| Doc corrections | A later docs-only commit (this change). Not pushed. |
| Split into two commits | **Not possible without rewriting a pushed commit.** The intended "feat" / "docs" split was therefore not applied; history was left untouched. |

**Evidence preservation:** `docs/screenshots/` (about 23 MB) is already inside the pushed commit `3283eee`, so it is preserved in Git history but could not be kept out of it. If a lighter repository is wanted later, the owner can decide to (a) accept it, or (b) move the folder to an archive branch or external storage and remove it in a new commit; history would still hold the blobs unless history is rewritten, which needs the owner's explicit approval.

**Unrelated changes:** none identified in `3283eee` beyond the intended list; no `.env`, build output or credentials are tracked (they are ignored). Git still warns about an LF→CRLF conversion on `record_expense_page.dart` (line-ending setting only).

Suggested messages that were *not* used (for reference): `feat(event): implement Golden Journey Workspace and unified expense entry` and `docs(design): finalize P3 UI approval and integration handoff`.

## 10. FE-SEC authentication hardening (accepted, scoped)

**Status:** FE-SEC **completed and independently accepted — PASS (scoped)** (`docs/FE-SEC-INDEPENDENT-REVIEW-REPORT.md`, section 12). Complete frontend/backend end-to-end acceptance is **not** claimed.

- **Backend compatibility checkpoint:** `d4f2b2b8b17278c67c02e9d575343f2757f45409` (`feat/ai-interface`); reference snapshots and provenance in `docs/backend-reference/README.md` (the runtime is temporary and owner-controlled; no current availability is asserted).
- **Final session/credential policy** (`lib/core/services/api_client.dart`): the default production `ApiClient()` is session-managed. It (a) sends only to its configured API origin (scheme, host, effective port) and rejects any other target before any CSRF fetch, cookie or header; (b) never auto-follows redirects on any request, including the CSRF bootstrap (a 3xx surfaces as `API Error [30x]`); (c) imports cookies and the CSRF token only from a successful, valid bootstrap response; (d) never sends the original write if bootstrap fails; (e) never replays any request (one send; a 403 on a CSRF-handled write clears token/cookies and is returned); (f) discards responses from an older authentication generation; (g) shares one CSRF fetch per generation; (h) keeps native session cookies in memory only; web keeps browser-managed cookies and sends only the CSRF header. Public login/register always carry CSRF and no Bearer; Bearer-authenticated writes (including financial) are not bootstrapped or replayed. Injected HTTP clients keep legacy behaviour unless `manageSession: true`. `API_BASE_URL` (`--dart-define`) overrides the base URL.
- **Final focused evidence (FE-SEC-03.1 snapshot):** 48/48 (`api_client_session_test` 43, `api_client_unauthorized_test` 2, `auth_persistence_test` 3), `flutter analyze` clean, direct exit status 0, execution-time source hashes verified by the reviewer: `docs/evidence/FE-SEC/fe-sec-03.1/`.
- **Historical, earlier-snapshot results (not re-run on the final source):** native Dart live probe 4/4 and Chrome client-layer probe 8/8 against the Java backend runtime (2026-12-01); recovered evidence and its limits in `docs/evidence/FE-SEC/README.md`. Reports: `docs/FE_SEC_01_IMPLEMENTATION_REPORT.md`, `docs/FE-SEC-02-INTEGRATION-REPORT.md`, `docs/FE-SEC-03-REMEDIATION-REPORT.md`.
- **Deferred / not verified:** live rerun of the final source (Java backend, native, browser); Windows desktop runtime (no Visual Studio toolchain here), Android and iOS; login/register UI forms; natural 15-minute session expiry; concurrent bootstrap against the real backend; a valid financial mutation and a live business 403; TLS/secure/cross-site cookies and the `release` profile; full native cookie-jar semantics (Expires, path/domain/Secure); the Flutter full suite and its three pre-existing unrelated failures (date-dependence hypothesis unconfirmed). Standalone GroupBudget (GB-06) and P3-FINAL-07 are not started.

## 11. FDI-02 account isolation (T01, T01.1) and API-only runtime (FDI-CLEAN-01): accepted

**Status (2026-12-01):** independently accepted, scoped. Reviews: `docs/FDI-02-T01-INDEPENDENT-REVIEW-REPORT.md` (final section) and `docs/FDI-CLEAN-01-INDEPENDENT-REVIEW-REPORT.md`. Evidence: `docs/evidence/FDI/{T01,T01.1,CLEAN-01}/`; accepted run 295/295 affected tests, 45 matching execution-time hashes, `flutter analyze` clean. FDI-006, FDI-007 and FDI-024 are closed within scope; R1-R5 closed; R1-M resolved by removal of the runtime mock path.

- **API-only runtime:** `main()` runs `BudgetBuddyApp()` with real `Api*` repositories; no mock repositories, `USE_MOCK`, demo login or seeded business data in `lib/`. Fakes live in `test/support/`.
- **Account lifecycle:** revision-fenced `ApiAuthRepo` with ordered token storage, logout barrier (actor hidden, financial controllers closed), submitted-action state and ordered Buddy persistence for account-scoped state.
- **Unchanged and still deferred:** FE-SEC transport; live backend/browser verification; the 3 pre-existing baseline test failures (date dependence unconfirmed); FDI findings outside T01 (T02-T22).

## 12. FDI Batch 02 (exact financial input and response boundaries): accepted, scoped

Independently accepted (PASS scoped, 2026-12-01): `docs/FDI-BATCH-02-INDEPENDENT-REVIEW-REPORT.md` (final R.4), reports `docs/FDI-BATCH-02*.md`, evidence `docs/evidence/FDI/BATCH-02*/`. Final focused run 173 passed; earlier 447 native tests and 24 compiled-Web checks reused for unaffected behavior.

- **Input:** `VndAmount` validates the original text (plain digits, 0..9007199254740991, endpoint-specific zero/null); lossy digit filters removed from money fields; repository submission guards send zero requests for invalid amounts.
- **Responses:** `ApiFields` strict readers; `ApiClient` opt-in `financial` mode (via `FinancialApi`) with `ExactJson` keeping non-exact numeric tokens; 204 is the only absence; unknown write outcomes (`ApiDataException.writeOutcomeUnknown`) with repeat guards; field-specific dates; nullable UTC audit timestamps never sent or invented; event identity and limits validated before further mutations.
- **Limitations:** other endpoints keep the ordinary decoder; no live-backend or full-app browser verification; T03/T04/T05/T07 pending.

## 13. FRONTEND-FINAL-DELIVERY (P1-P5): offline MVP implementation complete (local checkpoint, NOT accepted)

**Status (2026-12-01):** offline implementation checkpoint only. It is neither independent acceptance nor release acceptance. Full detail: `docs/FRONTEND_FINAL_IMPLEMENTATION_REPORT.md`; evidence `docs/evidence/FDI/FINAL/`.

- **Results (final source, executed in one run):** native 660 passed, 2 documented baseline failures (`persistent_header_test` "Personal Finance", `unit_test` "GetDashboardSummary ... demo user"; both fail identically at HEAD `6571d3b` in a clean worktree); compiled Web 17/17 (no foreign requests, no page errors); `flutter analyze` no issues; 79 execution-time hashes rechecked, 0 mismatches.
- **Final FDI dispositions:** the 32-row matrix is in the report, section 5. FDI-010 is a partial MVP subset.
- **Live integration: NOT RUN** (needs a separately authorized isolated runtime). **Release readiness: NOT CLAIMED.** No browser run of the full app; layout checked by widget tests only.
- **Deferred MVP features:** offsets, templates, SAVE_PLAN (disabled), bank link/sync (unavailable), standalone GroupBudget UI, historical income, image attachment storage, synced savings, Event description.
- **Known limitations:**
  - A transfer or payment whose recovery is repeatedly rejected cannot be dismissed (owner decision).
  - Unknown-outcome acknowledgement methods exist on the transaction, wallet and Event controllers, but no screen calls them yet. The barrier therefore stays armed until sign-out; this is safe but not convenient. Acknowledgement only permits a NEW, separately reviewed submission and never proves non-execution.
  - Event category limits are sent as one PUT/DELETE per category. A timeout is shown as "rejected or outcome unknown" and only the failed items are re-sent on request; the retry targets an absolute per-category value or a delete, so it cannot double-apply, but a repeated DELETE may answer 404.
  - Event Details reloads only when opened after an edit from Activity; `AiExpenseSheet` is unreachable and would save without AI provenance if re-enabled.
- **Next:** P3-INT-01 (live integration) once a runtime is authorized.
