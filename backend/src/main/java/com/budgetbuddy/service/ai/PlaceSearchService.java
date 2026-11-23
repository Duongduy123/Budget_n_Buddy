package com.budgetbuddy.service.ai;

import com.budgetbuddy.dto.ai.PlaceRecommendationDto;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.stream.Collectors;

@Service
public class PlaceSearchService {

    @Value("${budgetbuddy.places.google-api-key:}")
    private String googleApiKey;

    private static final List<PlaceRecommendationDto> SEEDED_PLACES = new ArrayList<>();

    static {
        // --- Thể thao (Sports) ---
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "CLB Cầu Lông Kỳ Hòa", "Thể thao",
                "238 Đường 3/2, Phường 12, Quận 10, TP.HCM",
                70000L, 4.6,
                "https://www.google.com/maps/search/?api=1&query=CLB+Cau+Long+Ky+Hoa+Quan+10"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Sân Cầu Lông Viettel CMT8", "Thể thao",
                "158/2A Cách Mạng Tháng 8, Phường 12, Quận 10, TP.HCM",
                75000L, 4.5,
                "https://www.google.com/maps/search/?api=1&query=San+Cau+Long+Viettel+CMT8"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Hồ Bơi Kỳ Đồng", "Thể thao",
                "40 Kỳ Đồng, Phường 9, Quận 3, TP.HCM",
                35000L, 4.4,
                "https://www.google.com/maps/search/?api=1&query=Ho+Boi+Ky+Dong+Quan+3"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "CLB Bơi Lội Yết Kiêu", "Thể thao",
                "1 Nguyễn Thị Minh Khai, Bến Nghé, Quận 1, TP.HCM",
                40000L, 4.5,
                "https://www.google.com/maps/search/?api=1&query=CLB+Boi+Loi+Yet+Kieu+Quan+1"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "CLB Bóng Bàn Phú Thọ", "Thể thao",
                "219 Lý Thường Kiệt, Phường 15, Quận 11, TP.HCM",
                45000L, 4.3,
                "https://www.google.com/maps/search/?api=1&query=CLB+Bong+Ban+Phu+Tho"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "The New Gym - Vé Ngày Sinh Viên", "Thể thao",
                "431A Hoàng Văn Thụ, Phường 4, Tân Bình, TP.HCM",
                50000L, 4.7,
                "https://www.google.com/maps/search/?api=1&query=The+New+Gym+Hoang+Van+Thu"
        ));

        // --- Ăn kiêng & Healthy ---
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Quán Cơm Gạo Lứt & Salad Healthy Life", "Ăn uống",
                "125 Lê Lai, Phường Bến Thành, Quận 1, TP.HCM",
                50000L, 4.6,
                "https://www.google.com/maps/search/?api=1&query=Quan+Com+Gao+Lut+Healthy+Life"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Poki Bowl & Salad Bar", "Ăn uống",
                "42 Nguyễn Huệ, Phường Bến Nghé, Quận 1, TP.HCM",
                65000L, 4.8,
                "https://www.google.com/maps/search/?api=1&query=Poki+Bowl+Nguyen+Hue"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Sinh Tố & Nước Ép Trái Cây Tươi 100%", "Ăn uống",
                "182 Tô Hiến Thành, Phường 15, Quận 10, TP.HCM",
                25000L, 4.5,
                "https://www.google.com/maps/search/?api=1&query=Sinh+To+Nuoc+Ep+To+Hien+Thanh"
        ));

        // --- Rạp phim & Giải trí ---
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "CGV Cinema Vạn Hạnh Mall (Vé HSSV)", "Giải trí",
                "11 Sư Vạn Hạnh, Phường 12, Quận 10, TP.HCM",
                65000L, 4.7,
                "https://www.google.com/maps/search/?api=1&query=CGV+Cinema+Van+Hanh+Mall"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Galaxy Cinema Nguyễn Du", "Giải trí",
                "116 Nguyễn Du, Phường Bến Thành, Quận 1, TP.HCM",
                55000L, 4.5,
                "https://www.google.com/maps/search/?api=1&query=Galaxy+Cinema+Nguyen+Du"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Cafe Acoustic Tĩnh Lặng & Nhạc Sống", "Giải trí",
                "80 Trần Quốc Thảo, Võ Thị Sáu, Quận 3, TP.HCM",
                60000L, 4.6,
                "https://www.google.com/maps/search/?api=1&query=Cafe+Acoustic+Tran+Quoc+Thao"
        ));

        // --- Bonding & Hẹn hò ---
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Lẩu Băng Chuyền Mini Kichi", "Ăn uống",
                "Tầng 4 Vạn Hạnh Mall, Quận 10, TP.HCM",
                149000L, 4.6,
                "https://www.google.com/maps/search/?api=1&query=Kichi+Kichi+Van+Hanh+Mall"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "Buffet Xiên Nướng & Ăn Vặt Đồng Giá", "Ăn uống",
                "50 Đồng Đen, Phường 14, Tân Bình, TP.HCM",
                99000L, 4.4,
                "https://www.google.com/maps/search/?api=1&query=Xien+Nuong+Dong+Den+Tan+Binh"
        ));
        SEEDED_PLACES.add(new PlaceRecommendationDto(
                "The Coffee House Không Gian Làm Việc & Trò Chuyện", "Ăn uống",
                "798 Sư Vạn Hạnh, Phường 12, Quận 10, TP.HCM",
                45000L, 4.6,
                "https://www.google.com/maps/search/?api=1&query=The+Coffee+House+Su+Van+Hanh"
        ));
    }

    public List<PlaceRecommendationDto> searchPlaces(String categoryOrType, String query, Long maxBudget) {
        // Filter from catalog
        List<PlaceRecommendationDto> matches = SEEDED_PLACES.stream()
                .filter(p -> {
                    if (categoryOrType != null && !categoryOrType.isBlank()) {
                        String lowerCat = categoryOrType.toLowerCase();
                        boolean catMatch = p.getCategory().toLowerCase().contains(lowerCat) ||
                                           p.getName().toLowerCase().contains(lowerCat);
                        if (!catMatch) return false;
                    }
                    if (query != null && !query.isBlank()) {
                        String lowerQ = query.toLowerCase();
                        boolean qMatch = p.getName().toLowerCase().contains(lowerQ) ||
                                         p.getAddress().toLowerCase().contains(lowerQ);
                        if (!qMatch) return false;
                    }
                    if (maxBudget != null && maxBudget > 0) {
                        return p.getEstimatedCost() <= maxBudget;
                    }
                    return true;
                })
                .collect(Collectors.toList());

        if (matches.isEmpty()) {
            // Fallback: return places within budget regardless of category
            if (maxBudget != null && maxBudget > 0) {
                matches = SEEDED_PLACES.stream()
                        .filter(p -> p.getEstimatedCost() <= maxBudget)
                        .limit(3)
                        .collect(Collectors.toList());
            } else {
                matches = SEEDED_PLACES.stream().limit(3).collect(Collectors.toList());
            }
        }

        return matches.stream().limit(3).collect(Collectors.toList());
    }

    public PlaceRecommendationDto createAdHocPlace(String name, String category, String address, Long cost) {
        String encoded = URLEncoder.encode(name + " " + (address != null ? address : ""), StandardCharsets.UTF_8);
        return new PlaceRecommendationDto(
                name,
                category != null ? category : "Khác",
                address != null ? address : "TP.HCM",
                cost != null ? cost : 50000L,
                4.5,
                "https://www.google.com/maps/search/?api=1&query=" + encoded
        );
    }
}

