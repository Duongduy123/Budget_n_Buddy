package com.budgetbuddy.group.dto;

import com.budgetbuddy.event.dto.TripDto;
import java.util.List;

public record GroupDetailDto(Integer id, String name, Integer createdBy, String myRole,
                             List<GroupMemberDto> members, List<TripDto> events) {}
