package com.budgetbuddy.ai;
import com.budgetbuddy.wallet.WalletService;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.category.CategoryRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
class AgentMoneyValidationTest {
 @Test void invalidMoneyNeverBecomesAProposalOrWrite() throws Exception {
  var wallets=mock(WalletService.class); var tx=mock(TransactionService.class);var trips=mock(TripService.class);
  var executor=new AgentToolExecutor(wallets,tx,mock(BudgetService.class),trips,mock(FinancialRagService.class),mock(CategoryRepository.class),false);
  var mapper=new ObjectMapper();
  for(boolean auto: new boolean[]{false,true}) {
   executor.setAgentAutoWrite(auto);
   for(String value:new String[]{"40000.9","40000.0","\"40000\"","9223372036854775808","-1","0"}) {
    for(String tool:new String[]{"create_transaction","create_event_budget","transfer_wallet","search_activities"}) {
     String field=tool.equals("create_event_budget")?"total_limit":tool.equals("search_activities")?"total_budget":"amount";
     var args=mapper.readTree("{\""+field+"\":"+value+",\"title\":\"Lunch\",\"name\":\"Event\",\"from_wallet_name\":\"A\",\"to_wallet_name\":\"B\"}");
     assertTrue(executor.execute(1,tool,args).has("error"),tool+value);
    }
   }
  }
  verifyNoInteractions(wallets,tx,trips);
 }
}
