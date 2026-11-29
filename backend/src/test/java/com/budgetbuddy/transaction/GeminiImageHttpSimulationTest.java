package com.budgetbuddy.transaction;

import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.common.exception.GlobalExceptionHandler;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import java.net.InetSocketAddress;
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class GeminiImageHttpSimulationTest {
    String envelope(String finish,String text) throws Exception {
        return new com.fasterxml.jackson.databind.ObjectMapper().writeValueAsString(Map.of("candidates",List.of(Map.of(
                "finishReason",finish,"content",Map.of("parts",List.of(Map.of("text",text)))))));
    }
    interface Scenario { String body(int call) throws Exception; }
    void simulate(Scenario scenario,String code,int calls,long delay) throws Exception {
        var server=HttpServer.create(new InetSocketAddress("127.0.0.1",0),0);
        var count=new AtomicInteger(); var executor=java.util.concurrent.Executors.newCachedThreadPool();server.setExecutor(executor);
        server.createContext("/v1beta/models/",exchange->{
            int call=count.incrementAndGet();
            try {
                exchange.getRequestBody().readAllBytes();
                if(delay>0) Thread.sleep(delay);
                byte[] body=scenario.body(call).getBytes(java.nio.charset.StandardCharsets.UTF_8);
                exchange.getResponseHeaders().add("Content-Type","application/json");
                exchange.sendResponseHeaders(200,body.length);exchange.getResponseBody().write(body);
            } catch(Exception ignored) { } finally { exchange.close(); }
        });server.start();
        try {
            var service=new ExpenseParserService(mock(CategoryRepository.class));
            ReflectionTestUtils.setField(service,"geminiApiKey","offline-test-only");
            ReflectionTestUtils.setField(service,"aiMode","real");
            ReflectionTestUtils.setField(service,"providerBaseUrl","http://127.0.0.1:"+server.getAddress().getPort());
            ReflectionTestUtils.setField(service,"providerTimeoutMs",delay>0?100L:3000L);
            String image=new ExpenseImageFailureTest().image();
            if(code==null) assertEquals(40000,service.parseExpenseImage(image,"image/png",null).get(0).getAmount());
            else assertEquals(code,assertThrows(ExpenseImageException.class,()->service.parseExpenseImage(image,"image/png",null)).code());
            assertEquals(calls,count.get());
        } finally { server.stop(0);executor.shutdownNow(); }
    }
    @Test void completedOutputAndFallbackUseActualHttpTransport() throws Exception {
        String valid=envelope("STOP","[{\"title\":\"Lunch\",\"amount\":40000}]");
        simulate(n->valid,null,1,0);
        simulate(n->n==1?envelope("MAX_TOKENS","[{\"title\":\"Partial\",\"amount\":100}]"):valid,null,2,0);
    }
    @Test void incompleteMissingAndTrailingOutputAreNeverSuccess() throws Exception {
        for(String body:List.of(envelope("MAX_TOKENS","[]"),"{}","not json",
                envelope("STOP","[] {}"),envelope("STOP","[{\"title\":\"Lunch\",\"amount\":100}] {}")))
            simulate(n->body,"INVALID_MODEL_OUTPUT",2,0);
    }
    @Test void noExpenseAndBlockedDoNotTryAnotherModel() throws Exception {
        simulate(n->envelope("STOP","[]"),"NO_EXPENSE",1,0);
        simulate(n->envelope("SAFETY","[]"),"AI_BLOCKED",1,0);
        simulate(n->"{\"promptFeedback\":{\"blockReason\":\"SAFETY\"}}","AI_BLOCKED",1,0);
    }
    @Test void boundedHttpTimeoutIsNotNoExpense() throws Exception {
        simulate(n->envelope("STOP","[]"),"AI_TIMEOUT",2,500);
    }
    @Test void blankMissingNullAndMalformedImagesShareHttpErrorContract() throws Exception {
        var mvc=MockMvcBuilders.standaloneSetup(new ExpenseParserController(new ExpenseParserService(mock(CategoryRepository.class))))
                .setControllerAdvice(new GlobalExceptionHandler()).build();
        for(String body:List.of("{}","{\"imageBase64\":null}","{\"imageBase64\":\"\"}","{\"imageBase64\":\"  \"}","{\"imageBase64\":\"not base64\"}"))
            mvc.perform(post("/api/expenses/parse-image").contentType("application/json").content(body))
                    .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("INVALID_IMAGE"))
                    .andExpect(jsonPath("$.retryable").value(false));
    }
}
