package com.budgetbuddy.controller;

import com.budgetbuddy.dto.ai.AiBuddyChatRequest;
import com.budgetbuddy.dto.ai.AiBuddyChatResponse;
import com.budgetbuddy.dto.ai.ExecuteActionRequest;
import com.budgetbuddy.entity.DailyPlanEntity;
import com.budgetbuddy.service.ai.AiBuddyService;
import com.budgetbuddy.service.ai.DailyPlanService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/ai/buddy")
public class AiBuddyController {

    private final AiBuddyService aiBuddyService;
    private final DailyPlanService dailyPlanService;

    public AiBuddyController(AiBuddyService aiBuddyService, DailyPlanService dailyPlanService) {
        this.aiBuddyService = aiBuddyService;
        this.dailyPlanService = dailyPlanService;
    }

    @PostMapping("/chat")
    public ResponseEntity<AiBuddyChatResponse> chat(@RequestBody AiBuddyChatRequest request) {
        AiBuddyChatResponse response = aiBuddyService.processChat(request);
        return ResponseEntity.ok(response);
    }

    @PostMapping("/execute-action")
    public ResponseEntity<Map<String, Object>> executeAction(@RequestBody ExecuteActionRequest request) {
        Map<String, Object> result = aiBuddyService.executeAction(request);
        return ResponseEntity.ok(result);
    }

    @GetMapping("/plans")
    public ResponseEntity<List<DailyPlanEntity>> getPlans(@RequestParam Integer userId) {
        List<DailyPlanEntity> plans = dailyPlanService.getPlansByUser(userId);
        return ResponseEntity.ok(plans);
    }
}

