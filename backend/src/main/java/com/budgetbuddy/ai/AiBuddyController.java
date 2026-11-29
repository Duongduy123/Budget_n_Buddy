package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.ActivityRecommendationRequest;
import com.budgetbuddy.ai.dto.AiBuddyChatRequest;
import com.budgetbuddy.ai.dto.AiBuddyChatResponse;
import com.budgetbuddy.ai.dto.ExecuteActionRequest;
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
@Tag(name = "4. AI Mascot Buddy", description = "Trợ lý AI tài chính cá nhân (RAG), gợi ý chuỗi hoạt động/trò chơi theo ngân sách & lập kế hoạch ngày")
public class AiBuddyController {

    private final AiBuddyService aiBuddyService;
    private final DailyPlanService dailyPlanService;

    public AiBuddyController(AiBuddyService aiBuddyService, DailyPlanService dailyPlanService) {
        this.aiBuddyService = aiBuddyService;
        this.dailyPlanService = dailyPlanService;
    }

    @PostMapping("/chat")
    @Operation(summary = "Gửi tin nhắn trò chuyện với AI Buddy", description = "Hỗ trợ ngữ cảnh đa lượt, RAG tài chính cá nhân và đề xuất hành động.")
    @ApiResponse(responseCode = "200", description = "Phản hồi từ AI Buddy kèm action gợi ý")
    public ResponseEntity<AiBuddyChatResponse> chat(@RequestBody AiBuddyChatRequest request) {
        request.setUserId(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId());
        return ResponseEntity.ok(aiBuddyService.processChat(request));
    }

    @PostMapping("/recommend-activities")
    @Operation(summary = "Gợi ý chuỗi hoạt động & trò chơi nhóm theo ngân sách", description = "Đề xuất chuỗi hoạt động trong nhà / ngoài trời / kết hợp cho nhóm (ví dụ 4 người) phù hợp ngân sách giới hạn và cho phép tạo Event Budget ngay.")
    @ApiResponse(responseCode = "200", description = "Chuỗi hoạt động gợi ý kèm tổng chi phí và nút tạo Event Budget")
    public ResponseEntity<AiBuddyChatResponse> recommendActivities(@RequestBody ActivityRecommendationRequest request) {
        request.setUserId(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId());
        return ResponseEntity.ok(aiBuddyService.recommendGroupActivities(request));
    }

    @PostMapping("/execute-action")
    @Operation(summary = "Thực thi hành động gợi ý từ AI Buddy", description = "Hỗ trợ CREATE_TRANSACTION, SAVE_PLAN, và CREATE_EVENT_BUDGET.")
    @ApiResponse(responseCode = "200", description = "Kết quả thực thi hành động")
    public ResponseEntity<Map<String, Object>> executeAction(@RequestBody ExecuteActionRequest request) {
        request.setUserId(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId());
        return ResponseEntity.ok(aiBuddyService.executeAction(request));
    }

    @GetMapping("/plans")
    @Operation(summary = "Lấy danh sách kế hoạch ngày đã tạo của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách kế hoạch ngày")
    public ResponseEntity<List<DailyPlanEntity>> getPlans(
            @Parameter(description = "Legacy parameter; actor comes from authentication") @RequestParam(required = false) Integer userId
    ) {
        return ResponseEntity.ok(dailyPlanService.getPlansByUser(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId()));
    }

    @GetMapping("/plans/day")
    public DailyPlanService.Detail planDay(@RequestParam @org.springframework.format.annotation.DateTimeFormat(iso=org.springframework.format.annotation.DateTimeFormat.ISO.DATE) java.time.LocalDate date) {
        return dailyPlanService.detail(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId(),date);
    }

    @GetMapping("/plans/by-request-key/{key}")
    public DailyPlanService.Receipt planReceipt(@PathVariable String key) {
        return dailyPlanService.receipt(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId(),key);
    }
}
