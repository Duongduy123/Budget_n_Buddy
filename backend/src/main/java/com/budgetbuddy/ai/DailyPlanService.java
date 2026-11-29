package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.DailyItineraryDto;
import com.budgetbuddy.ai.dto.DailyItineraryItemDto;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.payment.FinancialMutationGuard;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.LocalDate;
import java.util.*;

@Service
public class DailyPlanService {
    public enum Mode { CREATE, APPEND, REPLACE }
    public record Receipt(int planId, long version, String mode) {}
    public record Detail(DailyPlanEntity plan, List<DailyPlanItemEntity> items) {}
    private final DailyPlanRepository plans;
    private final DailyPlanItemRepository items;
    private final CategoryRepository categories;
    private final FinancialMutationGuard guard;
    private final JdbcTemplate jdbc;
    private final ObjectMapper mapper = new ObjectMapper();

    public DailyPlanService(DailyPlanRepository plans, DailyPlanItemRepository items,
                            CategoryRepository categories, FinancialMutationGuard guard, JdbcTemplate jdbc) {
        this.plans=plans; this.items=items; this.categories=categories; this.guard=guard; this.jdbc=jdbc;
    }

    @Transactional
    public Receipt savePlan(int user, LocalDate date, Mode mode, Long expectedVersion, String key, DailyItineraryDto proposal) {
        if (date==null || mode==null || key==null || key.isBlank() || key.length()>100)
            throw new IllegalArgumentException("Date, mode and a request key of at most 100 characters are required");
        String fingerprint = fingerprint(date, mode, expectedVersion, proposal);
        guard.forUser(user);
        Optional<Receipt> previous = request(user,key,fingerprint);
        if (previous.isPresent()) return previous.get();
        long incoming = validate(user,proposal);
        var existing = plans.findByUserIdAndPlanDate(user,date);
        if (mode==Mode.CREATE && existing.isPresent())
            throw new PlanConflictException("PLAN_ALREADY_EXISTS","A plan already exists; review it and choose APPEND or REPLACE");
        if (mode!=Mode.CREATE && existing.isEmpty())
            throw new PlanConflictException("PLAN_NOT_FOUND","No plan exists for the selected date");
        if (mode==Mode.CREATE && expectedVersion!=null)
            throw new IllegalArgumentException("CREATE does not accept expectedVersion");
        DailyPlanEntity plan = existing.orElseGet(DailyPlanEntity::new);
        if (mode!=Mode.CREATE && (expectedVersion==null || !expectedVersion.equals(plan.getVersion())))
            throw new PlanConflictException("PLAN_STALE","The plan changed; review the latest version");
        List<DailyPlanItemEntity> old = existing.isPresent() ? items.findByPlanIdOrderByTimeSlotAsc(plan.getId()) : List.of();
        if (mode==Mode.REPLACE && old.stream().anyMatch(i -> Boolean.TRUE.equals(i.getIsCompleted()) || i.getTransactionId()!=null))
            throw new PlanConflictException("PLAN_HAS_HISTORY","Completed or expense-linked activities cannot be replaced");
        long allocated = incoming;
        if (mode==Mode.APPEND) for (var item : old) allocated = add(allocated,item.getEstimatedAmount());
        if (allocated>proposal.getTotalBudget())
            throw new PlanConflictException("PLAN_BUDGET_EXCEEDED","Activities exceed the explicitly selected budget");
        plan.setUserId(user); plan.setPlanDate(date);
        if (mode!=Mode.APPEND) plan.setTitle(proposal.getTitle());
        plan.setTotalBudget(proposal.getTotalBudget()); plan.setAllocatedAmount(allocated);
        plan.setStatus("ACTIVE"); plan.setVersion(existing.isEmpty()?0L:Math.addExact(plan.getVersion(),1));
        plans.saveAndFlush(plan);
        if (mode==Mode.REPLACE) { items.deleteAll(old); items.flush(); }
        for (var item : proposal.getItems()) {
            items.save(new DailyPlanItemEntity(plan.getId(),item.getTimeSlot(),item.getActivityTitle(),
                    item.getCategoryId(),item.getEstimatedAmount(),item.getVenueName(),item.getVenueAddress(),item.getGoogleMapsUri()));
        }
        items.flush();
        jdbc.update("INSERT INTO daily_plan_requests(user_id,request_key,fingerprint,plan_id,result_version,mode) VALUES (?,?,?,?,?,?)",
                user,key,fingerprint,plan.getId(),plan.getVersion(),mode.name());
        return new Receipt(plan.getId(),plan.getVersion(),mode.name());
    }

