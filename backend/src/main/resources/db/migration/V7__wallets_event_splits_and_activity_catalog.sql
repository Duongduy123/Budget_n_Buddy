-- ============================================================================
-- Budget&Buddy — Flyway Migration V7
-- Description:
-- 1. Persist user profile preferences (currency, avatar_url, notifications)
-- 2. Add wallets table for multi-wallet & simulated provider integration CRUD
-- 3. Link transactions to wallets, event payers, title, and payment_method
-- 4. Add event_expense_splits for explicit per-member Event Budget tracking
-- 5. Add activity_catalog for AI Buddy RAG & group activity/game planning
-- ============================================================================

-- 1. User Profile Columns
ALTER TABLE users ADD COLUMN IF NOT EXISTS currency VARCHAR(16) NOT NULL DEFAULT 'VND';
ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar_url TEXT NULL;
ALTER TABLE users ADD COLUMN IF NOT EXISTS notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS budget_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE;

-- 2. Wallets Table
CREATE TABLE wallets (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    wallet_type VARCHAR(32) NOT NULL DEFAULT 'CASH',
    provider VARCHAR(64) NULL,
    balance BIGINT NOT NULL DEFAULT 0,
    currency VARCHAR(16) NOT NULL DEFAULT 'VND',
    is_linked BOOLEAN NOT NULL DEFAULT FALSE,
    masked_account VARCHAR(64) NULL,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    last_synced_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_wallets_name_nonempty CHECK (TRIM(name) <> ''),
    CONSTRAINT chk_wallets_type CHECK (wallet_type IN ('CASH', 'BANK', 'E_WALLET', 'CREDIT_CARD'))
);

CREATE INDEX idx_wallets_user_id ON wallets (user_id);

CREATE TRIGGER trg_wallets_audit
BEFORE INSERT OR UPDATE ON wallets
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 3. Transactions Wallet, Payer, Title & Payment Method Columns
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS wallet_id INTEGER NULL REFERENCES wallets(id) ON DELETE SET NULL;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS paid_by_user_id INTEGER NULL REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS title VARCHAR(255) NULL;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS payment_method VARCHAR(64) NULL;

CREATE INDEX idx_transactions_wallet_id ON transactions (wallet_id);
CREATE INDEX idx_transactions_trip_paid_by ON transactions (trip_id, paid_by_user_id);

-- 4. Event Expense Splits Table (Per-Member Tracking & Settlement)
CREATE TABLE event_expense_splits (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    transaction_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
    trip_id INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    share_amount BIGINT NOT NULL,
    is_settled BOOLEAN NOT NULL DEFAULT FALSE,
    settled_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_event_splits_share_nonneg CHECK (share_amount >= 0),
    CONSTRAINT uq_event_splits_tx_user UNIQUE (transaction_id, user_id)
);

CREATE INDEX idx_event_splits_trip_user ON event_expense_splits (trip_id, user_id);

CREATE TRIGGER trg_event_expense_splits_audit
BEFORE INSERT OR UPDATE ON event_expense_splits
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 5. Activity & Group Game Catalog for AI Buddy RAG Recommender
CREATE TABLE activity_catalog (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    setting VARCHAR(16) NOT NULL,
    category VARCHAR(32) NOT NULL,
    min_group_size INTEGER NOT NULL DEFAULT 1,
    max_group_size INTEGER NOT NULL DEFAULT 20,
    estimated_cost_per_person BIGINT NOT NULL DEFAULT 0,
    duration_minutes INTEGER NOT NULL DEFAULT 60,
    tags TEXT NOT NULL DEFAULT '',
    location_hint VARCHAR(255) NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_activity_catalog_setting CHECK (setting IN ('INDOOR', 'OUTDOOR', 'HYBRID')),
    CONSTRAINT chk_activity_catalog_cost_nonneg CHECK (estimated_cost_per_person >= 0),
    CONSTRAINT chk_activity_catalog_group_size CHECK (min_group_size >= 1 AND max_group_size >= min_group_size)
);

CREATE INDEX idx_activity_catalog_setting_cost ON activity_catalog (setting, estimated_cost_per_person);

