package com.budgetbuddy;

import com.budgetbuddy.template.TemplateController;
import com.budgetbuddy.template.dto.TemplateDto;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.template.TemplateService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

class TemplateControllerTest {

    private TemplateService templateService;
    private AuthService authService;
    private TemplateController templateController;

    @BeforeEach
    void setUp() {
        templateService = Mockito.mock(TemplateService.class);
        authService = Mockito.mock(AuthService.class);
        templateController = new TemplateController(templateService, authService);
    }

    @Test
    @DisplayName("getTemplates returns visible templates list")
    void testGetTemplates() {
        when(authService.getUserIdByToken("valid_token")).thenReturn(1);
        when(templateService.getVisibleTemplates(1)).thenReturn(List.of(
                new TemplateDto(1, "Ăn trưa", 1, 45000L, "Trưa", "🍜", false),
                new TemplateDto(2, "Gym", 5, 500000L, "Tập", "💪", true)
        ));

        ResponseEntity<List<TemplateDto>> response = templateController.getTemplates("Bearer valid_token", null);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(2, response.getBody().size());
        assertEquals("Ăn trưa", response.getBody().get(0).getName());
    }

    @Test
    @DisplayName("createTemplate calls service and returns CREATED")
    void testCreateTemplate() {
        when(authService.getUserIdByToken("valid_token")).thenReturn(1);
        TemplateDto input = new TemplateDto(null, "Cà phê sáng", 1, 35000L, null, "☕", true);
        TemplateDto output = new TemplateDto(10, "Cà phê sáng", 1, 35000L, null, "☕", true);

        when(templateService.createTemplate(eq(1), any(TemplateDto.class))).thenReturn(output);

        ResponseEntity<TemplateDto> response = templateController.createTemplate("Bearer valid_token", input);

        assertEquals(HttpStatus.CREATED, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(10, response.getBody().getId());
        assertEquals("Cà phê sáng", response.getBody().getName());
    }

    @Test
    @DisplayName("deleteTemplate calls service and returns NO_CONTENT")
    void testDeleteTemplate() {
        when(authService.getUserIdByToken("valid_token")).thenReturn(1);
        doNothing().when(templateService).deleteTemplate(1, 10);

        ResponseEntity<Void> response = templateController.deleteTemplate("Bearer valid_token", 10);

        assertEquals(HttpStatus.NO_CONTENT, response.getStatusCode());
        verify(templateService, times(1)).deleteTemplate(1, 10);
    }
}
