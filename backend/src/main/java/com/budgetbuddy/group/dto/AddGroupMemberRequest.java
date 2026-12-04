package com.budgetbuddy.group.dto;

/** Provide either an email (preferred) or a userId of an existing account. */
public record AddGroupMemberRequest(Integer userId, String email) {}
