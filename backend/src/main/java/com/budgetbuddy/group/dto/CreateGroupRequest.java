package com.budgetbuddy.group.dto;

import jakarta.validation.constraints.NotBlank;

public record CreateGroupRequest(@NotBlank(message = "Group name cannot be blank") String name) {}
