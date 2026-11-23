package com.budgetbuddy.service.push;

import com.google.firebase.FirebaseApp;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

@Component
public class DefaultFcmClient implements FcmClient {

    private final FirebaseApp firebaseApp;

    public DefaultFcmClient(@Autowired(required = false) FirebaseApp firebaseApp) {
        this.firebaseApp = firebaseApp;
    }

    @Override
    public String send(Message message) throws FirebaseMessagingException {
        if (firebaseApp == null) {
            throw new IllegalStateException("FirebaseApp is not configured or initialized in this environment");
        }
        return FirebaseMessaging.getInstance(firebaseApp).send(message);
    }
}
