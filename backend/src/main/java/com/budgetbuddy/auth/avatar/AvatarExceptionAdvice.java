package com.budgetbuddy.auth.avatar;

import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.multipart.MultipartException;
import org.springframework.web.multipart.support.MissingServletRequestPartException;

import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Error bodies for the avatar endpoint: {status, code, message}. Multipart exceptions only occur on multipart
 * requests (the avatar upload is the only multipart endpoint), so handling them globally changes nothing else.
 */
@RestControllerAdvice
@Order(Ordered.HIGHEST_PRECEDENCE)
public class AvatarExceptionAdvice {

    @ExceptionHandler(AvatarException.class)
    public ResponseEntity<Map<String, Object>> avatar(AvatarException e) {
        return body(e.status(), e.code(), e.getMessage());
    }

    @ExceptionHandler(MaxUploadSizeExceededException.class)
    public ResponseEntity<Map<String, Object>> tooLarge(MaxUploadSizeExceededException e) {
        AvatarException a = AvatarException.tooLarge();
        return body(a.status(), a.code(), a.getMessage());
    }

    @ExceptionHandler({MissingServletRequestPartException.class, MultipartException.class})
    public ResponseEntity<Map<String, Object>> notMultipart(Exception e) {
        return body(400, "INVALID_IMAGE", "Send the image as multipart/form-data in the part named 'file'");
    }

    private static ResponseEntity<Map<String, Object>> body(int status, String code, String message) {
        Map<String, Object> b = new LinkedHashMap<>();
        b.put("timestamp", LocalDateTime.now());
        b.put("status", status);
        b.put("code", code);
        b.put("error", code);
        b.put("message", message);
        return ResponseEntity.status(status).body(b);
    }
}
