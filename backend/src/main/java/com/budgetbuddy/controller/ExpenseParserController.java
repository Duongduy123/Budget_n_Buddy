package com.budgetbuddy.controller;

import com.budgetbuddy.dto.ParseExpenseRequest;
import com.budgetbuddy.dto.ParsedExpenseDto;
import com.budgetbuddy.service.ExpenseParserService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/expenses")
public class ExpenseParserController {

    private final ExpenseParserService expenseParserService;

    public ExpenseParserController(ExpenseParserService expenseParserService) {
        this.expenseParserService = expenseParserService;
    }

    @PostMapping("/parse")
    public ResponseEntity<List<ParsedExpenseDto>> parseExpenses(@Valid @RequestBody ParseExpenseRequest request) {
        List<ParsedExpenseDto> parsed = expenseParserService.parseExpenses(request.getText());
        return ResponseEntity.ok(parsed);
    }
}

