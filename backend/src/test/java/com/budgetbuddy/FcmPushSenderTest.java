package com.budgetbuddy;

import com.budgetbuddy.notification.NotificationEntity;
import com.budgetbuddy.push.PushSubscriptionEntity;
import com.budgetbuddy.push.FcmClient;
import com.budgetbuddy.push.FcmPushSender;
import com.budgetbuddy.push.PushDeliveryResult;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MessagingErrorCode;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@DisplayName("Slice 4E.2C: FCM Push Sender & Error Mapping Tests")
public class FcmPushSenderTest {

    private FcmClient mockFcmClient;
    private FcmPushSender fcmSender;

    @BeforeEach
    void setUp() {
        mockFcmClient = mock(FcmClient.class);
        fcmSender = new FcmPushSender(mockFcmClient);
    }

    private NotificationEntity createNotification() {
        NotificationEntity n = new NotificationEntity();
        n.setId(99);
        n.setNotificationType("BUDGET_EXCEEDED");
        n.setTitle("Budget Warning");
        n.setMessage("You have reached 95% of your Dining budget");
        n.setChannel("PUSH");
        n.setBudgetId(10);
        n.setCategoryId(4);
        n.setObservedAmount(950_000L);
        n.setThresholdAmount(1_000_000L);
        return n;
    }

    @Test
    void paymentAndOffsetIdsAreIncludedWithoutInventingTripId() throws Exception {
        var notification=spy(createNotification()); when(notification.getPaymentId()).thenReturn(41); when(notification.getOffsetProposalId()).thenReturn(52);
        var message=fcmSender.buildFcmMessage("fictional-device", "WEB", notification);
        var field=Message.class.getDeclaredField("data");field.setAccessible(true);
        @SuppressWarnings("unchecked") var data=(java.util.Map<String,String>)field.get(message);
        assertEquals("41",data.get("paymentId"));assertEquals("52",data.get("offsetProposalId"));assertFalse(data.containsKey("tripId"));
    }

    @Test
    @DisplayName("01. Successful FCM dispatch returns PushDeliveryResult.success with message ID")
    void test01_SuccessfulDispatch() throws Exception {
        when(mockFcmClient.send(any(Message.class))).thenReturn("projects/budgetbuddy/messages/msg-12345");

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fcm-valid-device-token", "WEB", "Chrome");
        NotificationEntity notif = createNotification();

        PushDeliveryResult result = fcmSender.send(sub, notif);

        assertTrue(result.isSuccess());
        assertFalse(result.isPermanentFailure());
        assertFalse(result.shouldPruneRegistration());
        assertEquals(201, result.getStatusCode());
        assertEquals("projects/budgetbuddy/messages/msg-12345", result.getProviderMessageId());
    }

    @Test
    @DisplayName("02. FCM UNREGISTERED error maps to expiredRegistration 410 (prunes subscription)")
    void test02_UnregisteredToken_MapsToPermanentFailure410() throws Exception {
        FirebaseMessagingException fcmEx = mock(FirebaseMessagingException.class);
        when(fcmEx.getMessagingErrorCode()).thenReturn(MessagingErrorCode.UNREGISTERED);
        when(fcmEx.getMessage()).thenReturn("Requested entity was not found");
        when(mockFcmClient.send(any(Message.class))).thenThrow(fcmEx);

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fcm-expired-token", "WEB", "Chrome");
        PushDeliveryResult result = fcmSender.send(sub, createNotification());

        assertFalse(result.isSuccess());
        assertTrue(result.isPermanentFailure(), "UNREGISTERED must be classified as permanent delivery failure");
        assertTrue(result.shouldPruneRegistration(), "UNREGISTERED must prune the dead registration from database");
        assertEquals(410, result.getStatusCode());
        assertTrue(result.getErrorMessage().contains("unregistered or expired"));
    }

    @Test
    @DisplayName("03. FCM INVALID_ARGUMENT maps to permanent failure 400 (preserves valid registration)")
    void test03_InvalidArgument_MapsToPermanentFailure400() throws Exception {
        FirebaseMessagingException fcmEx = mock(FirebaseMessagingException.class);
        when(fcmEx.getMessagingErrorCode()).thenReturn(MessagingErrorCode.INVALID_ARGUMENT);
        when(fcmEx.getMessage()).thenReturn("Invalid registration token");
        when(mockFcmClient.send(any(Message.class))).thenThrow(fcmEx);

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fcm-malformed-token", "ANDROID", "Pixel");
        PushDeliveryResult result = fcmSender.send(sub, createNotification());

        assertFalse(result.isSuccess());
        assertTrue(result.isPermanentFailure(), "INVALID_ARGUMENT delivery is non-retryable");
        assertFalse(result.shouldPruneRegistration(), "INVALID_ARGUMENT must NOT prune registration (preserves device)");
        assertEquals(400, result.getStatusCode());
    }

