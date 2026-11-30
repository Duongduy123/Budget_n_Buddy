package com.budgetbuddy.event;
import com.budgetbuddy.event.dto.EventMemberSummaryDto;
import com.budgetbuddy.payment.DebtQueryService;
import org.springframework.stereotype.Service;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.*;
import java.util.*;
@Service
@Transactional(readOnly=true,isolation=Isolation.REPEATABLE_READ)
public class GroupFinancialReadService {
 private final JdbcTemplate db;private final DebtQueryService debts;
 public GroupFinancialReadService(JdbcTemplate db,DebtQueryService debts){this.db=db;this.debts=debts;}
 private void access(int group,int actor){
  if(!Boolean.TRUE.equals(db.queryForObject("SELECT EXISTS(SELECT 1 FROM group_budgets WHERE id=? AND archived_at IS NULL)",Boolean.class,group)))
   throw new NoSuchElementException("Group not found");
  if(!Boolean.TRUE.equals(db.queryForObject("SELECT EXISTS(SELECT 1 FROM group_budget_members m JOIN users u ON u.id=m.user_id WHERE m.group_budget_id=? AND m.user_id=? AND m.left_at IS NULL AND u.deleted_at IS NULL)",Boolean.class,group,actor)))
   throw new SecurityException("Active group membership required");
 }
 public Map<String,Object> summary(int group,int actor){
  access(group,actor);Long limit=db.queryForObject("SELECT total_limit FROM group_budgets WHERE id=?",Long.class,group);
  long spent=db.queryForObject("SELECT coalesce(sum(amount),0) FROM transactions WHERE group_budget_id=? AND deleted_at IS NULL",Long.class,group);
  long debt=0;for(var d:debts.listForGroup(group))debt=Math.addExact(debt,d.remainingAmount());
  Map<String,Object> out=new LinkedHashMap<>();out.put("groupBudgetId",group);out.put("totalLimit",limit);out.put("totalSpent",spent);out.put("remainingBudget",limit==null?null:Math.subtractExact(limit,spent));out.put("activeMemberCount",db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND left_at IS NULL",Integer.class,group));out.put("totalOutstandingDebt",debt);out.put("unallocatedAmount",unallocated(group,null));return out;
 }
 private long unallocated(int group,Integer payer){return db.queryForObject("SELECT coalesce(sum(t.amount),0) FROM transactions t WHERE t.group_budget_id=? AND t.deleted_at IS NULL AND (?::integer IS NULL OR coalesce(t.paid_by_user_id,t.user_id)=?) AND NOT EXISTS(SELECT 1 FROM event_expense_splits s WHERE s.transaction_id=t.id AND s.retired_at IS NULL)",Long.class,group,payer,payer);}
 public List<EventMemberSummaryDto> members(int group,int actor){
  access(group,actor);var balances=debts.listForGroup(group);
  return db.query("""
   WITH participants AS (
    SELECT user_id FROM group_budget_members WHERE group_budget_id=?
    UNION SELECT coalesce(paid_by_user_id,user_id) FROM transactions WHERE group_budget_id=? AND deleted_at IS NULL
    UNION SELECT s.user_id FROM event_expense_splits s JOIN transactions t
      ON t.id=s.transaction_id AND t.group_budget_id=s.group_budget_id
      WHERE s.group_budget_id=? AND s.retired_at IS NULL AND t.deleted_at IS NULL
   )
   SELECT p.user_id,u.name,u.email,coalesce(m.role,'MEMBER') AS role,
     (m.user_id IS NOT NULL AND m.left_at IS NULL) AS active
   FROM participants p LEFT JOIN users u ON u.id=p.user_id
   LEFT JOIN group_budget_members m ON m.group_budget_id=? AND m.user_id=p.user_id
   ORDER BY p.user_id
   """,(rs,n)->{
   int user=rs.getInt("user_id");long paid=db.queryForObject("SELECT coalesce(sum(amount),0) FROM transactions WHERE group_budget_id=? AND deleted_at IS NULL AND coalesce(paid_by_user_id,user_id)=?",Long.class,group,user);
   long share=db.queryForObject("SELECT coalesce(sum(s.share_amount),0) FROM event_expense_splits s JOIN transactions t ON t.id=s.transaction_id WHERE s.group_budget_id=? AND s.user_id=? AND s.retired_at IS NULL AND t.deleted_at IS NULL",Long.class,group,user);
   int count=db.queryForObject("SELECT count(*) FROM transactions WHERE group_budget_id=? AND deleted_at IS NULL AND coalesce(paid_by_user_id,user_id)=?",Integer.class,group,user);
   var dto=new EventMemberSummaryDto(user,rs.getString("name"),rs.getString("email"),rs.getString("role"),paid,share,Math.subtractExact(paid,share),count);dto.setActive(rs.getBoolean("active"));dto.setUnallocatedAmount(unallocated(group,user));
   long payable=0,receivable=0;for(var d:balances){if(d.debtorUserId()==user)payable=Math.addExact(payable,d.remainingAmount());if(d.creditorUserId()==user)receivable=Math.addExact(receivable,d.remainingAmount());}dto.setOutstandingPayable(payable);dto.setOutstandingReceivable(receivable);return dto;
  },group,group,group,group);
 }
 public List<Map<String,Object>> splits(int group,int transaction,int actor){access(group,actor);if(db.queryForObject("SELECT count(*) FROM transactions WHERE id=? AND group_budget_id=? AND deleted_at IS NULL",Integer.class,transaction,group)!=1)throw new NoSuchElementException("Expense not found in group");return db.queryForList("SELECT id,transaction_id AS \"transactionId\",trip_id AS \"tripId\",group_budget_id AS \"groupBudgetId\",user_id AS \"userId\",share_amount AS \"shareAmount\",is_settled AS \"settled\",settled_at AS \"settledAt\",legacy_settled AS \"legacySettled\",created_at AS \"createdAt\",updated_at AS \"updatedAt\" FROM event_expense_splits WHERE transaction_id=? AND retired_at IS NULL ORDER BY id",transaction);}
}
