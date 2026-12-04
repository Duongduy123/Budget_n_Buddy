package com.budgetbuddy.notification;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

import java.util.UUID;

/**
 * Activity notifications: "you were added to ...", "you created ...".
 *
 * Rows are written with the caller's JDBC connection, so they are part of the same
 * transaction as the action itself: if the action rolls back, so does the notification.
 * The key starts with {@code activity:} (allowed by V22) and is unique per occurrence.
 * User-facing text is Vietnamese; the type stays stable for routing in the app.
 */
@Service
public class ActivityNotifier {
    public static final String TRIP_CREATED = "TRIP_CREATED";
    public static final String TRIP_MEMBER_ADDED = "TRIP_MEMBER_ADDED";
    public static final String GROUP_CREATED = "GROUP_CREATED";
    public static final String GROUP_MEMBER_ADDED = "GROUP_MEMBER_ADDED";
    public static final String FRIEND_GROUP_CREATED = "FRIEND_GROUP_CREATED";
    public static final String FRIEND_GROUP_MEMBER_ADDED = "FRIEND_GROUP_MEMBER_ADDED";

    private final JdbcTemplate db;

    public ActivityNotifier(JdbcTemplate db) {
        this.db = db;
    }

    /** Writes one unread notification for [userId]. [groupBudgetId] lets the app open the Event/group. */
    public void notify(int userId, String type, String title, String message, Integer groupBudgetId) {
        db.update("""
                INSERT INTO notifications(user_id,notification_type,title,message,group_budget_id,financial_event_key)
                VALUES (?,?,?,?,?,?)
                """,
                userId, type, truncate(title, 255), message, groupBudgetId,
                "activity:" + type + ":" + UUID.randomUUID());
    }

    /** Display name of a user for messages ("Ai đó" when unknown). */
    public String nameOf(Integer userId) {
        if (userId == null) return "Ai đó";
        return db.query("SELECT name FROM users WHERE id=?", (rs, n) -> rs.getString(1), userId)
                .stream().filter(s -> s != null && !s.isBlank()).findFirst().orElse("Ai đó");
    }

    // ── Ready-made messages ─────────────────────────────────────────────────

    public void tripCreated(int creatorId, String tripName, Integer groupBudgetId) {
        notify(creatorId, TRIP_CREATED, "Đã tạo sự kiện",
                "Sự kiện \"" + tripName + "\" đã được tạo. Hãy thêm bạn bè và ghi chi tiêu.", groupBudgetId);
    }

    public void addedToTrip(int memberId, int actorId, String tripName, Integer groupBudgetId) {
        if (memberId == actorId) return;
        notify(memberId, TRIP_MEMBER_ADDED, "Bạn được thêm vào sự kiện",
                nameOf(actorId) + " đã thêm bạn vào sự kiện \"" + tripName + "\".", groupBudgetId);
    }

    public void groupCreated(int creatorId, String groupName, int groupBudgetId) {
        notify(creatorId, GROUP_CREATED, "Đã tạo nhóm chi tiêu",
                "Nhóm chi tiêu \"" + groupName + "\" đã được tạo.", groupBudgetId);
    }

    public void addedToGroup(int memberId, int actorId, String groupName, int groupBudgetId) {
        if (memberId == actorId) return;
        notify(memberId, GROUP_MEMBER_ADDED, "Bạn được thêm vào nhóm chi tiêu",
                nameOf(actorId) + " đã thêm bạn vào nhóm chi tiêu \"" + groupName + "\".", groupBudgetId);
    }

    public void friendGroupCreated(int creatorId, String groupName) {
        notify(creatorId, FRIEND_GROUP_CREATED, "Đã tạo nhóm",
                "Nhóm \"" + groupName + "\" đã được tạo. Hãy thêm bạn bè vào nhóm.", null);
    }

    public void addedToFriendGroup(int memberId, int actorId, String groupName, int eventCount) {
        if (memberId == actorId) return;
        String events = eventCount > 0 ? " và " + eventCount + " sự kiện của nhóm" : "";
        notify(memberId, FRIEND_GROUP_MEMBER_ADDED, "Bạn được thêm vào nhóm",
                nameOf(actorId) + " đã thêm bạn vào nhóm \"" + groupName + "\"" + events + ".", null);
    }

    private static String truncate(String s, int max) {
        return s == null || s.length() <= max ? s : s.substring(0, max);
    }
}
