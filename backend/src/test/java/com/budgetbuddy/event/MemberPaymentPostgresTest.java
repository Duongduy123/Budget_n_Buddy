package com.budgetbuddy.event;

import com.budgetbuddy.auth.*;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.payment.*;
import com.budgetbuddy.transaction.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.boot.test.mock.mockito.SpyBean;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {
    "spring.datasource.url=${BB_TEST_DB_URL:jdbc:postgresql://localhost:55432/bb_test}",
    "spring.datasource.username=${BB_TEST_DB_USER:bb_test}",
    "spring.datasource.password=${BB_TEST_DB_PASSWORD:bb_local_acceptance}",
    "budgetbuddy.alert-worker.scheduler-enabled=false", "budgetbuddy.push.worker-enabled=false",
    "budgetbuddy.push.transport-mode=simulated", "budgetbuddy.ai.mode=simulated"
})
@ActiveProfiles("postgres")
class MemberPaymentPostgresTest {
    @Autowired UserRepository users;
    @Autowired CategoryRepository categories;
    @Autowired TripService events;
    @Autowired TransactionService expenses;
    @Autowired DebtQueryService debts;
    @Autowired MemberPaymentService payments;
    @SpyBean JdbcTemplate jdbc;
    @Autowired com.budgetbuddy.notification.NotificationRepository notificationRepository;
    @Autowired com.budgetbuddy.push.PushDeliveryWorkerService pushWorker;
    @Autowired DebtOffsetService offsets;
    @Autowired com.budgetbuddy.wallet.WalletService walletService;
    @Autowired AuthService auth;
    @SpyBean FinancialMutationGuard mutationGuard;
    @Autowired org.springframework.transaction.PlatformTransactionManager transactionManager;
    private record Fixture(int sender, int recipient, int source, int target, int debt) {}

    @Test void expenseCommitBeforeClosurePreservesItsFinalWalletState() throws Exception {
        for(boolean deleting:List.of(false,true)) {
            int actor=user(), source=wallet(actor,100000);
            var expense=new TransactionEntity(actor,categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId(),20000L,LocalDateTime.now(),"Mutation first","MANUAL",null);
            expense.setWalletId(source); int id=expenses.createTransaction(expense).getId();
            var changed=new CountDownLatch(1); var finish=new CountDownLatch(1); var closing=new CountDownLatch(1);
            org.mockito.Mockito.doAnswer(call->{ closing.countDown(); return call.callRealMethod(); })
                .when(org.springframework.test.util.AopTestUtils.<FinancialMutationGuard>getUltimateTargetObject(mutationGuard)).forAccountClosure(actor);
            var executor=Executors.newFixedThreadPool(2);
            try {
                var mutation=executor.submit(()->new org.springframework.transaction.support.TransactionTemplate(transactionManager).execute(status->{
                    if(deleting) expenses.deleteTransaction(id,actor);
                    else { var update=new TransactionEntity(); update.setAmount(30000L); expenses.updateTransaction(id,update,actor); }
                    changed.countDown();
                    try { if(!finish.await(10,TimeUnit.SECONDS)) throw new AssertionError("Mutation not released"); }
                    catch(InterruptedException e) { Thread.currentThread().interrupt(); throw new RuntimeException(e); }
                    return null;
                }));
                assertTrue(changed.await(10,TimeUnit.SECONDS));
                var closure=executor.submit(()->auth.deleteUser(actor));
                assertTrue(closing.await(10,TimeUnit.SECONDS)); finish.countDown();
                mutation.get(10,TimeUnit.SECONDS); closure.get(10,TimeUnit.SECONDS);
                assertEquals(deleting?100000:70000,balance(source));
                assertNotNull(jdbc.queryForObject("SELECT deleted_at FROM users WHERE id=?",java.sql.Timestamp.class,actor));
                assertEquals(deleting?1:0,jdbc.queryForObject("SELECT count(*) FROM transactions WHERE id=? AND deleted_at IS NOT NULL",Integer.class,id));
                assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE user_id=?",Integer.class,actor));
            } finally { finish.countDown(); executor.shutdownNow(); }
        }
    }

