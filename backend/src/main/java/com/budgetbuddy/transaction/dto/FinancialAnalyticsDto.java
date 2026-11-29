package com.budgetbuddy.transaction.dto;

import java.util.List;

public class FinancialAnalyticsDto {

    private long totalSpendingCurrentMonth;
    private long totalBudgetCurrentMonth;
    private long totalWalletBalance;
    private List<MonthlyTrendPoint> monthlyTrend;
    private List<CategoryBreakdownPoint> categoryBreakdown;
    private List<DailySpendPoint> dailyTrendCurrentMonth;

    public FinancialAnalyticsDto() {}

    public FinancialAnalyticsDto(long totalSpendingCurrentMonth, long totalBudgetCurrentMonth,
                                 long totalWalletBalance, List<MonthlyTrendPoint> monthlyTrend,
                                 List<CategoryBreakdownPoint> categoryBreakdown,
                                 List<DailySpendPoint> dailyTrendCurrentMonth) {
        this.totalSpendingCurrentMonth = totalSpendingCurrentMonth;
        this.totalBudgetCurrentMonth = totalBudgetCurrentMonth;
        this.totalWalletBalance = totalWalletBalance;
        this.monthlyTrend = monthlyTrend;
        this.categoryBreakdown = categoryBreakdown;
        this.dailyTrendCurrentMonth = dailyTrendCurrentMonth;
    }

    public long getTotalSpendingCurrentMonth() { return totalSpendingCurrentMonth; }
    public void setTotalSpendingCurrentMonth(long totalSpendingCurrentMonth) { this.totalSpendingCurrentMonth = totalSpendingCurrentMonth; }

    public long getTotalBudgetCurrentMonth() { return totalBudgetCurrentMonth; }
    public void setTotalBudgetCurrentMonth(long totalBudgetCurrentMonth) { this.totalBudgetCurrentMonth = totalBudgetCurrentMonth; }

    public long getTotalWalletBalance() { return totalWalletBalance; }
    public void setTotalWalletBalance(long totalWalletBalance) { this.totalWalletBalance = totalWalletBalance; }

    public List<MonthlyTrendPoint> getMonthlyTrend() { return monthlyTrend; }
    public void setMonthlyTrend(List<MonthlyTrendPoint> monthlyTrend) { this.monthlyTrend = monthlyTrend; }

    public List<CategoryBreakdownPoint> getCategoryBreakdown() { return categoryBreakdown; }
    public void setCategoryBreakdown(List<CategoryBreakdownPoint> categoryBreakdown) { this.categoryBreakdown = categoryBreakdown; }

    public List<DailySpendPoint> getDailyTrendCurrentMonth() { return dailyTrendCurrentMonth; }
    public void setDailyTrendCurrentMonth(List<DailySpendPoint> dailyTrendCurrentMonth) { this.dailyTrendCurrentMonth = dailyTrendCurrentMonth; }

    public static class MonthlyTrendPoint {
        private int year;
        private int month;
        private String label;
        private long spending;
        private long budgetLimit;

        public MonthlyTrendPoint() {}
        public MonthlyTrendPoint(int year, int month, String label, long spending, long budgetLimit) {
            this.year = year;
            this.month = month;
            this.label = label;
            this.spending = spending;
            this.budgetLimit = budgetLimit;
        }

        public int getYear() { return year; }
        public int getMonth() { return month; }
        public String getLabel() { return label; }
        public long getSpending() { return spending; }
        public long getBudgetLimit() { return budgetLimit; }
    }

    public static class CategoryBreakdownPoint {
        private Integer categoryId;
        private String categoryName;
        private long amount;
        private double percentage;

        public CategoryBreakdownPoint() {}
        public CategoryBreakdownPoint(Integer categoryId, String categoryName, long amount, double percentage) {
            this.categoryId = categoryId;
            this.categoryName = categoryName;
            this.amount = amount;
            this.percentage = percentage;
        }

        public Integer getCategoryId() { return categoryId; }
        public String getCategoryName() { return categoryName; }
        public long getAmount() { return amount; }
        public double getPercentage() { return percentage; }
    }

    public static class DailySpendPoint {
        private int day;
        private long amount;

        public DailySpendPoint() {}
        public DailySpendPoint(int day, long amount) {
            this.day = day;
            this.amount = amount;
        }

        public int getDay() { return day; }
        public long getAmount() { return amount; }
    }
}

