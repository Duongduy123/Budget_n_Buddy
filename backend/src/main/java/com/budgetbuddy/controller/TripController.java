package com.budgetbuddy.controller;

import com.budgetbuddy.dto.SplitSummaryDto;
import com.budgetbuddy.dto.TripDto;
import com.budgetbuddy.dto.TripExpenseDto;
import com.budgetbuddy.service.TripService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/trips")
public class TripController {

    private final TripService tripService;

    public TripController(TripService tripService) {
        this.tripService = tripService;
    }

    @GetMapping
    public ResponseEntity<List<TripDto>> getTrips(@RequestParam String userId) {
        return ResponseEntity.ok(tripService.getTrips(userId));
    }

    @GetMapping("/{id}")
    public ResponseEntity<TripDto> getTripById(@PathVariable String id) {
        TripDto trip = tripService.getTripById(id);
        if (trip == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(trip);
    }

    @PostMapping
    public ResponseEntity<TripDto> createTrip(@RequestBody TripDto dto) {
        return ResponseEntity.ok(tripService.createOrUpdateTrip(dto));
    }

    @PutMapping("/{id}")
    public ResponseEntity<TripDto> updateTrip(@PathVariable String id, @RequestBody TripDto dto) {
        dto.setId(id);
        return ResponseEntity.ok(tripService.createOrUpdateTrip(dto));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deleteTrip(@PathVariable String id) {
        tripService.deleteTrip(id);
        return ResponseEntity.noContent().build();
    }

    // --- Trip Expenses & Splitwise ---

    @GetMapping("/{tripId}/expenses")
    public ResponseEntity<List<TripExpenseDto>> getTripExpenses(@PathVariable String tripId) {
        return ResponseEntity.ok(tripService.getTripExpenses(tripId));
    }

    @PostMapping("/{tripId}/expenses")
    public ResponseEntity<TripExpenseDto> addTripExpense(@PathVariable String tripId, @RequestBody TripExpenseDto dto) {
        return ResponseEntity.ok(tripService.addExpense(tripId, dto));
    }

    @PutMapping("/{tripId}/expenses/{expenseId}")
    public ResponseEntity<TripExpenseDto> updateTripExpense(@PathVariable String tripId, @PathVariable String expenseId, @RequestBody TripExpenseDto dto) {
        return ResponseEntity.ok(tripService.updateExpense(tripId, expenseId, dto));
    }

    @DeleteMapping("/{tripId}/expenses/{expenseId}")
    public ResponseEntity<Void> deleteTripExpense(@PathVariable String tripId, @PathVariable String expenseId) {
        tripService.deleteExpense(expenseId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/{tripId}/split-summary")
    public ResponseEntity<SplitSummaryDto> getSplitSummary(@PathVariable String tripId) {
        return ResponseEntity.ok(tripService.calculateSplitSummary(tripId));
    }
}
