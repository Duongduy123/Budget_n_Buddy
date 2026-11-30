package com.budgetbuddy.event;
import org.springframework.stereotype.Component;
import org.springframework.beans.factory.annotation.Value;
/** GB-01 cannot activate standalone finance before the financial migrations. */
@Component
public class GroupFinancialCapability {
 public GroupFinancialCapability(@Value("${budgetbuddy.groups.standalone-financial-enabled:false}") boolean enabled) {
  if(enabled) throw new IllegalStateException("Standalone finance cannot be enabled in GB-01");
 }
}
