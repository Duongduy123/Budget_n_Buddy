package com.budgetbuddy.transaction;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.util.*;

/** Normalize input presence once; the caller resolves before and revalidates after scope locks. */
@Service
public class TransactionScopeNormalizer {
    public record Scope(Integer groupId, Integer tripId) {
        public void apply(TransactionEntity entity) { entity.setGroupBudgetId(groupId); entity.setTripId(tripId); }
    }
    private final JdbcTemplate db;
    @org.springframework.beans.factory.annotation.Autowired private com.budgetbuddy.event.GroupFinancialCapability capability;
    public TransactionScopeNormalizer(JdbcTemplate db) { this.db=db; }
    public Scope resolve(TransactionEntity input, TransactionEntity current) {
        if (!input.isTripSpecified() && !input.isGroupBudgetSpecified() && current!=null)
            return resolveIds(current.getTripId(),current.getGroupBudgetId(),current.getTripId()!=null,true);
        return resolveIds(input.getTripId(),input.getGroupBudgetId(),input.isTripSpecified(),input.isGroupBudgetSpecified());
    }
    private Scope resolveIds(Integer trip,Integer group,boolean hasTrip,boolean hasGroup) {
        if(hasTrip && hasGroup && ((trip==null)!=(group==null))) throw invalid();
        if(trip==null && group==null) return new Scope(null,null);
        if(trip!=null){
            var groups=db.queryForList("SELECT group_budget_id FROM trips WHERE id=?",Integer.class,trip);
            if(groups.isEmpty())throw invalid();
            if(group!=null && !group.equals(groups.get(0)))throw invalid();
            group=groups.get(0);
        }
        if(group==null || db.queryForObject("SELECT count(*) FROM group_budgets WHERE id=? AND archived_at IS NULL",Integer.class,group)==0)
            throw new ResponseStatusException(HttpStatus.CONFLICT,"GROUP_ARCHIVED");
        var events=db.queryForList("SELECT id FROM trips WHERE group_budget_id=?",Integer.class,group);
        if(events.isEmpty()){capability.requireEnabled();return new Scope(group,null);}
        trip=events.get(0);
        if(db.queryForObject("SELECT count(*) FROM trips WHERE id=? AND archived_at IS NULL",Integer.class,trip)==0)
            throw new ResponseStatusException(HttpStatus.CONFLICT,"GROUP_ARCHIVED");
        return new Scope(group,trip);
    }
    public Scope stored(TransactionEntity entity){return resolveIds(entity.getTripId(),entity.getGroupBudgetId(),entity.getTripId()!=null,true);}
    public void requireMember(TransactionEntity current,Integer actor) {
        var scope=resolveIds(current.getTripId(),current.getGroupBudgetId(),current.getTripId()!=null,true);
        if(scope.groupId()!=null && db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND user_id=? AND left_at IS NULL",Integer.class,scope.groupId(),actor)==0)
            throw new SecurityException("Active group membership required");
    }
    private ResponseStatusException invalid(){return new ResponseStatusException(HttpStatus.BAD_REQUEST,"INVALID_SCOPE");}
}