    private long validate(int user, DailyItineraryDto dto) {
        if (dto==null || dto.getTitle()==null || dto.getTitle().isBlank() || dto.getTitle().length()>255
                || dto.getTotalBudget()==null || dto.getTotalBudget()<0 || dto.getItems()==null || dto.getItems().isEmpty())
            throw new IllegalArgumentException("A title, nonnegative budget and activities are required");
        long sum=0;
        for (DailyItineraryItemDto item:dto.getItems()) {
            if (item==null || item.getActivityTitle()==null || item.getActivityTitle().isBlank() || item.getActivityTitle().length()>255
                    || item.getTimeSlot()==null || item.getTimeSlot().isBlank() || item.getTimeSlot().length()>32
                    || item.getEstimatedAmount()==null || item.getEstimatedAmount()<0 || item.getCategoryId()==null
                    || (item.getVenueName()!=null && item.getVenueName().length()>255)
                    || (item.getVenueAddress()!=null && item.getVenueAddress().length()>255))
                throw new IllegalArgumentException("Invalid activity");
            var category=categories.findById(item.getCategoryId()).orElseThrow(() -> new IllegalArgumentException("Category does not exist"));
            if (category.getUserId()!=null && !category.getUserId().equals(user)) throw new SecurityException("Private category");
            if (!category.isActive()) throw new IllegalArgumentException("Category is inactive");
            sum=add(sum,item.getEstimatedAmount());
        }
        if (dto.getTotalAllocated()!=null && dto.getTotalAllocated()!=sum)
            throw new IllegalArgumentException("allocatedAmount must equal the submitted item total");
        return sum;
    }
    private long add(long a,long b) {
        try { return Math.addExact(a,b); }
        catch (ArithmeticException ex) { throw new IllegalArgumentException("Plan amount is out of range"); }
    }
    private String fingerprint(LocalDate date,Mode mode,Long expected,DailyItineraryDto dto) {
        try {
            byte[] data=mapper.writeValueAsBytes(Arrays.asList(date.toString(),mode.name(),expected,dto));
            return HexFormat.of().formatHex(java.security.MessageDigest.getInstance("SHA-256").digest(data));
        } catch (Exception ex) { throw new IllegalArgumentException("Invalid plan payload"); }
    }
    private Optional<Receipt> request(int user,String key,String fingerprint) {
        return jdbc.query("SELECT * FROM daily_plan_requests WHERE user_id=? AND request_key=?",(rs,row) -> {
            if (fingerprint!=null && !fingerprint.equals(rs.getString("fingerprint")))
                throw new PlanConflictException("IDEMPOTENCY_CONFLICT","Request key already belongs to another operation");
            return new Receipt(rs.getInt("plan_id"),rs.getLong("result_version"),rs.getString("mode"));
        },user,key).stream().findFirst();
    }
    @Transactional(readOnly=true)
    public Receipt receipt(int user,String key) { return request(user,key,null).orElseThrow(() -> new NoSuchElementException("Request not found")); }
    @Transactional(readOnly=true, isolation=org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public Detail detail(int user,LocalDate date) {
        var plan=plans.findByUserIdAndPlanDate(user,date).orElseThrow(() -> new NoSuchElementException("Plan not found"));
        return new Detail(plan,items.findByPlanIdOrderByTimeSlotAsc(plan.getId()));
    }
    @Transactional(readOnly=true)
    public List<DailyPlanEntity> getPlansByUser(Integer user) { return plans.findByUserIdOrderByPlanDateDesc(user); }
}
