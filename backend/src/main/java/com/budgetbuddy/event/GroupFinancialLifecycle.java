package com.budgetbuddy.event;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
@Service
@Transactional(propagation=Propagation.MANDATORY)
public class GroupFinancialLifecycle {
 private final JdbcTemplate db;
 public GroupFinancialLifecycle(JdbcTemplate db){this.db=db;}
 public void validateAndStale(int group){
  if(Boolean.TRUE.equals(db.queryForObject("SELECT EXISTS(SELECT 1 FROM group_debt_balances WHERE group_budget_id=? AND remaining_amount<>0)",Boolean.class,group)))throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,"GROUP_HAS_OUTSTANDING_DEBT");
  for(int id:db.queryForList("SELECT id FROM debt_offset_proposals WHERE group_budget_id=? AND status='PENDING' ORDER BY id FOR UPDATE",Integer.class,group)){
   db.update("UPDATE debt_offset_proposals SET status='STALE',resolved_at=clock_timestamp() AT TIME ZONE 'UTC' WHERE id=?",id);
   db.update("INSERT INTO notifications(user_id,notification_type,title,message,offset_proposal_id,financial_event_key) SELECT party,'OFFSET_STALE','Bù trừ công nợ','Nhóm đã được lưu trữ nên đề xuất không còn hiệu lực',p.id,'offset:'||p.id||':OFFSET_STALE' FROM debt_offset_proposals p CROSS JOIN LATERAL (VALUES(p.proposer_user_id),(p.counterparty_user_id)) parties(party) WHERE p.id=?",id);
  }
 }
}
