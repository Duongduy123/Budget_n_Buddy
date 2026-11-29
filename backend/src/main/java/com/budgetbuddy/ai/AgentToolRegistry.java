package com.budgetbuddy.ai;

import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Registry of Gemini Function Calling declarations for the Budget&Buddy AI Agent.
 * Explicitly defines the Agent's allowed tools, parameter schemas, and boundaries.
 */
@Component
public class AgentToolRegistry {

    /**
     * Returns the list of function declarations formatted for Gemini's
     * {@code tools[0].function_declarations} payload.
     */
    public List<Map<String, Object>> getFunctionDeclarations() {
        return List.of(
                tool(
                        "get_wallets",
                        "Lấy danh sách các ví hiện có của người dùng (tên ví, loại ví, số dư hiện tại).",
                        Map.of(),
                        List.of()
                ),
                tool(
                        "get_spending_summary",
                        "Xem tổng chi tiêu và phân bổ theo danh mục của người dùng trong một tháng/năm.",
                        Map.of(
                                "year", prop("INTEGER", "Năm cần xem (ví dụ: 2026). Mặc định năm hiện tại nếu không truyền."),
                                "month", prop("INTEGER", "Tháng cần xem (1-12). Mặc định tháng hiện tại nếu không truyền.")
                        ),
                        List.of()
                ),
                tool(
                        "get_monthly_budget",
                        "Kiểm tra hạn mức ngân sách tháng của người dùng.",
                        Map.of(
                                "year", prop("INTEGER", "Năm cần xem (ví dụ: 2026)."),
                                "month", prop("INTEGER", "Tháng cần xem (1-12).")
                        ),
                        List.of()
                ),
                tool(
                        "get_event_budgets",
                        "Lấy danh sách các Event Budget (ngân sách nhóm/chuyến đi/sự kiện) mà người dùng đang tham gia.",
                        Map.of(),
                        List.of()
                ),
                tool(
                        "search_activities",
                        "Tìm kiếm các hoạt động, trò chơi, địa điểm ăn uống phù hợp ngân sách và số lượng người trong nhóm.",
                        Map.of(
                                "total_budget", prop("INTEGER", "Tổng ngân sách dự kiến (VND, ví dụ: 600000)."),
                                "group_size", prop("INTEGER", "Số người trong nhóm (ví dụ: 4)."),
                                "setting", prop("STRING", "Không gian: INDOOR (trong nhà), OUTDOOR (ngoài trời), hoặc ANY (bất kỳ)."),
                                "preferences", prop("STRING", "Sở thích hoặc từ khóa (ví dụ: board game, cầu lông, ăn uống).")
                        ),
                        List.of("total_budget", "group_size")
                ),
                tool(
                        "create_transaction",
                        "Tạo một khoản chi tiêu mới cho người dùng. Chỉ gọi khi người dùng yêu cầu ghi/tạo chi tiêu.",
                        Map.of(
                                "title", prop("STRING", "Tên khoản chi tiêu (ví dụ: Ăn trưa, Cafe)."),
                                "amount", prop("INTEGER", "Số tiền VND nguyên dương (tối đa 100.000.000)."),
                                "category_name", prop("STRING", "Tên danh mục: Ăn uống, Giải trí, Di chuyển, Mua sắm, Sức khỏe, Khác."),
                                "note", prop("STRING", "Ghi chú thêm (tùy chọn)."),
                                "wallet_name", prop("STRING", "Tên ví để trừ tiền (tùy chọn, ví dụ: Ví tiền mặt, MoMo).")
                        ),
                        List.of("title", "amount", "category_name")
                ),
                tool(
                        "create_event_budget",
                        "Tạo một Event Budget mới để theo dõi chi tiêu nhóm cho sự kiện/buổi đi chơi.",
                        Map.of(
                                "name", prop("STRING", "Tên sự kiện / buổi đi chơi."),
                                "total_limit", prop("INTEGER", "Tổng hạn mức ngân sách VND nguyên dương."),
                                "start_date", prop("STRING", "Ngày bắt đầu (YYYY-MM-DD)."),
                                "end_date", prop("STRING", "Ngày kết thúc (YYYY-MM-DD).")
                        ),
                        List.of("name", "total_limit")
                ),
                tool(
                        "transfer_wallet",
                        "Chuyển tiền giữa hai ví của người dùng.",
                        Map.of(
                                "from_wallet_name", prop("STRING", "Tên ví nguồn."),
                                "to_wallet_name", prop("STRING", "Tên ví đích."),
                                "amount", prop("INTEGER", "Số tiền cần chuyển (VND nguyên dương).")
                        ),
                        List.of("from_wallet_name", "to_wallet_name", "amount")
                )
        );
    }

    private Map<String, Object> tool(String name, String description,
                                     Map<String, Object> properties, List<String> required) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("type", "OBJECT");
        params.put("properties", properties);
        if (required != null && !required.isEmpty()) {
            params.put("required", required);
        }

        Map<String, Object> decl = new LinkedHashMap<>();
        decl.put("name", name);
        decl.put("description", description);
        decl.put("parameters", params);
        return decl;
    }

    private Map<String, Object> prop(String type, String description) {
        return Map.of("type", type, "description", description);
    }
}