CREATE TRIGGER trg_activity_catalog_audit
BEFORE INSERT OR UPDATE ON activity_catalog
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- Seed curated activities & group games (Indoor, Outdoor, Hybrid; solo to group of 4+)
INSERT INTO activity_catalog (title, description, setting, category, min_group_size, max_group_size, estimated_cost_per_person, duration_minutes, tags, location_hint, created_at, updated_at)
VALUES
('Board Game Cafe (Catan, Exploding Kittens, Avalon)', 'Chơi board game chiến thuật & party game theo nhóm kèm 1 phần nước uống.', 'INDOOR', 'GAME', 2, 10, 65000, 150, 'board game,trong nha,nhom 4 nguoi,bonding,tu duy,giai tri', 'Board game cafe Quận 1 / Quận 3 / Thủ Đức', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Escape Room Giải Đố Nhập Vai', 'Thử thách phá án, giải mã phòng kín trong 60 phút dành cho team 3-6 người.', 'INDOOR', 'GAME', 3, 8, 160000, 75, 'escape room,trong nha,nhom 4 nguoi,trinh tham,giai tri', 'We Escape / Lost Saigon', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Đánh Cầu Lông Nhóm', 'Thuê sân cầu lông chia đều tiền sân và cầu cho 4 người, vận động khỏe khoắn.', 'INDOOR', 'SPORT', 2, 8, 55000, 120, 'cau long,the thao,trong nha,nhom 4 nguoi,tiet kiem', 'Sân cầu lông gần khu vực bạn', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Bowling & Arcade Game Center', 'Thi đấu bowling và chơi máy game xu cùng nhóm bạn trong trung tâm thương mại.', 'INDOOR', 'GAME', 2, 8, 120000, 90, 'bowling,arcade,trong nha,nhom 4 nguoi,vui nhon', 'Timezone / Aeon Mall / Crescent Mall', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Karaoke Nhóm Bạn', 'Hát karaoke phòng tiêu chuẩn chia đầu người kèm đồ uống nhẹ.', 'INDOOR', 'ENTERTAINMENT', 3, 12, 95000, 120, 'karaoke,ca nhac,trong nha,nhom 4 nguoi,bonding', 'ICool / Kingdom Karaoke', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Billiards / Bi-a 8 Bi', 'Chơi bi-a giao lưu tính giờ chia theo nhóm 4 người.', 'INDOOR', 'GAME', 2, 6, 50000, 90, 'bida,billiards,trong nha,nhom 4 nguoi,tiet kiem', 'CLB Billiards trung tâm', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Workshop Làm Gốm / Vẽ Tranh Chill', 'Tự tay nặn gốm hoặc vẽ tranh acrylic, mang thành phẩm về làm kỷ niệm.', 'INDOOR', 'BONDING', 1, 8, 180000, 120, 'workshop,gom,ve tranh,trong nha,chill,hen ho', 'Studio thủ công Quận 3 / Thảo Điền', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Xem Phim Rạp + Combo Bắp Nước Chia Nhóm', 'Xem phim chiếu rạp và chia combo bắp nước 4 người.', 'INDOOR', 'ENTERTAINMENT', 1, 10, 115000, 130, 'xem phim,rap chieu phim,trong nha,cgv,galaxy', 'CGV / Galaxy / Lotte Cinema', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Cafe Acoustic & Trò Chuyện', 'Nghe nhạc sống acoustic ấm cúng và thưởng thức đồ uống.', 'INDOOR', 'CAFE', 1, 8, 60000, 90, 'cafe,acoustic,nhac song,trong nha,hen ho,chill', 'Quán Cafe Acoustic địa phương', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Picnic Công Viên & Chơi Ma Sói / Uno', 'Trải thảm picnic ngoài trời, mang đồ ăn nhẹ và chơi Ma Sói / Uno / Rút gỗ miễn phí.', 'OUTDOOR', 'GAME', 3, 15, 35000, 150, 'picnic,ngoai troi,ma soi,uno,cong vien,tiet kiem,nhom 4 nguoi', 'Công viên Bờ Sông Sài Gòn / Tao Đàn', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Đạp Xe Ngắm Hoàng Hôn & Nước Mía', 'Thuê xe đạp công cộng TNGo dạo quanh bờ sông/công viên và giải khát.', 'OUTDOOR', 'SPORT', 1, 10, 30000, 90, 'dap xe,ngoai troi,tiet kiem,the thao,chill', 'Trạm xe đạp công cộng TNGo / Phố đi bộ', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Bắn Cung / Leo Núi Nhân Tạo Ngoài Trời', 'Trải nghiệm bắn cung thể thao hoặc leo vách đá vận động cùng nhóm.', 'OUTDOOR', 'SPORT', 2, 8, 130000, 90, 'ban cung,leo nui,ngoai troi,the thao,nhom 4 nguoi', 'CLB Bắn cung / Khu vận động ngoài trời', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Food Tour Ẩm Thực Đường Phố', 'Khám phá 3-4 món ăn vặt địa phương (bánh tráng, chè, xiên nướng, trà tắc) chia nhóm.', 'OUTDOOR', 'FOOD', 2, 8, 85000, 120, 'an vat,food tour,ngoai troi,an uong,nhom 4 nguoi', 'Khu ẩm thực Hồ Thị Kỷ / Vĩnh Khánh', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Lẩu / Nướng Tụ Tập Nhóm 4 Người', 'Ăn lẩu hoặc BBQ chia hóa đơn theo nhóm cực kỳ tiết kiệm và no nê.', 'INDOOR', 'FOOD', 2, 10, 145000, 120, 'lau,nuong,an uong,nhom 4 nguoi,bonding', 'Quán lẩu/nướng địa phương', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Chèo SUP / Kayak Buổi Sáng', 'Chèo SUP trên sông ngắm bình minh kèm áo phao và hướng dẫn viên.', 'OUTDOOR', 'SPORT', 2, 8, 220000, 120, 'cheo sup,kayak,ngoai troi,trai nghiem,nhom 4 nguoi', 'Bến chèo SUP Thảo Điền / Thanh Đa', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Laser Tag Bắn Súng Ánh Sáng', 'Đấu đội 2v2 bắn súng laser trong đấu trường ánh sáng.', 'INDOOR', 'GAME', 4, 12, 140000, 60, 'laser tag,trong nha,nhom 4 nguoi,tro choi,doi khang', 'Trung tâm giải trí Laser Tag', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Chụp Ảnh Photobooth + Trà Sữa', 'Chụp ảnh lấy liền 4-cut cùng nhóm bạn và thưởng thức trà sữa.', 'HYBRID', 'BONDING', 2, 6, 75000, 60, 'photobooth,tra sua,nhom 4 nguoi,ky niem,trong nha', 'Phố đi bộ / TTTM', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
('Cà Phê Sáng Làm Việc / Đọc Sách', 'Không gian yên tĩnh tập trung học tập hoặc làm việc kèm 1 ly cà phê.', 'INDOOR', 'CAFE', 1, 3, 45000, 120, 'cafe,hoc tap,lam viec,mot minh,tiet kiem', 'Highlands / The Coffee House / Cafe sách', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

