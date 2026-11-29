package com.budgetbuddy.transaction.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;

public class ParseExpenseImageRequest {

    @NotBlank(message = "Dữ liệu ảnh base64 không được để trống")
    @Schema(description = "Chuỗi mã hóa Base64 của ảnh hóa đơn/biên lai", example = "/9j/4AAQSkZJRg...")
    private String imageBase64;

    @Schema(description = "MIME type của ảnh", example = "image/jpeg")
    private String imageMimeType;

    @Schema(description = "Ghi chú hoặc gợi ý thêm từ người dùng (nếu có)", example = "Hóa đơn ăn tối hôm qua")
    private String hint;

    public ParseExpenseImageRequest() {}

    public ParseExpenseImageRequest(String imageBase64, String imageMimeType, String hint) {
        this.imageBase64 = imageBase64;
        this.imageMimeType = imageMimeType;
        this.hint = hint;
    }

    public String getImageBase64() {
        return imageBase64;
    }

    public void setImageBase64(String imageBase64) {
        this.imageBase64 = imageBase64;
    }

    public String getImageMimeType() {
        return imageMimeType;
    }

    public void setImageMimeType(String imageMimeType) {
        this.imageMimeType = imageMimeType;
    }

    public String getHint() {
        return hint;
    }

    public void setHint(String hint) {
        this.hint = hint;
    }
}
