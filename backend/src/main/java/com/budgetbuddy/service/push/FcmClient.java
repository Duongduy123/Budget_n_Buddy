package com.budgetbuddy.service.push;

import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;

public interface FcmClient {
    String send(Message message) throws FirebaseMessagingException;
}