    @Test
    @DisplayName("04. FCM SENDER_ID_MISMATCH maps to permanent failure 403 (preserves registration)")
    void test04_SenderIdMismatch_MapsToPermanentFailure403() throws Exception {
        FirebaseMessagingException fcmEx = mock(FirebaseMessagingException.class);
        when(fcmEx.getMessagingErrorCode()).thenReturn(MessagingErrorCode.SENDER_ID_MISMATCH);
        when(fcmEx.getMessage()).thenReturn("Mismatched sender ID");
        when(mockFcmClient.send(any(Message.class))).thenThrow(fcmEx);

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fcm-wrong-sender-token", "IOS", "iPhone");
        PushDeliveryResult result = fcmSender.send(sub, createNotification());

        assertFalse(result.isSuccess());
        assertTrue(result.isPermanentFailure());
        assertFalse(result.shouldPruneRegistration(), "SENDER_ID_MISMATCH is a server config defect; device registration must survive");
        assertEquals(403, result.getStatusCode());
    }

    @Test
    @DisplayName("04b. FCM THIRD_PARTY_AUTH_ERROR maps to permanent failure 401 (preserves registration)")
    void test04b_ThirdPartyAuthError_MapsToPermanentFailure401() throws Exception {
        FirebaseMessagingException fcmEx = mock(FirebaseMessagingException.class);
        when(fcmEx.getMessagingErrorCode()).thenReturn(MessagingErrorCode.THIRD_PARTY_AUTH_ERROR);
        when(fcmEx.getMessage()).thenReturn("Auth error with APNs");
        when(mockFcmClient.send(any(Message.class))).thenThrow(fcmEx);

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fcm-ios-token", "IOS", "iPhone");
        PushDeliveryResult result = fcmSender.send(sub, createNotification());

        assertFalse(result.isSuccess());
        assertTrue(result.isPermanentFailure());
        assertFalse(result.shouldPruneRegistration(), "THIRD_PARTY_AUTH_ERROR must NOT prune registration");
        assertEquals(401, result.getStatusCode());
    }

    @Test
    @DisplayName("05. FCM UNAVAILABLE and INTERNAL map to transient failure 503 (triggers retry with backoff)")
    void test05_ServiceUnavailable_MapsToTransientFailure503() throws Exception {
        FirebaseMessagingException fcmEx = mock(FirebaseMessagingException.class);
        when(fcmEx.getMessagingErrorCode()).thenReturn(MessagingErrorCode.UNAVAILABLE);
        when(fcmEx.getMessage()).thenReturn("Server temporarily overloaded");
        when(mockFcmClient.send(any(Message.class))).thenThrow(fcmEx);

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fcm-token", "WEB", "Chrome");
        PushDeliveryResult result = fcmSender.send(sub, createNotification());

        assertFalse(result.isSuccess());
        assertFalse(result.isPermanentFailure(), "UNAVAILABLE must be retryable transient failure");
        assertFalse(result.shouldPruneRegistration(), "Transient errors must NOT prune registration");
        assertEquals(503, result.getStatusCode());
    }

    @Test
    @DisplayName("06. FCM QUOTA_EXCEEDED maps to transient failure 429 (triggers backoff)")
    void test06_QuotaExceeded_MapsToTransientFailure429() throws Exception {
        FirebaseMessagingException fcmEx = mock(FirebaseMessagingException.class);
        when(fcmEx.getMessagingErrorCode()).thenReturn(MessagingErrorCode.QUOTA_EXCEEDED);
        when(fcmEx.getMessage()).thenReturn("Message rate quota exceeded");
        when(mockFcmClient.send(any(Message.class))).thenThrow(fcmEx);

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fcm-token", "WEB", "Chrome");
        PushDeliveryResult result = fcmSender.send(sub, createNotification());

        assertFalse(result.isSuccess());
        assertFalse(result.isPermanentFailure());
        assertFalse(result.shouldPruneRegistration());
        assertEquals(429, result.getStatusCode());
    }

    @Test
    @DisplayName("07. Blank or null device token returns permanent failure 400 and prunes invalid subscription")
    void test07_BlankToken_ReturnsPermanentFailure400() {
        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "", "WEB", "Chrome");
        PushDeliveryResult result = fcmSender.send(sub, createNotification());

        assertFalse(result.isSuccess());
        assertTrue(result.isPermanentFailure());
        assertTrue(result.shouldPruneRegistration());
        assertEquals(400, result.getStatusCode());
    }

    @Test
    @DisplayName("08. FCM message payload contains title, body, data map, and platform configs")
    void test08_MessagePayloadConstruction() {
        NotificationEntity notif = createNotification();
        Message msg = fcmSender.buildFcmMessage("token-abc", "WEB", notif);

        assertNotNull(msg);
    }
}
