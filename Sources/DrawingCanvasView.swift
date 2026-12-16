import SwiftUI

struct DrawingCanvasView: View {
    let image: UIImage
    @Binding var strokes: [StrokeItem]
    @Binding var currentMode: DrawMode
    @Binding var selectedColor: Color
    @Binding var opacity: Double
    @Binding var brushSize: CGFloat
    /// true: chế độ Di chuyển (chụm để zoom, kéo để dời ảnh). false: chế độ Vẽ.
    @Binding var isMoveMode: Bool

    /// Điểm của nét đang vẽ dở, đã chuẩn hoá (0...1).
    @State private var currentPoints: [CGPoint] = []
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private let impactLight = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        GeometryReader { geo in
            let safePad: CGFloat = 24
            let availableSize = CGSize(
                width: max(geo.size.width - safePad, 100),
                height: max(geo.size.height - safePad, 100)
            )
            let imageSize = calculateAspectFitSize(imageSize: image.size, containerSize: availableSize)

            ZStack {
                LinearGradient(
                    colors: [Color(white: 0.08), Color(white: 0.14)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                ZStack {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: imageSize.width, height: imageSize.height)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.55), radius: 16, y: 8)

                    Canvas { context, size in
                        for stroke in strokes {
                            draw(stroke: stroke, in: &context, canvasSize: size)
                        }
                        if !currentPoints.isEmpty {
                            let preview = StrokeItem(
                                mode: currentMode,
                                points: currentPoints,
                                color: selectedColor,
                                opacity: opacity,
                                sizeRatio: brushSize / max(size.width, 1)
                            )
                            draw(stroke: preview, in: &context, canvasSize: size)
                        }
                    }
                    .frame(width: imageSize.width, height: imageSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contentShape(Rectangle())
                    // Chế độ Vẽ: một ngón = vẽ. Chế độ Di chuyển: tắt vẽ hoàn toàn.
                    .gesture(drawGesture(imageSize: imageSize))
                    .allowsHitTesting(!isMoveMode)
                }
                .scaleEffect(scale)
                .offset(offset)

                VStack {
                    HStack(alignment: .top) {
                        if isMoveMode {
                            Text("Di chuyển: chụm để zoom, kéo để dời")
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.ultraThinMaterial)
                                .clipShape(Capsule())
                                .allowsHitTesting(false)
                        }
                        Spacer()
                        if scale > 1.05 {
                            Button {
                                withAnimation(.spring(response: 0.25)) {
                                    scale = 1.0
                                    offset = .zero
                                    lastOffset = .zero
                                }
                            } label: {
                                Label("1x", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(.ultraThinMaterial)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding([.top, .horizontal], 14)
                    Spacer()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            // Zoom + pan chỉ hoạt động ở chế độ Di chuyển, nên không bao giờ đụng cử chỉ vẽ.
            .gesture(
                moveGesture(imageSize: imageSize, containerSize: geo.size),
                including: isMoveMode ? .all : .none
            )
        }
    }

    // MARK: - Gestures

    private func drawGesture(imageSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let p = normalized(value.location, in: imageSize)
                if currentMode == .dot {
                    currentPoints = [p]
                } else {
                    currentPoints.append(p)
                }
            }
            .onEnded { value in
                let p = normalized(value.location, in: imageSize)
                let finalPoints = currentMode == .dot ? [p] : currentPoints
                if !finalPoints.isEmpty {
                    strokes.append(
                        StrokeItem(
                            mode: currentMode,
                            points: finalPoints,
                            color: selectedColor,
                            opacity: opacity,
                            sizeRatio: brushSize / max(imageSize.width, 1)
                        )
                    )
                    impactLight.impactOccurred()
                }
                currentPoints = []
            }
    }

    private func moveGesture(imageSize: CGSize, containerSize: CGSize) -> some Gesture {
        let magnify = MagnificationGesture()
            .onChanged { val in
                let delta = val / lastScale
                lastScale = val
                scale = min(max(scale * delta, 1.0), 5.0)
                offset = clampedOffset(offset, scale: scale, imageSize: imageSize, containerSize: containerSize)
            }
            .onEnded { _ in
                lastScale = 1.0
                if scale <= 1.01 {
                    withAnimation(.spring(response: 0.25)) {
                        scale = 1.0
                        offset = .zero
                    }
                }
                lastOffset = scale <= 1.01 ? .zero : offset
            }

        let pan = DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard scale > 1.0 else { return }
                let proposed = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
                offset = clampedOffset(proposed, scale: scale, imageSize: imageSize, containerSize: containerSize)
            }
            .onEnded { _ in
                guard scale > 1.0 else { return }
                lastOffset = offset
            }

        return magnify.simultaneously(with: pan)
    }

    // MARK: - Helpers

    /// Đổi điểm trên canvas (đơn vị point) sang toạ độ tỉ lệ 0...1, kẹp trong khung ảnh.
    private func normalized(_ point: CGPoint, in size: CGSize) -> CGPoint {
        guard size.width > 0, size.height > 0 else { return .zero }
        return CGPoint(
            x: min(max(point.x / size.width, 0), 1),
            y: min(max(point.y / size.height, 0), 1)
        )
    }

    /// Không cho kéo ảnh trôi hẳn ra ngoài màn hình.
    private func clampedOffset(_ proposed: CGSize, scale: CGFloat, imageSize: CGSize, containerSize: CGSize) -> CGSize {
        let maxX = max(imageSize.width * scale - containerSize.width, 0) / 2 + 60
        let maxY = max(imageSize.height * scale - containerSize.height, 0) / 2 + 60
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
    }

    private func draw(stroke: StrokeItem, in context: inout GraphicsContext, canvasSize: CGSize) {
        let resolvedColor = stroke.color.opacity(stroke.opacity)
        let lineSize = stroke.sizeRatio * canvasSize.width
        let pts = stroke.points.map {
            CGPoint(x: $0.x * canvasSize.width, y: $0.y * canvasSize.height)
        }
        guard let first = pts.first else { return }

        if stroke.mode == .dot || pts.count == 1 {
            let rect = CGRect(
                x: first.x - lineSize / 2,
                y: first.y - lineSize / 2,
                width: lineSize,
                height: lineSize
            )
            context.fill(Path(ellipseIn: rect), with: .color(resolvedColor))
        } else {
            var path = Path()
            path.move(to: first)
            for point in pts.dropFirst() {
                path.addLine(to: point)
            }
            context.stroke(
                path,
                with: .color(resolvedColor),
                style: StrokeStyle(lineWidth: lineSize, lineCap: .round, lineJoin: .round)
            )
        }
    }

    private func calculateAspectFitSize(imageSize: CGSize, containerSize: CGSize) -> CGSize {
        guard imageSize.width > 0 && imageSize.height > 0 else { return containerSize }
        let ratio = min(containerSize.width / imageSize.width, containerSize.height / imageSize.height)
        return CGSize(width: imageSize.width * ratio, height: imageSize.height * ratio)
    }
}