    @Test void accountClosureBeforeExpenseLockRejectsPendingUpdateAndDelete() throws Exception {
        for (boolean deleting : List.of(false,true)) {
            int actor=user(), source=wallet(actor,100000);
            var expense=new TransactionEntity(actor,categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId(),20000L,LocalDateTime.now(),"Close race","MANUAL",null);
            expense.setWalletId(source);
            int id=expenses.createTransaction(expense).getId();
            var entered=new CountDownLatch(1); var resume=new CountDownLatch(1);
            org.mockito.Mockito.doAnswer(call -> {
                entered.countDown();
                if(!resume.await(10,TimeUnit.SECONDS)) throw new AssertionError("Closure did not finish");
                return call.callRealMethod();
            }).when(org.springframework.test.util.AopTestUtils.<FinancialMutationGuard>getUltimateTargetObject(mutationGuard)).forExpenseActor(id,null,actor);
            var executor=Executors.newSingleThreadExecutor();
            try {
                var result=executor.submit(() -> {
                    try {
                        if(deleting) expenses.deleteTransaction(id,actor);
                        else { var update=new TransactionEntity(); update.setAmount(30000L); expenses.updateTransaction(id,update,actor); }
                        return null;
                    } catch(SecurityException expected) { return expected; }
                });
                assertTrue(entered.await(10,TimeUnit.SECONDS));
                auth.deleteUser(actor); resume.countDown();
                assertNotNull(result.get(10,TimeUnit.SECONDS));
                assertEquals(80000,balance(source));
                assertEquals(20000,expenses.getTransactionById(id).orElseThrow().getAmount());
                assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM transactions WHERE id=? AND deleted_at IS NOT NULL",Integer.class,id));
            } finally { resume.countDown(); executor.shutdownNow(); }
        }
    }

