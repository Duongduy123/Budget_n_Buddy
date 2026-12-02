package com.budgetbuddy.common.exception;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.Map;
import java.util.NoSuchElementException;

@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(com.budgetbuddy.ai.PlanConflictException.class)
    public ResponseEntity<Map<String,Object>> handlePlanConflict(com.budgetbuddy.ai.PlanConflictException ex) {
        return ResponseEntity.status(409).body(Map.of("status",409,"code",ex.code(),"message",ex.getMessage()));
    }

    @ExceptionHandler(com.budgetbuddy.transaction.ExpenseImageException.class)
    public ResponseEntity<Map<String, Object>> handleExpenseImage(com.budgetbuddy.transaction.ExpenseImageException ex) {
        return ResponseEntity.status(ex.status()).body(Map.of(
                "status", ex.status(), "code", ex.code(), "message", ex.getMessage(), "retryable", ex.retryable()));
    }

    @ExceptionHandler(org.springframework.http.converter.HttpMessageNotReadableException.class)
    public ResponseEntity<Map<String, Object>> handleUnreadableBody(org.springframework.http.converter.HttpMessageNotReadableException ex) {
        for (Throwable cause = ex; cause != null; cause = cause.getCause()) {
            if (cause instanceof com.budgetbuddy.transaction.GroupFinanceDisabledException) {
                return ResponseEntity.status(409).body(Map.of("status",409,"code","GROUP_FINANCE_NOT_ENABLED",
                        "message","Standalone group finance is not enabled"));
            }
        }
        return ResponseEntity.badRequest().body(Map.of("status", 400, "message", "Invalid request body or monetary amount"));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<Map<String, Object>> handleValidationExceptions(MethodArgumentNotValidException ex) {
        if (ex.getBindingResult().getTarget() instanceof com.budgetbuddy.transaction.dto.ParseExpenseImageRequest) {
            return ResponseEntity.badRequest().body(Map.of("status",400,"code","INVALID_IMAGE",
                    "message","Please select a valid image before submitting", "retryable",false));
        }
        Map<String, String> errors = new HashMap<>();
        for (FieldError error : ex.getBindingResult().getFieldErrors()) {
            errors.put(error.getField(), error.getDefaultMessage());
        }

        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", HttpStatus.BAD_REQUEST.value());
        body.put("error", "Validation Failed");
        body.put("details", errors);

        if (!errors.isEmpty()) {
            body.put("message", errors.values().iterator().next());
        }

        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(body);
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, Object>> handleIllegalArgumentException(IllegalArgumentException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", HttpStatus.BAD_REQUEST.value());
        body.put("error", ex.getMessage());
        body.put("message", ex.getMessage());
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(body);
    }

    @ExceptionHandler(NoSuchElementException.class)
    public ResponseEntity<Map<String, Object>> handleNotFoundException(NoSuchElementException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", HttpStatus.NOT_FOUND.value());
        body.put("error", ex.getMessage());
        body.put("message", ex.getMessage());
        return ResponseEntity.status(HttpStatus.NOT_FOUND).body(body);
    }

    @ExceptionHandler(SecurityException.class)
    public ResponseEntity<Map<String, Object>> handleSecurityException(SecurityException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", HttpStatus.FORBIDDEN.value());
        body.put("error", ex.getMessage());
        body.put("message", ex.getMessage());
        return ResponseEntity.status(HttpStatus.FORBIDDEN).body(body);
    }

    @ExceptionHandler(IllegalStateException.class)
    public ResponseEntity<Map<String, Object>> handleIllegalStateException(IllegalStateException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", HttpStatus.CONFLICT.value());
        body.put("error", ex.getMessage());
        body.put("message", ex.getMessage());
        return ResponseEntity.status(HttpStatus.CONFLICT).body(body);
    }

    @ExceptionHandler(org.springframework.dao.DataIntegrityViolationException.class)
    public ResponseEntity<Map<String, Object>> handleDataIntegrityViolationException(org.springframework.dao.DataIntegrityViolationException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", HttpStatus.CONFLICT.value());
        body.put("error", "Data conflict: resource already exists or constraint violated");
        body.put("code", "RESOURCE_CONFLICT");
        body.put("message", "The resource conflicts with existing or referenced data");
        return ResponseEntity.status(HttpStatus.CONFLICT).body(body);
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, Object>> handleResponseStatusException(ResponseStatusException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", ex.getStatusCode().value());
        if(ex.getReason()!=null && java.util.Set.of("GROUP_FINANCE_NOT_ENABLED","INVALID_SCOPE","GROUP_ARCHIVED","FINANCIAL_SCOPE_CHANGED").contains(ex.getReason()))body.put("code",ex.getReason());
        body.put("error", ex.getReason());
        body.put("message", ex.getReason());
        return ResponseEntity.status(ex.getStatusCode()).body(body);
    }

    private static final org.slf4j.Logger log = org.slf4j.LoggerFactory.getLogger(GlobalExceptionHandler.class);

    /**
     * Framework-raised client errors (415 unsupported media type, 405 method, 400 missing parameter/part or type
     * mismatch, 413 upload too large, 404 unknown route) must keep their real status instead of becoming 500.
     * Bodies keep the existing {timestamp,status,error,message} shape; nothing from the request is echoed.
     */
    @ExceptionHandler(Exception.class)
    public ResponseEntity<Map<String, Object>> handleGeneralException(Exception ex) {
        if (ex instanceof org.springframework.web.multipart.MaxUploadSizeExceededException) {
            return clientError(HttpStatus.PAYLOAD_TOO_LARGE, "PAYLOAD_TOO_LARGE", "Uploaded content is too large", null);
        }
        if (ex instanceof org.springframework.web.ErrorResponse errorResponse) {
            HttpStatus status = HttpStatus.resolve(errorResponse.getStatusCode().value());
            if (status != null && status.is4xxClientError()) {
                return clientError(status, null, status.getReasonPhrase(), errorResponse.getHeaders());
            }
        }
        if (ex instanceof org.springframework.beans.TypeMismatchException) {
            return clientError(HttpStatus.BAD_REQUEST, null, "Invalid parameter value", null);
        }
        if (ex instanceof org.springframework.web.multipart.MultipartException) {
            return clientError(HttpStatus.BAD_REQUEST, null, "Invalid multipart request", null);
        }
        // Unexpected server fault: keep the opaque response but leave a trace (class + message only, no request data).
        log.error("Unhandled exception {}: {}", ex.getClass().getName(), ex.getMessage(), ex);
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", HttpStatus.INTERNAL_SERVER_ERROR.value());
        body.put("error", "Internal Server Error");
        body.put("message", "An unexpected error occurred");
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(body);
    }

    private static ResponseEntity<Map<String, Object>> clientError(HttpStatus status, String code, String message,
                                                                   org.springframework.http.HttpHeaders headers) {
        Map<String, Object> body = new HashMap<>();
        body.put("timestamp", LocalDateTime.now());
        body.put("status", status.value());
        if (code != null) body.put("code", code);
        body.put("error", message);
        body.put("message", message);
        ResponseEntity.BodyBuilder builder = ResponseEntity.status(status);
        if (headers != null && !headers.isEmpty()) builder.headers(headers);
        return builder.body(body);
    }
}
