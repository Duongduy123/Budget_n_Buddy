package com.budgetbuddy.transaction;

import com.budgetbuddy.transaction.dto.ParseExpenseImageRequest;
import com.budgetbuddy.transaction.dto.ParseExpenseRequest;
import com.budgetbuddy.transaction.dto.ParsedExpenseDto;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/expenses")
@Tag(name = "9. Natural Language Expense Parser", description = "Phân tích cú pháp chi tiêu tự nhiên bằng ngôn ngữ tiếng Việt (NLP rule-based parser)")
public class ExpenseParserController {

    private final ExpenseParserService expenseParserService;

    public ExpenseParserController(ExpenseParserService expenseParserService) {
        this.expenseParserService = expenseParserService;
    }

    @PostMapping("/parse")
    @Operation(summary = "Phân tích câu văn chi tiêu tự nhiên thành giao dịch", description = "Ví dụ: 'Ăn trưa phở bò 45k, cafe 25k' sẽ được trích xuất thành 2 khoản chi với số tiền, tên và danh mục tương ứng.")
    @ApiResponse(responseCode = "200", description = "Danh sách chi tiêu đã trích xuất")
    public ResponseEntity<List<ParsedExpenseDto>> parseExpenses(@Valid @RequestBody ParseExpenseRequest request) {
        List<ParsedExpenseDto> parsed = expenseParserService.parseExpenses(request.getText());
        return ResponseEntity.ok(parsed);
    }

    @PostMapping("/parse-image")
    @ApiResponse(responseCode = "422", description = "NO_EXPENSE: no readable expense found")
    @ApiResponse(responseCode = "400", description = "INVALID_IMAGE")
    @ApiResponse(responseCode = "413", description = "IMAGE_TOO_LARGE")
    @ApiResponse(responseCode = "502", description = "INVALID_MODEL_OUTPUT")
    @ApiResponse(responseCode = "503", description = "AI_UNAVAILABLE")
    @ApiResponse(responseCode = "504", description = "AI_TIMEOUT")
    @Operation(summary = "Trích xuất chi tiêu từ hình ảnh hóa đơn/biên lai (Multimodal AI)",
               description = "Đọc hình ảnh hóa đơn mua hàng, phiếu thanh toán, hoặc ảnh chuyển khoản ngân hàng (chuỗi Base64) để tự động trích xuất các khoản chi tiêu.")
    @ApiResponse(responseCode = "200", description = "Danh sách chi tiêu đã trích xuất từ hóa đơn")
    public ResponseEntity<List<ParsedExpenseDto>> parseExpenseImage(@Valid @RequestBody ParseExpenseImageRequest request) {
        List<ParsedExpenseDto> parsed = expenseParserService.parseExpenseImage(
                request.getImageBase64(),
                request.getImageMimeType(),
                request.getHint()
        );
        return ResponseEntity.ok(parsed);
    }
}

