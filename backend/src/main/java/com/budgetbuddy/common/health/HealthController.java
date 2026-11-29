package com.budgetbuddy.common.health;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDateTime;
import java.util.Map;

@RestController
@RequestMapping("/api")
@Tag(name = "10. System Health & Diagnostics", description = "Kiểm tra trạng thái hoạt động của hệ thống backend")
public class HealthController {

    @GetMapping("/health")
    @Operation(summary = "Kiểm tra sức khỏe hệ thống (Health Check)", description = "Trả về trạng thái UP, thông tin service và timestamp hiện tại.")
    public ResponseEntity<Map<String, Object>> health() {
        return ResponseEntity.ok(Map.of(
                "status", "UP",
                "service", "Budget&Buddy Backend MVP",
                "timestamp", LocalDateTime.now().toString()
        ));
    }
}

