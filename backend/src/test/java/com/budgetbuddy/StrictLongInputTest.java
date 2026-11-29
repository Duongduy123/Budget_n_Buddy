package com.budgetbuddy;
import com.budgetbuddy.config.StrictIntegerConfig;
import com.budgetbuddy.wallet.dto.WalletTransferRequest;
import org.springframework.http.converter.json.Jackson2ObjectMapperBuilder;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
class StrictLongInputTest {
 @Test void typedMoneyRejectsFloatStringAndOverflow() throws Exception {
  var builder=new Jackson2ObjectMapperBuilder();new StrictIntegerConfig().strictLongInputs().customize(builder);
  var mapper=builder.build();
  for(String value:new String[]{"40000.9","40000.0","\"40000\"","9223372036854775808"})
   assertThrows(Exception.class,()->mapper.readValue("{\"amount\":"+value+"}",WalletTransferRequest.class));
  assertEquals(40000L,mapper.readValue("{\"amount\":40000}",WalletTransferRequest.class).getAmount());
 }
}
