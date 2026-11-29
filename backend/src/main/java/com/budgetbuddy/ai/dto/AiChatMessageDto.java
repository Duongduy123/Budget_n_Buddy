package com.budgetbuddy.ai.dto;

public class AiChatMessageDto {
    private String role; // "user" or "buddy"
    private String content;
    private String timestamp;

    public AiChatMessageDto() {}

    public AiChatMessageDto(String role, String content, String timestamp) {
        this.role = role;
        this.content = content;
        this.timestamp = timestamp;
    }

    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }

    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }

    public String getTimestamp() { return timestamp; }
    public void setTimestamp(String timestamp) { this.timestamp = timestamp; }
}

