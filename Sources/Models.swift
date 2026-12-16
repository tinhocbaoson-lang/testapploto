import SwiftUI

enum DrawMode: String, CaseIterable, Identifiable {
    case dot = "Chấm màu"
    case brush = "Tô màu"
    var id: String { self.rawValue }
}

/// Một nét vẽ. Toạ độ được lưu theo TỈ LỆ so với ảnh (0...1), không phải điểm màn hình,
/// nên dấu luôn bám đúng chỗ trên tờ vé dù khung hiển thị đổi kích thước.
struct StrokeItem: Identifiable {
    let id = UUID()
    let mode: DrawMode
    /// Toạ độ chuẩn hoá: x = 0...1 theo chiều rộng ảnh, y = 0...1 theo chiều cao ảnh.
    let points: [CGPoint]
    let color: Color
    let opacity: Double
    /// Cỡ nét tính theo tỉ lệ chiều rộng ảnh (cỡ thật = sizeRatio * chiều rộng ảnh đang hiển thị).
    let sizeRatio: CGFloat
}
