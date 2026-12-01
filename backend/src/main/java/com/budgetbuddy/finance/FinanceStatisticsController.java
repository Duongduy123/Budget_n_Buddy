package com.budgetbuddy.finance;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/finance")
public class FinanceStatisticsController {
    private final FinanceStatisticsService service;

    public FinanceStatisticsController(FinanceStatisticsService service) { this.service = service; }

    /** Authenticated actor only; there is deliberately no userId parameter. */
    @GetMapping("/statistics")
    public FinanceStatisticsDto statistics(@RequestParam(required = false) Integer year,
                                           @RequestParam(required = false) Integer month) {
        return service.statistics(AuthenticatedUserResolver.currentUserId(), year, month);
    }
}
