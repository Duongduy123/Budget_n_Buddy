package com.budgetbuddy.service.alert;

import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.function.Supplier;

/**
 * Spring-managed transaction runner executing actions inside Propagation.REQUIRES_NEW transactions.
 */
@Component
public class SpringTransactionRunner implements TransactionRunner {

    @Override
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public <T> T runInTransaction(Supplier<T> action) {
        return action.get();
    }
}

