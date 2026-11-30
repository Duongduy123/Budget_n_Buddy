package com.budgetbuddy.event;
import org.springframework.stereotype.Component;
import org.springframework.beans.factory.annotation.Value;
@Component
public class GroupFinancialCapability {
 private final boolean enabled;
 public GroupFinancialCapability(@Value("${budgetbuddy.groups.standalone-financial-enabled:false}") boolean enabled){this.enabled=enabled;}
 public void requireEnabled(){if(!enabled)throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,"GROUP_FINANCE_NOT_ENABLED");}
}
