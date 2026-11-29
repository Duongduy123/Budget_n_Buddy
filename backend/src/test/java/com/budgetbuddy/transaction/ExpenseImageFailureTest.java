package com.budgetbuddy.transaction;

import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.common.exception.GlobalExceptionHandler;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class ExpenseImageFailureTest {
    String image() throws Exception {
        var out = new java.io.ByteArrayOutputStream();
        javax.imageio.ImageIO.write(new java.awt.image.BufferedImage(2, 2, java.awt.image.BufferedImage.TYPE_INT_RGB), "png", out);
        return Base64.getEncoder().encodeToString(out.toByteArray());
    }
    ExpenseParserService parser(String output, Exception failure) {
        var service = new ExpenseParserService(mock(CategoryRepository.class)) {
            @Override protected String callGeminiGenerateContent(String model, String instruction, List<Map<String,Object>> parts) throws Exception {
                if (failure != null) throw failure;
                return output;
            }
        };
        ReflectionTestUtils.setField(service, "geminiApiKey", "test-only");
        ReflectionTestUtils.setField(service, "aiMode", "real");
        return service;
    }
    @Test void distinguishesNoExpenseInvalidOutputTimeoutAndConnectionFailure() throws Exception {
        String encoded = image();
        assertEquals("NO_EXPENSE", assertThrows(ExpenseImageException.class,
                () -> parser("[]", null).parseExpenseImage(encoded,"image/png",null)).code());
        for (String invalid : List.of("{}", "not json", "[{\"title\":\"Lunch\",\"amount\":40000.9}]"))
            assertEquals("INVALID_MODEL_OUTPUT", assertThrows(ExpenseImageException.class,
                    () -> parser(invalid,null).parseExpenseImage(encoded,"image/png",null)).code());
        assertEquals("AI_TIMEOUT", assertThrows(ExpenseImageException.class,
                () -> parser(null,new java.net.http.HttpTimeoutException("timeout")).parseExpenseImage(encoded,"image/png",null)).code());
        assertEquals("AI_UNAVAILABLE", assertThrows(ExpenseImageException.class,
                () -> parser(null,new java.io.IOException("secret provider response")).parseExpenseImage(encoded,"image/png",null)).code());
    }
    @Test void parsesValidImageWithoutWritingAnyFinancialData() throws Exception {
        var result = parser("[{\"title\":\"Lunch\",\"amount\":40000}]",null).parseExpenseImage(image(),"image/png",null);
        assertEquals(40000, result.get(0).getAmount());
    }
    @Test void enforcesSizeMimePixelsAndUnavailableConfiguration() throws Exception {
        var service = parser("[]",null);
        String encoded = image();
        assertEquals("INVALID_IMAGE", assertThrows(ExpenseImageException.class, () -> service.parseExpenseImage(encoded,"image/jpeg",null)).code());
        ReflectionTestUtils.setField(service,"imageMaxPixels",1L);
        assertEquals(413, assertThrows(ExpenseImageException.class, () -> service.parseExpenseImage(encoded,"image/png",null)).status());
        ReflectionTestUtils.setField(service,"imageMaxPixels",24000000L);
        ReflectionTestUtils.setField(service,"imageMaxBytes",10L);
        assertEquals(413, assertThrows(ExpenseImageException.class, () -> service.parseExpenseImage(encoded,"image/png",null)).status());
        ReflectionTestUtils.setField(service,"imageMaxBytes",4194304L);
        ReflectionTestUtils.setField(service,"geminiApiKey","");
        assertEquals(503, assertThrows(ExpenseImageException.class, () -> service.parseExpenseImage(encoded,"image/png",null)).status());
    }
    @Test void httpErrorContractIsExplicit() throws Exception {
        var mvc = MockMvcBuilders.standaloneSetup(new ExpenseParserController(parser("[]",null)))
                .setControllerAdvice(new GlobalExceptionHandler()).build();
        mvc.perform(post("/api/expenses/parse-image").contentType("application/json")
                .content("{\"imageBase64\":\""+image()+"\",\"imageMimeType\":\"image/png\"}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("NO_EXPENSE"))
                .andExpect(jsonPath("$.retryable").value(false));
    }
    @Test void corruptImageWithReadableHeaderIsRejectedBeforeProvider() throws Exception {
        var bytes = Base64.getDecoder().decode(image());
        var service = parser("[]",null);
        // PNG signature + complete IHDR, no pixel data.
        String truncated = Base64.getEncoder().encodeToString(Arrays.copyOf(bytes,33));
        assertEquals("INVALID_IMAGE", assertThrows(ExpenseImageException.class,
            () -> service.parseExpenseImage(truncated,"image/png",null)).code());
    }
    @Test void textOutputUsesStrictWholeArrayValidationWithoutRegexFallback() {
        for (String invalid : List.of(
            "[{\"title\":\"A\",\"amount\":40000.9}]",
            "[{\"title\":\"A\",\"amount\":100},{\"title\":\"B\",\"amount\":\"200\"}]",
            "[{\"title\":\"A\",\"amount\":9223372036854775808}]", "[] {}")) {
            assertEquals("INVALID_MODEL_OUTPUT", assertThrows(ExpenseImageException.class,
                () -> parser(invalid,null).parseExpenses("lunch 40000")).code());
        }
        assertEquals("NO_EXPENSE", assertThrows(ExpenseImageException.class,
            () -> parser("[]",null).parseExpenses("lunch 40000")).code());
        assertEquals(40000, parser("[{\"title\":\"A\",\"amount\":40000}]",null).parseExpenses("lunch").get(0).getAmount());
    }

    @Test void constraintResponseDoesNotExposeDatabaseDetails() {
        var response = new GlobalExceptionHandler().handleDataIntegrityViolationException(
                new org.springframework.dao.DataIntegrityViolationException("secret SQL", new RuntimeException("users secret key")));
        assertEquals("RESOURCE_CONFLICT",response.getBody().get("code"));
        assertFalse(response.getBody().toString().contains("secret"));
    }
}
