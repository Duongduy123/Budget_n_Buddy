package com.budgetbuddy.auth.avatar;

/** Used when CLOUDINARY_* variables are missing: every upload is explicitly refused (503), nothing is fabricated. */
public final class UnconfiguredAvatarStorage implements AvatarStorage {
    @Override public boolean isConfigured() { return false; }
    @Override public StoredAvatar upload(int userId, byte[] bytes) { throw AvatarException.notConfigured(); }
    @Override public void delete(String publicId) { throw AvatarException.notConfigured(); }
}
