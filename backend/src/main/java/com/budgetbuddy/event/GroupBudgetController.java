package com.budgetbuddy.event;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.ResponseEntity;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.URI;
import java.util.*;
@RestController
@RequestMapping("/api/group-budgets")
public class GroupBudgetController {
 private final GroupBudgetService service;
 public GroupBudgetController(GroupBudgetService service){this.service=service;}
 private int actor(){return AuthenticatedUserResolver.currentUserId();}
 private String text(JsonNode n,String key,boolean required){JsonNode v=n.get(key);if(v==null&&!required)return null;if(v==null||!v.isTextual())throw new IllegalArgumentException("Invalid "+key);return v.textValue();}
 private Long amount(JsonNode n,String key,boolean required){JsonNode v=n.get(key);if(v==null){if(required)throw new IllegalArgumentException("Missing "+key);return null;}if(v.isNull())return null;if(!v.isIntegralNumber()||!v.canConvertToLong())throw new IllegalArgumentException("Whole VND required");return v.longValue();}
 private Integer user(JsonNode n){Long value=amount(n,"userId",true);if(value==null||value<=0||value>Integer.MAX_VALUE)throw new IllegalArgumentException("Invalid userId");return value.intValue();}
 @PostMapping public ResponseEntity<?> create(@RequestBody JsonNode n){for(Iterator<String> it=n.fieldNames();it.hasNext();)if(!Set.of("name","tag","totalLimit").contains(it.next()))throw new IllegalArgumentException("Unexpected group field");var result=service.create(actor(),text(n,"name",true),text(n,"tag",true),amount(n,"totalLimit",false));return ResponseEntity.created(URI.create("/api/group-budgets/"+result.get("id"))).body(result);}
 @GetMapping public Object list(@RequestParam(defaultValue="STANDALONE")String kind){return service.list(actor(),kind);}
 @GetMapping("/{id}") public Object get(@PathVariable int id){return service.get(id,actor());}
 @PatchMapping("/{id}") public Object patch(@PathVariable int id,@RequestBody JsonNode n){return service.patch(id,actor(),text(n,"name",false),text(n,"tag",false));}
 @PutMapping("/{id}/budget") public Object budget(@PathVariable int id,@RequestBody JsonNode n){return service.budget(id,actor(),amount(n,"totalLimit",true));}
 @GetMapping("/{id}/members") public Object members(@PathVariable int id){return service.members(id,actor());}
 @PostMapping("/{id}/members") public ResponseEntity<?> add(@PathVariable int id,@RequestBody JsonNode n){return ResponseEntity.status(201).body(service.add(id,actor(),n.has("userId")?user(n):null,text(n,"email",false)));}
 @DeleteMapping("/{id}/members/{uid}") public ResponseEntity<?> remove(@PathVariable int id,@PathVariable int uid){service.remove(id,actor(),uid,false);return ResponseEntity.noContent().build();}
 @PostMapping("/{id}/leave") public ResponseEntity<?> leave(@PathVariable int id){service.remove(id,actor(),actor(),true);return ResponseEntity.noContent().build();}
 @PostMapping("/{id}/transfer-ownership") public Object transfer(@PathVariable int id,@RequestBody JsonNode n){return service.transfer(id,actor(),user(n));}
 @GetMapping("/{id}/budget/categories") public Object categories(@PathVariable int id){return service.categories(id,actor());}
 @PutMapping("/{id}/budget/categories/{cid}") public Object category(@PathVariable int id,@PathVariable int cid,@RequestBody JsonNode n){return service.category(id,actor(),cid,amount(n,"limit",true),false);}
 @DeleteMapping("/{id}/budget/categories/{cid}") public ResponseEntity<?> removeCategory(@PathVariable int id,@PathVariable int cid){service.category(id,actor(),cid,null,true);return ResponseEntity.noContent().build();}
 @GetMapping("/{id}/transactions") public Object transactions(@PathVariable int id){return service.transactions(id,actor());}
 @PostMapping("/{id}/transactions/{tid}") public Object attach(@PathVariable int id,@PathVariable int tid){return service.associate(id,tid,actor(),false);}
 @DeleteMapping("/{id}/transactions/{tid}") public ResponseEntity<?> detach(@PathVariable int id,@PathVariable int tid){service.associate(id,tid,actor(),true);return ResponseEntity.noContent().build();}
 @DeleteMapping("/{id}") public ResponseEntity<?> archive(@PathVariable int id){service.archive(id,actor());return ResponseEntity.noContent().build();}
}
