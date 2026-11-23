package com.budgetbuddy.controller;

import com.budgetbuddy.dto.ai.AiBuddyChatRequest;
import com.budgetbuddy.dto.ai.AiBuddyChatResponse;
import com.budgetbuddy.dto.ai.ExecuteActionRequest;
import com.budgetbuddy.entity.DailyPlanEntity;
import com.budgetbuddy.service.ai.AiBuddyService;
import com.budgetbuddy.service.ai.DailyPlanService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/ai/buddy")
@Tag(name = "4. AI Mascot Buddy", description = "Trợ lý AI thông minh: trò chuyện đa lượt, phân tích chi tiêu, gợi ý hành động và lập kế hoạch ngày")
public class AiBuddyController {

    private final AiBuddyService aiBuddyService;
    private final DailyPlanService dailyPlanService;

    public AiBuddyController(AiBuddyService aiBuddyService, DailyPlanService dailyPlanService) {
        this.aiBuddyService = aiBuddyService;
        this.dailyPlanService = dailyPlanService;
    }

    @PostMapping("/chat")
    @Operation(summary = "Gửi tin nhắn trò chuyện với AI Buddy", description = "Hỗ trợ ngữ cảnh đa lượt (multi-turn conversation), phân tích dữ liệu tài chính người dùng và đề xuất các hành động nhanh.")
    @ApiResponse(responseCode = "200", description = "Phản hồi từ AI Buddy kèm action gợi ý")
    public ResponseEntity<AiBuddyChatResponse> chat(@RequestBody AiBuddyChatRequest request) {
        AiBuddyChatResponse response = aiBuddyService.processChat(request);
        return ResponseEntity.ok(response);
    }

    @PostMapping("/execute-action")
    @Operation(summary = "Thực thi hành động gợi ý từ AI Buddy", description = "Thực thi tự động hành động do AI đề xuất như ghi nhận chi tiêu (LOG_EXPENSE), lập kế hoạch ngày (SET_DAILY_PLAN), hoặc cảnh báo.")
    @ApiResponse(responseCode = "200", description = "Kết quả thực thi hành động")
    public ResponseEntity<Map<String, Object>> executeAction(@RequestBody ExecuteActionRequest request) {
        Map<String, Object> result = aiBuddyService.executeAction(request);
        return ResponseEntity.ok(result);
    }

    @GetMapping("/plans")
    @Operation(summary = "Lấy danh sách kế hoạch ngày đã tạo của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách kế hoạch ngày")
    public ResponseEntity<List<DailyPlanEntity>> getPlans(
            @Parameter(description = "ID người dùng", required = true) @RequestParam Integer userId
    ) {
        List<DailyPlanEntity> plans = dailyPlanService.getPlansByUser(userId);
        return ResponseEntity.ok(plans);
    }
}


