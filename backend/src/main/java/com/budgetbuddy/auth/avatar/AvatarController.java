package com.budgetbuddy.auth.avatar;

import com.budgetbuddy.auth.dto.AuthResponse;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

/**
 * Current-user avatar. Only the authenticated user can change their own avatar (the user id comes from the
 * authenticated principal, never from the request). Session-cookie callers need the CSRF header like every other
 * write; a valid Bearer credential is exempt. The mapping deliberately has no {@code consumes} so a non-multipart
 * request gets the avatar error body (400 INVALID_IMAGE) instead of a generic 415/500.
 */
@RestController
@RequestMapping("/api/auth/me/avatar")
@Tag(name = "1. Authentication & Profile")
public class AvatarController {
    private final AvatarService avatars;

    public AvatarController(AvatarService avatars) {
        this.avatars = avatars;
    }

    @PostMapping
    @Operation(summary = "Tải ảnh đại diện (multipart)",
            description = "Multipart field `file`: JPEG, PNG or WebP, at most 5 MiB and 4096x4096 px. The image is validated from its real bytes and "
                    + "stored in Cloudinary under a server-generated id. Returns the same user object as GET /api/auth/me. "
                    + "503 AVATAR_STORAGE_NOT_CONFIGURED when Cloudinary is not configured; 502 AVATAR_UPLOAD_FAILED when the storage rejects the upload "
                    + "(the current avatar is unchanged).",
            requestBody = @io.swagger.v3.oas.annotations.parameters.RequestBody(content = @Content(mediaType = MediaType.MULTIPART_FORM_DATA_VALUE,
                    schema = @Schema(type = "object", requiredProperties = {"file"}, description = "Part `file`: binary image"))))
    @ApiResponse(responseCode = "200", description = "Updated user with the new avatarUrl")
    @ApiResponse(responseCode = "400", description = "INVALID_IMAGE")
    @ApiResponse(responseCode = "413", description = "IMAGE_TOO_LARGE")
    @ApiResponse(responseCode = "502", description = "AVATAR_UPLOAD_FAILED")
    @ApiResponse(responseCode = "503", description = "AVATAR_STORAGE_NOT_CONFIGURED")
    public ResponseEntity<AuthResponse.UserDto> upload(@RequestParam("file") MultipartFile file) {
        return ResponseEntity.ok(avatars.replace(AuthenticatedUserResolver.currentUserId(), file));
    }

    @DeleteMapping
    @Operation(summary = "Xóa ảnh đại diện", description = "Clears the avatar (idempotent) and then deletes the stored asset. Returns the updated user (avatarUrl = null).")
    @ApiResponse(responseCode = "200", description = "Updated user")
    public ResponseEntity<AuthResponse.UserDto> remove() {
        return ResponseEntity.ok(avatars.remove(AuthenticatedUserResolver.currentUserId()));
    }
}