    @Test void ownDebtListRemainsAvailableAfterDepartureWithoutLeakingOthersDebts() {
        Fixture f=fixture(); int event=debts.get(f.debt).eventId();
        events.leaveTrip(event,f.sender);
        int newcomer=user(); events.addMember(event,f.recipient,newcomer);
        var expense=new TransactionEntity(f.recipient,categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId(),80000L,LocalDateTime.now(),"Other debt","MANUAL",event);
        expense.setParticipantUserIds(List.of(f.recipient,newcomer)); expense.setSplitMode("EQUAL"); expenses.createTransaction(expense);
        assertEquals(List.of(f.debt),debts.listForActor(f.sender).stream().map(DebtBalance::id).toList());
        assertTrue(debts.listForActor(user()).isEmpty());
        payments.pay(f.sender,f.debt,request(f,100000,"departed-pay",true));
        assertEquals(0,debts.listForActor(f.sender).get(0).remainingAmount());
    }
    private int user() { return users.saveAndFlush(new UserEntity("Payment fixture", UUID.randomUUID()+"@test.invalid", "unused")).getId(); }
    private Fixture fixture() {
        int sender=user(), recipient=user();
        int source=wallet(sender,200000), target=wallet(recipient,300000);
        int event=events.createTrip(recipient,"Payment fixture",LocalDate.now(),LocalDate.now(),null).getId();
        events.addMember(event,recipient,sender);
        int category=categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId();
        var expense=new TransactionEntity(recipient,category,200000L,LocalDateTime.now(),"Fixture","MANUAL",event);
        expense.setParticipantUserIds(List.of(sender,recipient)); expense.setSplitMode("EQUAL");
        expenses.createTransaction(expense);
        return new Fixture(sender,recipient,source,target,debts.listForEvent(event).get(0).id());
    }
    private int wallet(int user,long balance) {
        return jdbc.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'Cash',?,true) RETURNING id",Integer.class,user,balance);
    }
    private MemberPaymentService.PaymentRequest request(Fixture f,long amount,String key,boolean debt) {
        return new MemberPaymentService.PaymentRequest(f.recipient,f.source,f.target,amount,key,debt?debts.get(f.debt).version():null,routing(f,debt));
    }
    private String routing(Fixture f, boolean debt) {
        return debt ? payments.debtDestination(f.debt,f.sender).routingVersion()
                : payments.findRecipient(users.findById(f.recipient).orElseThrow().getEmail(),f.sender).routingVersion();
    }
    private long balance(int wallet) { return jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wallet); }
    private long notifications(int payment) { return jdbc.queryForObject("SELECT count(*) FROM notifications WHERE payment_id=?",Long.class,payment); }
    private int reciprocalExpense(Fixture f,long amount) {
        int event=debts.get(f.debt).eventId();
        int category=categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId();
        var expense=new TransactionEntity(f.sender,category,Math.multiplyExact(amount,2),LocalDateTime.now(),"Reciprocal","MANUAL",event);
        expense.setSplitMode("EQUAL"); expense.setParticipantUserIds(List.of(f.sender,f.recipient));
        return expenses.createTransaction(expense).getId();
    }

    @Test void directTransferIsAtomicIdempotentAndDoesNotSettleDebt() {
        Fixture f=fixture(); var request=request(f,40000,"direct-1",false);
        var receipt=payments.pay(f.sender,null,request);
        assertEquals(160000,balance(f.source)); assertEquals(340000,balance(f.target));
        assertEquals(2,notifications(receipt.id())); assertEquals(100000,debts.get(f.debt).remainingAmount());
        assertEquals(receipt,payments.pay(f.sender,null,request));
        assertEquals(receipt,payments.byKey("direct-1",f.sender));
        assertEquals(160000,balance(f.source)); assertEquals(2,notifications(receipt.id()));
        assertThrows(IllegalStateException.class,()->payments.pay(f.sender,null,request(f,50000,"direct-1",false)));
        assertThrows(NoSuchElementException.class,()->payments.receipt(receipt.id(),user()));
    }

    @Test void debtCanBePaidInThreeInstallmentsWithLastPaymentClearingRemainder() {
        Fixture f=fixture();
        payments.pay(f.sender,f.debt,request(f,40000,"first",true));
        int expenseId = debts.get(f.debt).transactionId();
        assertThrows(IllegalStateException.class, () -> expenses.deleteTransaction(expenseId));
        assertThrows(IllegalStateException.class, () -> events.detachTransaction(debts.get(f.debt).eventId(), expenseId, f.recipient));
        payments.pay(f.sender,f.debt,request(f,30000,"second",true));
        assertThrows(IllegalStateException.class,()->payments.pay(f.sender,f.debt,request(f,20000,"bad-third",true)));
        assertEquals(2,debts.get(f.debt).paymentCount()); assertEquals(30000,debts.get(f.debt).remainingAmount());
        payments.pay(f.sender,f.debt,request(f,30000,"third",true));
        assertEquals("SETTLED",debts.get(f.debt).status()); assertEquals(3,payments.history(f.debt,f.recipient).size());
        assertEquals(100000,balance(f.source)); assertEquals(400000,balance(f.target));
        assertThrows(IllegalStateException.class,()->payments.pay(f.sender,f.debt,request(f,1,"fourth",true)));
    }

    @Test void invalidSourceFundsAndStaleDestinationOrVersionHaveNoSideEffects() {
        Fixture f=fixture();
        assertThrows(IllegalStateException.class,()->payments.pay(f.sender,null,request(f,200001,"insufficient",false)));
        var wrongSource=new MemberPaymentService.PaymentRequest(f.recipient,f.target,f.target,100L,"foreign",null,routing(f,false));
        assertThrows(SecurityException.class,()->payments.pay(f.sender,null,wrongSource));
        var old=request(f,100,"stale",true);
        int replacement=jdbc.queryForObject("INSERT INTO wallets(user_id,name,balance) VALUES (?,'New',0) RETURNING id",Integer.class,f.recipient);
        payments.setReceivingWallet(f.debt,f.recipient,replacement,0);
        assertThrows(IllegalStateException.class,()->payments.pay(f.sender,f.debt,old));
        assertEquals(200000,balance(f.source)); assertEquals(300000,balance(f.target)); assertEquals(0,debts.get(f.debt).paymentCount());
        assertThrows(SecurityException.class,()->payments.setReceivingWallet(f.debt,f.sender,f.source,1));
    }

    @Test void notificationDatabaseFailureRollsBackBothWalletsReceiptAndDebt() {
        Fixture f=fixture();
        String name="fail_notification_"+UUID.randomUUID().toString().replace("-","");
        jdbc.execute("CREATE FUNCTION "+name+"() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.user_id="+f.sender+" THEN RAISE EXCEPTION 'synthetic notification failure'; END IF; RETURN NEW; END $$");
        jdbc.execute("CREATE TRIGGER "+name+" BEFORE INSERT ON notifications FOR EACH ROW EXECUTE FUNCTION "+name+"()");
        try {
            assertThrows(org.springframework.dao.DataAccessException.class,()->payments.pay(f.sender,f.debt,request(f,40000,"rollback",true)));
            assertEquals(200000,balance(f.source)); assertEquals(300000,balance(f.target));
            assertEquals(100000,debts.get(f.debt).remainingAmount());
            assertThrows(NoSuchElementException.class,()->payments.byKey("rollback",f.sender));
        } finally { jdbc.execute("DROP TRIGGER "+name+" ON notifications"); jdbc.execute("DROP FUNCTION "+name+"()"); }
        var retry=request(f,40000,"rollback",true);
        var receipt=payments.pay(f.sender,f.debt,retry);
        assertEquals(receipt,payments.pay(f.sender,f.debt,retry));
        assertEquals(160000,balance(f.source)); assertEquals(340000,balance(f.target));
        assertEquals(1,debts.get(f.debt).paymentCount()); assertEquals(2,notifications(receipt.id()));
    }

    @Test void concurrentDuplicateRequestsDebitExactlyOnce() throws Exception {
        Fixture f=fixture(); var request=request(f,40000,"concurrent",true);
        var start=new CountDownLatch(1); var executor=Executors.newFixedThreadPool(2);
        try {
            Callable<MemberPaymentService.Receipt> task=()->{ start.await(); return payments.pay(f.sender,f.debt,request); };
            var first=executor.submit(task); var second=executor.submit(task); start.countDown();
            assertEquals(first.get(10,TimeUnit.SECONDS),second.get(10,TimeUnit.SECONDS));
            assertEquals(160000,balance(f.source)); assertEquals(340000,balance(f.target));
            assertEquals(1,debts.get(f.debt).paymentCount());
        } finally { executor.shutdownNow(); }
    }

    @Test void concurrentDifferentRequestsCannotOverpayTheSameDebt() throws Exception {
        Fixture f=fixture();
        var firstRequest=request(f,100000,"finish-1",true);
        var secondRequest=request(f,100000,"finish-2",true);
        var start=new CountDownLatch(1); var executor=Executors.newFixedThreadPool(2);
        try {
            var first=executor.submit(()->{ start.await(); try { payments.pay(f.sender,f.debt,firstRequest); return 1; } catch (IllegalStateException e) { assertEquals("Debt changed; reload before paying",e.getMessage()); return 0; } });
            var second=executor.submit(()->{ start.await(); try { payments.pay(f.sender,f.debt,secondRequest); return 1; } catch (IllegalStateException e) { assertEquals("Debt changed; reload before paying",e.getMessage()); return 0; } });
            start.countDown();
            assertEquals(1,first.get(10,TimeUnit.SECONDS)+second.get(10,TimeUnit.SECONDS));
            assertEquals(1,debts.get(f.debt).paymentCount()); assertEquals(0,debts.get(f.debt).remainingAmount());
            assertEquals(100000,balance(f.source)); assertEquals(400000,balance(f.target));
            assertEquals(2,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE payment_id IN (SELECT id FROM member_payments WHERE debt_split_id=?)",Integer.class,f.debt));
        } finally { executor.shutdownNow(); }
    }

    @Test void opposingTransfersUseTheSameLockOrder() throws Exception {
        Fixture f=fixture(); var start=new CountDownLatch(1); var executor=Executors.newFixedThreadPool(2);
        var outgoing=request(f,40000,"outgoing",false);
        var incoming=new MemberPaymentService.PaymentRequest(f.sender,f.target,f.source,40000L,"incoming",null,payments.findRecipient(users.findById(f.sender).orElseThrow().getEmail(),f.recipient).routingVersion());
        try {
            var first=executor.submit(()->{ start.await(); return payments.pay(f.sender,null,outgoing); });
            var second=executor.submit(()->{ start.await(); return payments.pay(f.recipient,null,incoming); });
            start.countDown(); first.get(10,TimeUnit.SECONDS); second.get(10,TimeUnit.SECONDS);
            assertEquals(200000,balance(f.source)); assertEquals(300000,balance(f.target));
        } finally { executor.shutdownNow(); }
    }

    @Test void financialNotificationWithoutAlertStateWorksWithExistingFencedWorker() {
        Fixture f=fixture(); var receipt=payments.pay(f.sender,null,request(f,40000,"push-compatible",false));
        int id=jdbc.queryForObject("SELECT id FROM notifications WHERE payment_id=? AND user_id=?",Integer.class,receipt.id(),f.sender);
        jdbc.update("UPDATE notifications SET attempt_count=1,processing_lease_until=(clock_timestamp() AT TIME ZONE 'UTC')+interval '30 seconds' WHERE id=?",id);
        var notification=notificationRepository.findById(id).orElseThrow();
        assertNull(notification.getAlertStateId()); assertEquals(receipt.id(),notification.getPaymentId());
        assertTrue(pushWorker.processSingleNotification(new com.budgetbuddy.push.ClaimedNotification(id,f.sender,1,notification.getProcessingLeaseUntil())));
        assertEquals("NO_ACTIVE_SUBSCRIPTIONS",jdbc.queryForObject("SELECT last_error FROM notifications WHERE id=?",String.class,id));
        assertEquals(160000,balance(f.source)); assertEquals(340000,balance(f.target));
    }

    @Test void bilateralOffsetRequiresConsentAndOnlyReducesObligations() {
        Fixture f=fixture(); reciprocalExpense(f,40000);
        payments.pay(f.sender,f.debt,request(f,40000,"partial-before-offset",true));
        int event=debts.get(f.debt).eventId();
        var proposal=offsets.propose(event,f.sender,f.recipient,"offset-1",offsets.preview(event,f.sender,f.recipient));
        assertEquals(40000,proposal.amount()); assertEquals("PENDING",proposal.status());
        assertEquals(60000,debts.get(f.debt).remainingAmount());
        assertEquals(proposal,offsets.propose(event,f.sender,f.recipient,"offset-1",offsets.preview(event,f.sender,f.recipient)));
        assertThrows(SecurityException.class,()->offsets.resolve(proposal.id(),f.sender,"accept"));
        assertThrows(NoSuchElementException.class,()->offsets.resolve(proposal.id(),user(),"accept"));
        var applied=offsets.resolve(proposal.id(),f.recipient,"accept");
        assertEquals("APPLIED",applied.status());
        assertEquals(applied,offsets.resolve(proposal.id(),f.recipient,"accept"));
        assertEquals(20000,debts.get(f.debt).remainingAmount()); assertEquals(40000,debts.get(f.debt).offsetAmount());
        assertEquals(1,debts.get(f.debt).paymentCount());
        assertEquals(160000,balance(f.source)); assertEquals(340000,balance(f.target));
        assertEquals(1,debts.listForEvent(event).stream().filter(d->d.remainingAmount()>0).count());
    }

    @Test void paidDebtInvalidatesAnEarlierOffsetProposal() {
        Fixture f=fixture(); reciprocalExpense(f,40000);
        var proposal=offsets.propose(debts.get(f.debt).eventId(),f.sender,f.recipient,"stale-payment",offsets.preview(debts.get(f.debt).eventId(),f.sender,f.recipient));
        payments.pay(f.sender,f.debt,request(f,10000,"after-proposal",true));
        assertEquals("STALE",offsets.resolve(proposal.id(),f.recipient,"accept").status());
        assertEquals(0,debts.get(f.debt).offsetAmount()); assertEquals(90000,debts.get(f.debt).remainingAmount());
    }

    @Test void editingAnUnpaidExpensePreservesProposalHistoryAndMakesItStale() {
        Fixture f=fixture(); reciprocalExpense(f,40000);
        var proposal=offsets.propose(debts.get(f.debt).eventId(),f.sender,f.recipient,"stale-edit",offsets.preview(debts.get(f.debt).eventId(),f.sender,f.recipient));
        int expense=debts.get(f.debt).transactionId();
        var update=new TransactionEntity(); update.setAmount(180000L); update.setSplitMode("EQUAL");
        expenses.updateTransaction(expense,update);
        assertEquals("STALE",offsets.resolve(proposal.id(),f.recipient,"accept").status());
        assertEquals(proposal.allocations(),offsets.get(proposal.id(),f.sender).allocations());
        assertThrows(NoSuchElementException.class,()->debts.get(f.debt));
        assertEquals(200000,balance(f.source)); assertEquals(300000,balance(f.target));
    }

    @Test void departedMemberOnlyReadsOwnDebtAndReceipts() {
        Fixture f=fixture();
        var receipt=payments.pay(f.sender,f.debt,request(f,100000,"leave-paid",true));
        int event=debts.get(f.debt).eventId();
        events.leaveTrip(event,f.sender);
        int newcomer=user(); events.addMember(event,f.recipient,newcomer);
        var expense=new TransactionEntity(f.recipient,categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId(),100000L,LocalDateTime.now(),"After departure","MANUAL",event);
        expense.setSplitMode("EQUAL"); expense.setParticipantUserIds(List.of(f.recipient,newcomer));
        expenses.createTransaction(expense);
        assertEquals(2,debts.listForMember(event,f.recipient).size());
        assertEquals(List.of(f.debt),debts.listForMember(event,f.sender).stream().map(DebtBalance::id).toList());
        assertEquals(receipt,payments.history(f.debt,f.sender).get(0));
    }

    @Test void departureAndNewDebtBetweenAuthorizationAndReadDoNotLeakDebt() throws Exception {
        Fixture f = fixture();
        var receipt = payments.pay(f.sender, f.debt, request(f, 100000, "departure-race", true));
        int event = debts.get(f.debt).eventId();
        int otherMember = user();
        events.addMember(event, f.recipient, otherMember);
        CountDownLatch beforeDebtRead = new CountDownLatch(1);
        CountDownLatch continueDebtRead = new CountDownLatch(1);
        var executor = Executors.newSingleThreadExecutor();
        var readerThread = new java.util.concurrent.atomic.AtomicReference<Thread>();
        org.mockito.stubbing.Answer<Object> pauseDebtRead = invocation -> {
            if (Thread.currentThread() == readerThread.get()
                    && invocation.<String>getArgument(0).contains("FROM group_debt_balances")) {
                beforeDebtRead.countDown();
                if (!continueDebtRead.await(10, TimeUnit.SECONDS)) {
                    throw new AssertionError("Timed out waiting for departure and new expense to commit");
                }
            }
            return invocation.callRealMethod();
        };
        org.mockito.Mockito.doAnswer(pauseDebtRead).when(jdbc).query(org.mockito.ArgumentMatchers.anyString(),
                org.mockito.ArgumentMatchers.<RowMapper<DebtBalance>>any(),
                org.mockito.ArgumentMatchers.anyInt());
        org.mockito.Mockito.doAnswer(pauseDebtRead).when(jdbc).query(org.mockito.ArgumentMatchers.anyString(),
                org.mockito.ArgumentMatchers.<RowMapper<DebtBalance>>any(),
                org.mockito.ArgumentMatchers.anyInt(), org.mockito.ArgumentMatchers.anyInt(),
                org.mockito.ArgumentMatchers.anyInt(), org.mockito.ArgumentMatchers.anyInt());
        try {
            var pendingRead = executor.submit(() -> {
                readerThread.set(Thread.currentThread());
                return debts.listForMember(event, f.sender);
            });
            assertTrue(beforeDebtRead.await(10, TimeUnit.SECONDS), "Reader did not reach the debt query");
            // Both service calls commit before the paused reader resumes.
            events.leaveTrip(event, f.sender);
            var expense = new TransactionEntity(f.recipient,
                    categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId(),
                    400000L, LocalDateTime.now(), "After concurrent departure", "MANUAL", event);
            expense.setSplitMode("EQUAL");
            expense.setParticipantUserIds(List.of(f.recipient, otherMember));
            expenses.createTransaction(expense);
            continueDebtRead.countDown();

            assertEquals(List.of(f.debt), pendingRead.get(10, TimeUnit.SECONDS).stream()
                    .map(DebtBalance::id).toList());
            assertEquals(2, debts.listForMember(event, f.recipient).size());
            assertEquals(receipt, payments.history(f.debt, f.sender).get(0));
            assertThrows(SecurityException.class, () -> debts.listForMember(event, user()));
        } finally {
            continueDebtRead.countDown();
            executor.shutdownNow();
        }
    }

    @Test void unchangedOffsetTotalWithChangedAllocationsRequiresNewConsent() {
        Fixture f=fixture(); reciprocalExpense(f,40000);
        int event=debts.get(f.debt).eventId();
        var preview=offsets.preview(event,f.sender,f.recipient);
        int expense=debts.get(f.debt).transactionId();
        var update=new TransactionEntity(); update.setSplitMode("EQUAL");
        expenses.updateTransaction(expense,update);
        assertEquals(preview.amount(),offsets.preview(event,f.sender,f.recipient).amount());
        assertThrows(IllegalStateException.class,()->offsets.propose(event,f.sender,f.recipient,"old-consent",preview));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM debt_offset_proposals WHERE trip_id=?",Integer.class,event));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE user_id IN (?,?)",Integer.class,f.sender,f.recipient));
    }

    @Test void changedOffsetAmountRequiresNewConsentWithoutCreatingAnything() {
        Fixture f=fixture();
        int reciprocal=reciprocalExpense(f,40000);
        int event=debts.get(f.debt).eventId();
        var preview=offsets.preview(event,f.sender,f.recipient);
        var update=new TransactionEntity(); update.setAmount(60000L); update.setSplitMode("EQUAL");
        expenses.updateTransaction(reciprocal,update);
        assertEquals(30000,offsets.preview(event,f.sender,f.recipient).amount());
        assertThrows(IllegalStateException.class,()->offsets.propose(event,f.sender,f.recipient,"changed-total",preview));
        assertTrue(offsets.list(event,f.sender).isEmpty());
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE user_id IN (?,?)",Integer.class,f.sender,f.recipient));
    }

    @Test void routingChangesInvalidateOldPaymentsButPreserveOffsetConsent() {
        Fixture f=fixture(); reciprocalExpense(f,40000);
        int replacement=jdbc.queryForObject("INSERT INTO wallets(user_id,name,balance) VALUES (?,'Other',0) RETURNING id",Integer.class,f.recipient);
        int event=debts.get(f.debt).eventId();
        var proposal=offsets.propose(event,f.sender,f.recipient,"route-offset",offsets.preview(event,f.sender,f.recipient));
        var old=request(f,10000,"old-route",true);
        long userRoute=jdbc.queryForObject("SELECT receiving_route_version FROM users WHERE id=?",Long.class,f.recipient);
        payments.setReceivingWallet(f.debt,f.recipient,replacement,0);
        payments.setReceivingWallet(f.debt,f.recipient,f.target,0);
        assertEquals(userRoute,jdbc.queryForObject("SELECT receiving_route_version FROM users WHERE id=?",Long.class,f.recipient));
        assertEquals(0,debts.get(f.debt).version());
        assertThrows(IllegalStateException.class,()->payments.pay(f.sender,f.debt,old));
        assertEquals("APPLIED",offsets.resolve(proposal.id(),f.recipient,"accept").status());
        var direct=request(f,10000,"old-direct-route",false);
        var selection=new com.budgetbuddy.wallet.dto.UpdateWalletRequest(); selection.setDefaultWallet(true);
        walletService.updateWallet(f.recipient,replacement,selection);
        walletService.updateWallet(f.recipient,f.target,selection);
        assertThrows(IllegalStateException.class,()->payments.pay(f.sender,null,direct));
        assertEquals(200000,balance(f.source)); assertEquals(300000,balance(f.target));
    }

    @Test void rejectAndCancelEnforceRolesAndAreIdempotent() {
        Fixture f=fixture(); reciprocalExpense(f,40000); int event=debts.get(f.debt).eventId();
        var preview=offsets.preview(event,f.sender,f.recipient);
        var rejected=offsets.propose(event,f.sender,f.recipient,"reject",preview);
        assertThrows(SecurityException.class,()->offsets.resolve(rejected.id(),f.sender,"reject"));
        assertEquals("REJECTED",offsets.resolve(rejected.id(),f.recipient,"reject").status());
        assertEquals("REJECTED",offsets.resolve(rejected.id(),f.recipient,"reject").status());
        var cancelled=offsets.propose(event,f.sender,f.recipient,"cancel",preview);
        assertThrows(SecurityException.class,()->offsets.resolve(cancelled.id(),f.recipient,"cancel"));
        assertEquals("CANCELLED",offsets.resolve(cancelled.id(),f.sender,"cancel").status());
        assertEquals("CANCELLED",offsets.resolve(cancelled.id(),f.sender,"cancel").status());
        assertEquals(100000,debts.get(f.debt).remainingAmount());
    }

    @Test void simultaneousPaymentAndOffsetCommitAConsistentOutcome() throws Exception {
        Fixture f=fixture(); reciprocalExpense(f,40000); int event=debts.get(f.debt).eventId();
        var proposal=offsets.propose(event,f.sender,f.recipient,"race",offsets.preview(event,f.sender,f.recipient));
        var payment=request(f,20000,"race-payment",true);
        var start=new CountDownLatch(1); var executor=Executors.newFixedThreadPool(2);
        try {
            var paid=executor.submit(()->{start.await(); try {return payments.pay(f.sender,f.debt,payment);} catch(IllegalStateException e){assertEquals("Debt changed; reload before paying",e.getMessage()); return null;}});
            var offset=executor.submit(()->{start.await();return offsets.resolve(proposal.id(),f.recipient,"accept");});
            start.countDown(); var receipt=paid.get(10,TimeUnit.SECONDS); var resolved=offset.get(10,TimeUnit.SECONDS);
            long moved=receipt==null?0:20000;
            long netted=resolved.status().equals("APPLIED")?40000:0;
            assertTrue((moved==20000 && resolved.status().equals("STALE")) || (moved==0 && netted==40000));
            assertEquals(200000-moved,balance(f.source)); assertEquals(300000+moved,balance(f.target));
            assertEquals(100000-moved-netted,debts.get(f.debt).remainingAmount());
            assertEquals(40000-netted,debts.listForEvent(event).stream().filter(d->d.debtorUserId()==f.recipient).findFirst().orElseThrow().remainingAmount());
            assertEquals(moved==0?0:1,debts.get(f.debt).paymentCount());
            assertEquals(3,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE offset_proposal_id=?",Integer.class,proposal.id()));
            assertEquals(receipt==null?0:2,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE payment_id IN (SELECT id FROM member_payments WHERE sender_user_id=? AND request_key='race-payment')",Integer.class,f.sender));
        } finally {executor.shutdownNow();}
    }

    @Test void closingAccountRequiresSettlementAndPreservesHistoryAndBalance() {
        Fixture f=fixture();
        assertThrows(IllegalStateException.class,()->auth.deleteUser(f.sender));
        var receipt=payments.pay(f.sender,f.debt,request(f,100000,"close-account",true));
        auth.registerToken("close-fixture-token",f.sender);
        auth.deleteUser(f.sender);
        assertTrue(auth.getUserById(f.sender).isEmpty());
        assertNull(auth.getUserIdByToken("close-fixture-token"));
        assertThrows(SecurityException.class,()->auth.updateUser(f.sender,new com.budgetbuddy.auth.dto.UpdateUserRequest()));
        assertThrows(SecurityException.class,()->auth.changePassword(f.sender,new com.budgetbuddy.auth.dto.ChangePasswordRequest()));
        assertNotNull(jdbc.queryForObject("SELECT deleted_at FROM users WHERE id=?",java.sql.Timestamp.class,f.sender));
        assertEquals(100000,balance(f.source));
        assertEquals(receipt,payments.receipt(receipt.id(),f.recipient));
        assertEquals(0,debts.get(f.debt).remainingAmount());
        assertThrows(SecurityException.class,()->payments.pay(f.sender,null,request(f,1,"closed-transfer",false)));
    }

    @Test void onlyGroupOwnerCanSoftDeleteUnpaidExpenseAndRetainAuditRow() {
        Fixture f=fixture();
        int expense=debts.get(f.debt).transactionId();
        assertThrows(SecurityException.class,()->expenses.deleteTransaction(expense,f.sender));
        expenses.deleteTransaction(expense,f.recipient);
        assertTrue(expenses.getTransactionById(expense).isEmpty());
        assertNotNull(jdbc.queryForObject("SELECT deleted_at FROM transactions WHERE id=?",java.sql.Timestamp.class,expense));
        assertEquals(f.recipient,jdbc.queryForObject("SELECT deleted_by_user_id FROM transactions WHERE id=?",Integer.class,expense));
        assertTrue(debts.listForEvent(debtsEvent(expense)).isEmpty());
    }

    private int debtsEvent(int expense) {
        return jdbc.queryForObject("SELECT trip_id FROM transactions WHERE id=?",Integer.class,expense);
    }

    @Test void walletMetadataCannotOverwriteReceivedMoney() {
        Fixture f=fixture();
        payments.pay(f.sender,null,request(f,40000,"metadata-payment",false));
        var update=new com.budgetbuddy.wallet.dto.UpdateWalletRequest();
        update.setName("Renamed"); update.setBalance(300000L);
        assertThrows(IllegalArgumentException.class,()->walletService.updateWallet(f.recipient,f.target,update));
        assertEquals(340000,balance(f.target));
        update.setBalance(null);
        walletService.updateWallet(f.recipient,f.target,update);
        assertEquals(340000,balance(f.target));
    }

    @Test void settledEventIsArchivedWithoutRemovingDebtsOrReceipts() {
        Fixture f=fixture(); int event=debts.get(f.debt).eventId();
        assertThrows(IllegalStateException.class,()->events.deleteTrip(event,f.recipient));
        var receipt=payments.pay(f.sender,f.debt,request(f,100000,"archive-event",true));
        events.deleteTrip(event,f.recipient);
        assertNotNull(jdbc.queryForObject("SELECT archived_at FROM trips WHERE id=?",java.sql.Timestamp.class,event));
        assertEquals(receipt,payments.history(f.debt,f.sender).get(0));
        assertEquals(0,debts.get(f.debt).remainingAmount());
    }

    @Test void emptyWalletArchivesAndRemainsInDatabase() {
        int user=user(); int wallet=wallet(user,0);
        walletService.deleteWallet(user,wallet);
        assertNotNull(jdbc.queryForObject("SELECT archived_at FROM wallets WHERE id=?",java.sql.Timestamp.class,wallet));
        assertTrue(walletService.listWallets(user).isEmpty());
    }

    @Test void personalExpenseDeletionRefundsExactlyOnceAndDisappearsFromReports() {
        Fixture f=fixture();
        var expense=new TransactionEntity(f.sender,categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId(),20000L,LocalDateTime.now(),"Refund fixture","MANUAL",null);
        expense.setWalletId(f.source);
        int id=expenses.createTransaction(expense).getId();
        assertEquals(180000,balance(f.source));
        assertThrows(SecurityException.class,()->expenses.deleteTransaction(id,f.recipient));
        expenses.deleteTransaction(id,f.sender);
        assertEquals(200000,balance(f.source));
        assertThrows(NoSuchElementException.class,()->expenses.deleteTransaction(id,f.sender));
        assertTrue(expenses.getTransactions(f.sender,null,null).isEmpty());
        assertEquals(200000,balance(f.source));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM financial_data_review WHERE resource_id=? AND issue LIKE 'LEGACY_EXPENSE%'",Integer.class,id));
    }

    @Test void accountClosureStalesPendingProposalAndKeepsBothPartiesNotified() {
        Fixture f=fixture(); reciprocalExpense(f,40000);
        int event=debts.get(f.debt).eventId();
        var proposal=offsets.propose(event,f.sender,f.recipient,"close-pending",offsets.preview(event,f.sender,f.recipient));
        payments.pay(f.sender,f.debt,request(f,100000,"close-forward",true));
        var reverse=debts.listForEvent(event).stream().filter(d->d.debtorUserId()==f.recipient).findFirst().orElseThrow();
        var target=payments.debtDestination(reverse.id(),f.recipient);
        payments.pay(f.recipient,reverse.id(),new MemberPaymentService.PaymentRequest(f.sender,f.target,target.walletId(),40000L,"close-reverse",reverse.version(),target.routingVersion()));
        auth.deleteUser(f.sender);
        assertEquals("STALE",offsets.get(proposal.id(),f.recipient).status());
        assertEquals(3,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE offset_proposal_id=?",Integer.class,proposal.id()));
        assertEquals(1,payments.recentReceipts(f.recipient).stream().filter(r->r.debtId()==f.debt).count());
    }
}
