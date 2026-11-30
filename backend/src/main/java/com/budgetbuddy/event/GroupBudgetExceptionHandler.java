package com.budgetbuddy.event;
import org.springframework.web.bind.annotation.*;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.server.ResponseStatusException;
import java.util.Map;
@RestControllerAdvice(assignableTypes={GroupBudgetController.class,GroupFinancialController.class})
@Order(-1)
public class GroupBudgetExceptionHandler {
 @ExceptionHandler(SecurityException.class)
 public ResponseEntity<?> forbidden(SecurityException e){return ResponseEntity.status(403).body(Map.of("status",403,"code","GROUP_ACCESS_DENIED","message",e.getMessage()));}
 @ExceptionHandler(java.util.NoSuchElementException.class)
 public ResponseEntity<?> missing(java.util.NoSuchElementException e){return ResponseEntity.status(404).body(Map.of("status",404,"code","GROUP_NOT_FOUND","message",e.getMessage()));}
 @ExceptionHandler(IllegalStateException.class)
 public ResponseEntity<?> conflict(IllegalStateException e){return ResponseEntity.status(409).body(Map.of("status",409,"code","FINANCIAL_SCOPE_CHANGED","message",e.getMessage()));}
 @ExceptionHandler(ResponseStatusException.class)
 public ResponseEntity<?> status(ResponseStatusException e){int status=e.getStatusCode().value();String reason=e.getReason()==null?"Group request failed":e.getReason();String code=reason.matches("[A-Z_]+")?reason:(status==403?"GROUP_ACCESS_DENIED":status==404?"GROUP_NOT_FOUND":"INVALID_GROUP_INPUT");return ResponseEntity.status(status).body(Map.of("status",status,"code",code,"message",reason));}
 @ExceptionHandler({IllegalArgumentException.class,org.springframework.http.converter.HttpMessageNotReadableException.class})
 public ResponseEntity<?> input(Exception e){return ResponseEntity.badRequest().body(Map.of("status",400,"code","INVALID_GROUP_INPUT","message","Invalid group request"));}
}
