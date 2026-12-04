package com.budgetbuddy.event;

import com.budgetbuddy.payment.FinancialMutationGuard;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.util.*;

@Service
@Transactional
public class GroupBudgetService {
 @org.springframework.beans.factory.annotation.Autowired private GroupFinancialCapability capability;
 @org.springframework.beans.factory.annotation.Autowired private GroupFinancialLifecycle lifecycle;
 @org.springframework.beans.factory.annotation.Autowired private com.budgetbuddy.transaction.TransactionService expenses;
 @org.springframework.beans.factory.annotation.Autowired private com.budgetbuddy.transaction.TransactionRepository transactions;
 /** Optional: "group created" / "added to group" notifications, written in the same transaction. */
 @org.springframework.beans.factory.annotation.Autowired(required=false) private com.budgetbuddy.notification.ActivityNotifier activity;
 private final com.budgetbuddy.alert.GroupAlertEvaluationJobEnqueueService alertJobs;
 /** GB-04: standalone limit/member changes enqueue in the same transaction (Event branches enqueue in TripService). */
 private void enqueueAlerts(int id){alertJobs.enqueue(id);}
 private final JdbcTemplate db;
 private final FinancialMutationGuard guard;
 private final TripService events;
 public GroupBudgetService(JdbcTemplate db, FinancialMutationGuard guard, TripService events, com.budgetbuddy.alert.GroupAlertEvaluationJobEnqueueService alertJobs) { this.db=db; this.guard=Objects.requireNonNull(guard,"guard cannot be null"); this.events=events; this.alertJobs=Objects.requireNonNull(alertJobs,"alertJobs cannot be null"); }
 private ResponseStatusException error(HttpStatus status,String message) { return new ResponseStatusException(status,message); }
 private Integer event(int id) { return db.query("SELECT id FROM trips WHERE group_budget_id=?",(rs,n)->rs.getInt(1),id).stream().findFirst().orElse(null); }
 private void access(int id,int actor,boolean owner) {
  guard.requireActive(actor);
  if(db.queryForObject("SELECT count(*) FROM group_budgets WHERE id=? AND archived_at IS NULL",Integer.class,id)==0) throw error(HttpStatus.NOT_FOUND,"GROUP_NOT_FOUND");
  if(db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND user_id=? AND left_at IS NULL"+(owner?" AND role='OWNER'":""),Integer.class,id,actor)==0) throw error(HttpStatus.FORBIDDEN,"GROUP_ACCESS_DENIED");
 }
 private void lock(int id,int actor,Integer extra) {
  guard.forGroup(id,actor,extra);

 }
 private Map<String,Object> dto(int id,int actor) {
  Map<String,Object> row=new LinkedHashMap<>(db.queryForMap("SELECT id,name,tag,owner_id,total_limit,created_at,updated_at FROM group_budgets WHERE id=?",id));
  Map<String,Object> out=new LinkedHashMap<>();
  out.put("id",row.get("id"));out.put("name",row.get("name"));out.put("tag",row.get("tag"));out.put("ownerId",row.get("owner_id"));out.put("totalLimit",row.get("total_limit"));
  Integer eid=event(id);out.put("eventId",eid);out.put("kind",eid==null?"STANDALONE":"EVENT_LINKED");out.put("actorRole",db.queryForObject("SELECT role FROM group_budget_members WHERE group_budget_id=? AND user_id=?",String.class,id,actor));out.put("createdAt",row.get("created_at"));out.put("updatedAt",row.get("updated_at"));return out;
 }
 public Map<String,Object> create(int actor,String name,String tag,Long limit) {
  guard.forUser(actor);name=GroupBudgetEntity.validateName(name);tag=GroupBudgetTag.valueOf(tag).name();validateLimit(limit);
  int id=db.queryForObject("INSERT INTO group_budgets(owner_id,name,tag,total_limit) VALUES (?,?,?,?) RETURNING id",Integer.class,actor,name,tag,limit);
  db.update("INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (?,?,'OWNER',CURRENT_TIMESTAMP)",id,actor);
  if(activity!=null)activity.groupCreated(actor,name,id);
  return dto(id,actor);
 }
 @Transactional(readOnly=true,isolation=Isolation.REPEATABLE_READ)
 public List<Map<String,Object>> list(int actor,String kind) {
  guard.requireActive(actor);if(!Set.of("ALL","STANDALONE","EVENT_LINKED").contains(kind)) throw new IllegalArgumentException("Invalid group kind");
  return db.queryForList("SELECT g.id FROM group_budgets g JOIN group_budget_members m ON m.group_budget_id=g.id WHERE m.user_id=? AND m.left_at IS NULL AND g.archived_at IS NULL ORDER BY g.id",Integer.class,actor).stream().map(id->dto(id,actor)).filter(d->kind.equals("ALL")||kind.equals(d.get("kind"))).toList();
 }
 @Transactional(readOnly=true,isolation=Isolation.REPEATABLE_READ)
 public Map<String,Object> get(int id,int actor) { access(id,actor,false);return dto(id,actor); }
 public Map<String,Object> patch(int id,int actor,String name,String tag) { lock(id,actor,null);access(id,actor,true);if(name==null&&tag==null)throw new IllegalArgumentException("Provide name or tag");if(name!=null)db.update("UPDATE group_budgets SET name=? WHERE id=?",GroupBudgetEntity.validateName(name),id);if(tag!=null)db.update("UPDATE group_budgets SET tag=? WHERE id=?",GroupBudgetTag.valueOf(tag).name(),id);return dto(id,actor); }
 private void validateLimit(Long limit) { if(limit!=null&&limit<=0)throw new IllegalArgumentException("Limit must be positive whole VND or null"); }
 public Map<String,Object> budget(int id,int actor,Long limit) { lock(id,actor,null);access(id,actor,true);validateLimit(limit);Integer eid=event(id);if(eid!=null)events.updateGroupBudgetLimit(eid,actor,limit);else{db.update("UPDATE group_budgets SET total_limit=? WHERE id=?",limit,id);enqueueAlerts(id);}return dto(id,actor); }
 @Transactional(readOnly=true,isolation=Isolation.REPEATABLE_READ)
 public List<?> members(int id,int actor) { access(id,actor,false);Integer eid=event(id);if(eid!=null)return events.listActiveMemberDtos(eid,actor);return db.queryForList("SELECT m.group_budget_id AS \"groupBudgetId\",m.user_id AS \"userId\",u.name,u.email,m.role,(m.role='OWNER') AS \"owner\",(m.role='OWNER') AS \"isOwner\",m.joined_at AS \"joinedAt\" FROM group_budget_members m JOIN users u ON u.id=m.user_id WHERE m.group_budget_id=? AND m.left_at IS NULL ORDER BY m.user_id",id); }
 public Object add(int id,int actor,Integer user,String email) {
  if(email!=null){
   if(!email.trim().matches("[^\\s@]+@[^\\s@]+\\.[^\\s@]+"))throw new IllegalArgumentException("Invalid email");
   Integer resolved=db.queryForList("SELECT id FROM users WHERE lower(email)=lower(?) AND deleted_at IS NULL",Integer.class,email.trim()).stream().findFirst().orElseThrow(()->error(HttpStatus.NOT_FOUND,"MEMBER_NOT_FOUND"));if(user!=null&&!user.equals(resolved))throw new IllegalArgumentException("Member identifiers disagree");user=resolved;}
  if(user==null)throw new IllegalArgumentException("Choose a member");lock(id,actor,user);access(id,actor,true);if(db.queryForObject("SELECT count(*) FROM users WHERE id=? AND deleted_at IS NULL",Integer.class,user)==0)throw error(HttpStatus.NOT_FOUND,"MEMBER_NOT_FOUND");
  Integer eid=event(id);if(eid!=null)return events.toMemberDto(events.addMember(eid,actor,user));
  if(db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND user_id=? AND left_at IS NULL",Integer.class,id,user)>0)throw error(HttpStatus.CONFLICT,"Already a member");
  db.update("INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (?,?,'MEMBER',CURRENT_TIMESTAMP) ON CONFLICT (group_budget_id,user_id) DO UPDATE SET role='MEMBER',left_at=NULL,joined_at=CURRENT_TIMESTAMP",id,user);enqueueAlerts(id);if(activity!=null)activity.addedToGroup(user,actor,db.queryForObject("SELECT name FROM group_budgets WHERE id=?",String.class,id),id);final Integer target=user;return members(id,actor).stream().filter(row -> row instanceof Map<?,?> && Objects.equals(((Map<?,?>)row).get("userId"),target)).findFirst().orElseThrow();
 }
 public void remove(int id,int actor,int target,boolean leave) { lock(id,actor,target);access(id,actor,!leave);Integer eid=event(id);if(eid!=null){if(leave)events.leaveTrip(eid,actor);else events.removeMember(eid,actor,target);return;}if(db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND user_id=? AND role='OWNER'",Integer.class,id,target)>0)throw error(HttpStatus.CONFLICT,"Owner must transfer ownership first");if(db.update("UPDATE group_budget_members SET left_at=CURRENT_TIMESTAMP WHERE group_budget_id=? AND user_id=? AND left_at IS NULL",id,target)==0)throw error(HttpStatus.NOT_FOUND,"Member not found");enqueueAlerts(id); }
 public Map<String,Object> transfer(int id,int actor,int target) { lock(id,actor,target);access(id,actor,true);guard.requireActive(target);access(id,target,false);Integer eid=event(id);if(eid!=null)events.transferOwnership(eid,actor,target);else if(actor!=target){db.update("UPDATE group_budget_members SET role='MEMBER' WHERE group_budget_id=? AND user_id=?",id,actor);db.update("UPDATE group_budget_members SET role='OWNER' WHERE group_budget_id=? AND user_id=?",id,target);db.update("UPDATE group_budgets SET owner_id=? WHERE id=?",target,id);}return dto(id,actor); }
 @Transactional(readOnly=true,isolation=Isolation.REPEATABLE_READ)
 public List<?> categories(int id,int actor){access(id,actor,false);Integer eid=event(id);if(eid!=null)return events.listGroupCategoryLimits(eid,actor);return db.queryForList("SELECT group_budget_id AS \"groupBudgetId\",category_id AS \"categoryId\",\"limit\" FROM group_budget_category_limits WHERE group_budget_id=? ORDER BY category_id",id);}
 public Object category(int id,int actor,int category,Long limit,boolean remove){lock(id,actor,null);access(id,actor,true);Integer eid=event(id);if(eid!=null){if(remove){events.removeGroupCategoryLimit(eid,actor,category);return null;}return events.setGroupCategoryLimit(eid,actor,category,limit);}if(remove){db.update("DELETE FROM group_budget_category_limits WHERE group_budget_id=? AND category_id=?",id,category);enqueueAlerts(id);return null;}if(limit==null||limit<=0)throw new IllegalArgumentException("Positive category limit required");if(db.queryForObject("SELECT count(*) FROM categories WHERE id=? AND (user_id IS NULL OR user_id=?) AND is_active=true",Integer.class,category,actor)==0)throw error(HttpStatus.FORBIDDEN,"Category unavailable");db.update("INSERT INTO group_budget_category_limits(group_budget_id,category_id,\"limit\") VALUES (?,?,?) ON CONFLICT (group_budget_id,category_id) DO UPDATE SET \"limit\"=EXCLUDED.\"limit\"",id,category,limit);enqueueAlerts(id);return Map.of("groupBudgetId",id,"categoryId",category,"limit",limit);}
 public Object transactions(int id,int actor){access(id,actor,false);Integer eid=event(id);if(eid==null && db.queryForObject("SELECT count(*) FROM transactions WHERE group_budget_id=?",Integer.class,id)==0)capability.requireEnabled();return transactions.findAuthorizedByGroup(id,actor).stream().map(com.budgetbuddy.transaction.dto.TransactionDto::fromEntity).toList();}
 public Object associate(int id,int transaction,int actor,boolean detach){access(id,actor,false);Integer eid=event(id);if(eid==null)capability.requireEnabled();
 return com.budgetbuddy.transaction.dto.TransactionDto.fromEntity(expenses.associateWithGroup(transaction,id,actor,detach));}
 public void archive(int id,int actor){lock(id,actor,null);if(db.queryForObject("SELECT count(*) FROM group_budgets WHERE id=? AND owner_id=? AND archived_at IS NOT NULL",Integer.class,id,actor)>0 && event(id)==null)return;access(id,actor,true);if(event(id)!=null)throw error(HttpStatus.CONFLICT,"EVENT_ARCHIVE_REQUIRED");lifecycle.validateAndStale(id);db.update("UPDATE group_budgets SET archived_at=CURRENT_TIMESTAMP WHERE id=?",id);}
}
