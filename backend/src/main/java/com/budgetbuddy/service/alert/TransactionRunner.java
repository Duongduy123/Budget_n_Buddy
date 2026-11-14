package com.budgetbuddy.service.alert;

import java.util.function.Supplier;

/**
 * Strategy interface to execute an action within a dedicated database transaction boundary.
 */
public interface TransactionRunner {

    TransactionRunner NOOP = new TransactionRunner() {
        @Override
        public <T> T runInTransaction(Supplier<T> action) {
            return action.get();
        }
    };

    <T> T runInTransaction(Supplier<T> action);

    default void runInTransaction(Runnable action) {
        runInTransaction(() -> {
            action.run();
            return null;
        });
    }
}
