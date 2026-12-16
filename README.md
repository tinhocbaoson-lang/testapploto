# LotoMarker (iOS)

Ứng dụng iOS hỗ trợ chụp ảnh hoặc chọn ảnh tờ vé dò số từ thư viện để chấm màu, tô màu, chỉnh độ trong suốt và hoàn tác.

## Cách dùng
- **Nhập vé**: bấm nút dấu cộng ở góc trái trên.
  - **Quét vé**: camera tự nhận khung tờ vé, cho chỉnh 4 góc, rồi trả ảnh đã cắt và nắn thẳng. Ở màn hình quét, nên chọn bộ lọc **Màu** để giữ đúng màu vé (xanh/cam/vàng). Nếu quét nhiều tờ một lúc, app sẽ cho chọn một tờ để dò.
  - **Chụp ảnh thường / Chọn từ thư viện**: nhập ảnh như cũ.
  - **Cắt & nắn thẳng ảnh này**: tự tìm khung vé trong ảnh đang mở rồi cắt, nắn thẳng (sẽ xoá các dấu đã đánh trên vé đó).
- **Chế độ Vẽ** (mặc định): một ngón tay để chấm hoặc tô.
- **Chế độ Di chuyển** (nút bàn tay ở thanh dưới): chụm hai ngón để zoom, kéo để dời ảnh. Bấm lại nút để quay về chế độ Vẽ. Nút "1x" ở góc phải trên để về cỡ gốc.
- Dấu được lưu theo tỉ lệ so với ảnh nên luôn bám đúng chỗ khi thu gọn/mở bảng điều khiển hoặc zoom.
- Chọn/chụp một tờ vé mới sẽ xoá toàn bộ dấu của vé cũ.

## Cách build file `.ipa` trên GitHub
1. Giải nén toàn bộ thư mục này và tải lên repository GitHub của bạn (đảm bảo giữ nguyên thư mục ẩn `.github/workflows/build-ios.yml`).
2. Vào tab **Actions** trên GitHub -> chọn workflow **Build iOS IPA**.
3. Sau khi build hoàn tất, tải tệp **`LotoMarker-IPA.zip`** ở mục **Artifacts**, giải nén lấy file `LotoMarker.ipa` và cài qua AltStore / SideStore / TrollStore / Sideloadly.

Icon app nằm trong `Assets/Assets.xcassets/AppIcon.appiconset/icon_1024.png` (1024×1024, không alpha). Muốn đổi icon, thay file này.
