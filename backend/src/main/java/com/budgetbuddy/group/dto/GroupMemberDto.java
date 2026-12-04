package com.budgetbuddy.group.dto;

import java.time.LocalDateTime;

public record GroupMemberDto(Integer userId, String name, String email, String role, boolean isOwner, LocalDateTime joinedAt) {}
