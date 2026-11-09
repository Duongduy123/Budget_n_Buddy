package com.budgetbuddy.service;

import com.budgetbuddy.dto.ParsedExpenseDto;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class ExpenseParserService {

    public List<ParsedExpenseDto> parseExpenses(String text) {
        List<ParsedExpenseDto> results = new ArrayList<>();
        if (text == null || text.trim().isEmpty()) {
            return results;
        }

        String normalized = text.toLowerCase();
        LocalDateTime now = LocalDateTime.now();

        // 1. Grab / taxi / transport
        Pattern grabPattern = Pattern.compile("grab[^0-9]*([0-9][0-9.,]*)");
        Matcher grabMatcher = grabPattern.matcher(normalized);
        if (grabMatcher.find()) {
            long amount = parseAmount(grabMatcher.group(1));
            if (amount > 0) {
                results.add(new ParsedExpenseDto("Grab", amount, "cat_transport", now, grabMatcher.group(0)));
            }
        }

        // 2. Food / meals
        String[] mealKeywords = {"ăn trưa", "ăn sáng", "ăn tối", "ăn uống", "cơm", "phở", "bún"};
        for (String kw : mealKeywords) {
            Pattern p = Pattern.compile(Pattern.quote(kw) + "[^0-9]*([0-9][0-9.,]*)");
            Matcher m = p.matcher(normalized);
            if (m.find()) {
                long amount = parseAmount(m.group(1));
                if (amount > 0) {
                    String title = Character.toUpperCase(kw.charAt(0)) + kw.substring(1);
                    results.add(new ParsedExpenseDto(title, amount, "cat_food", now, m.group(0)));
                }
            }
        }

        // 3. Cafe / Coffee
        Pattern coffeePattern = Pattern.compile("(?:cà phê|cafe|coffee)[^0-9]*([0-9][0-9.,]*)");
        Matcher coffeeMatcher = coffeePattern.matcher(normalized);
        if (coffeeMatcher.find()) {
            long amount = parseAmount(coffeeMatcher.group(1));
            if (amount > 0) {
                results.add(new ParsedExpenseDto("Cà phê", amount, "cat_food", now, coffeeMatcher.group(0)));
            }
        }

        // 4. Shopping
        Pattern shopPattern = Pattern.compile("(?:siêu thị|mua sắm|shopping)[^0-9]*([0-9][0-9.,]*)");
        Matcher shopMatcher = shopPattern.matcher(normalized);
        if (shopMatcher.find()) {
            long amount = parseAmount(shopMatcher.group(1));
            if (amount > 0) {
                results.add(new ParsedExpenseDto("Mua sắm", amount, "cat_shopping", now, shopMatcher.group(0)));
            }
        }

        // 5. Utilities
        Pattern utilPattern = Pattern.compile("(?:tiền điện|tiền nước|internet|điện thoại)[^0-9]*([0-9][0-9.,]*)");
        Matcher utilMatcher = utilPattern.matcher(normalized);
        if (utilMatcher.find()) {
            long amount = parseAmount(utilMatcher.group(1));
            if (amount > 0) {
                results.add(new ParsedExpenseDto("Tiện ích", amount, "cat_utilities", now, utilMatcher.group(0)));
            }
        }

        // Fallback if none matched but there's an amount
        if (results.isEmpty()) {
            Pattern fallbackPattern = Pattern.compile("([0-9][0-9.,]*)\\s*(?:đồng|đ|vnd|nghìn|k|triệu)?");
            Matcher fm = fallbackPattern.matcher(normalized);
            if (fm.find()) {
                long amount = parseAmount(fm.group(1));
                if (amount > 0) {
                    results.add(new ParsedExpenseDto("Chi tiêu khác", amount, "cat_other", now, fm.group(0)));
                }
            }
        }

        return results;
    }

    private long parseAmount(String raw) {
        if (raw == null) return 0;
        String cleaned = raw.replace(".", "").replace(",", "").trim();
        try {
            long val = Long.parseLong(cleaned);
            if (val > 0 && val < 1000) {
                // E.g. "45k" or entered as 45 -> 45,000 VND
                return val * 1000;
            }
            return val;
        } catch (NumberFormatException e) {
            return 0;
        }
    }
}
