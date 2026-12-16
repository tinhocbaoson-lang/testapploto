import SwiftUI
import VisionKit

struct ContentView: View {
    @State private var selectedImage: UIImage?
    @State private var showImagePicker = false
    @State private var sourceType: UIImagePickerController.SourceType = .photoLibrary

    // Quét vé / nắn thẳng
    @State private var showScanner = false
    @State private var pendingPages: [UIImage] = []
    @State private var showStraightenConfirm = false
    @State private var isProcessing = false
    @State private var infoMessage = ""
    @State private var showInfoAlert = false

    @State private var strokes: [StrokeItem] = []
    @State private var canvasID = UUID()
    @State private var isMoveMode = false
    @State private var currentMode: DrawMode = .dot
    @State private var selectedColor: Color = Color(red: 0.96, green: 0.24, blue: 0.24)
    @State private var opacity: Double = 0.65
    @State private var brushSize: CGFloat = 28.0
    @State private var showClearAlert = false
    @State private var isPanelExpanded = true

    let presetColors: [Color] = [
        Color(red: 0.96, green: 0.24, blue: 0.24),
        Color(red: 0.98, green: 0.78, blue: 0.10),
        Color(red: 0.16, green: 0.76, blue: 0.42),
        Color(red: 0.20, green: 0.56, blue: 0.98),
        Color(red: 0.98, green: 0.48, blue: 0.14),
        Color(red: 0.68, green: 0.36, blue: 0.96)
    ]

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottom) {
                if let image = selectedImage {
                    DrawingCanvasView(
                        image: image,
                        strokes: $strokes,
                        currentMode: $currentMode,
                        selectedColor: $selectedColor,
                        opacity: $opacity,
                        brushSize: $brushSize,
                        isMoveMode: $isMoveMode
                    )
                    .id(canvasID)
                    .padding(.bottom, isPanelExpanded ? 210 : 54)
                    .animation(.easeInOut(duration: 0.2), value: isPanelExpanded)

                    controlPanel
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                } else {
                    emptyStateView
                }
            }
            .overlay {
                if isProcessing {
                    ProgressView("Đang cắt và nắn thẳng…")
                        .padding(20)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .navigationTitle("LotoMarker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Button {
                            presentScanner()
                        } label: {
                            Label("Quét vé (tự cắt, nắn thẳng)", systemImage: "doc.viewfinder")
                        }
                        Button {
                            presentPicker(.camera)
                        } label: {
                            Label("Chụp ảnh thường", systemImage: "camera")
                        }
                        Button {
                            presentPicker(.photoLibrary)
                        } label: {
                            Label("Chọn từ thư viện", systemImage: "photo.on.rectangle")
                        }
                        if selectedImage != nil {
                            Divider()
                            Button {
                                requestStraighten()
                            } label: {
                                Label("Cắt & nắn thẳng ảnh này", systemImage: "crop")
                            }
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }

                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        if !strokes.isEmpty {
                            strokes.removeLast()
                        }
                    } label: {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.title3)
                    }
                    .disabled(strokes.isEmpty)

                    Button {
                        showClearAlert = true
                    } label: {
                        Image(systemName: "trash")
                            .foregroundColor(.red)
                    }
                    .disabled(strokes.isEmpty)
                }
            }
            .sheet(isPresented: $showImagePicker) {
                ImagePicker(sourceType: sourceType, selectedImage: imageBinding)
            }
            .alert("Xóa tất cả dấu đã đánh?", isPresented: $showClearAlert) {
                Button("Xóa hết", role: .destructive) {
                    strokes.removeAll()
                }
                Button("Hủy", role: .cancel) {}
            }
        }
        .navigationViewStyle(.stack)
        .fullScreenCover(isPresented: $showScanner) {
            DocumentScanner(
                onFinish: { pages in handleScan(pages) },
                onCancel: { showScanner = false },
                onError: { _ in
                    showScanner = false
                    showInfo("Quét vé gặp lỗi, hãy thử lại.", after: 0.5)
                }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: Binding(
            get: { !pendingPages.isEmpty },
            set: { if !$0 { pendingPages = [] } }
        )) {
            PagePickerSheet(
                pages: pendingPages,
                onSelect: { page in
                    pendingPages = []
                    setTicketImage(page)
                },
                onCancel: { pendingPages = [] }
            )
        }
        .confirmationDialog(
            "Nắn thẳng sẽ xóa các dấu đã đánh trên vé này.",
            isPresented: $showStraightenConfirm,
            titleVisibility: .visible
        ) {
            Button("Nắn thẳng và xóa dấu", role: .destructive) {
                straightenCurrentImage()
            }
            Button("Hủy", role: .cancel) {}
        }
        .alert(infoMessage, isPresented: $showInfoAlert) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: - Nhập ảnh vé

    /// Đặt một tờ vé MỚI: xoá dấu của vé cũ, thoát chế độ Di chuyển và reset zoom
    /// (đổi `canvasID` làm DrawingCanvasView được tạo lại từ đầu).
    private func setTicketImage(_ image: UIImage) {
        selectedImage = image
        strokes.removeAll()
        isMoveMode = false
        canvasID = UUID()
    }

    private var imageBinding: Binding<UIImage?> {
        Binding(
            get: { selectedImage },
            set: { newImage in
                if let newImage = newImage {
                    setTicketImage(newImage)
                } else {
                    selectedImage = nil
                }
            }
        )
    }

    private func showInfo(_ message: String, after delay: Double = 0) {
        let show = {
            infoMessage = message
            showInfoAlert = true
        }
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: show)
        } else {
            show()
        }
    }

    private func presentPicker(_ type: UIImagePickerController.SourceType) {
        if type == .camera && !UIImagePickerController.isSourceTypeAvailable(.camera) {
            showInfo("Thiết bị này không có camera.")
            return
        }
        sourceType = type
        showImagePicker = true
    }

    private func presentScanner() {
        guard VNDocumentCameraViewController.isSupported else {
            showInfo("Thiết bị này không hỗ trợ quét tài liệu bằng camera. Hãy dùng \"Chọn từ thư viện\" rồi \"Cắt & nắn thẳng ảnh này\".")
            return
        }
        showScanner = true
    }

    private func handleScan(_ pages: [UIImage]) {
        showScanner = false
        if pages.count == 1, let page = pages.first {
            setTicketImage(page)
        } else if pages.count > 1 {
            // Đợi màn hình quét đóng hẳn rồi mới mở bảng chọn tờ vé.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                pendingPages = pages
            }
        }
    }

    private func requestStraighten() {
        if strokes.isEmpty {
            straightenCurrentImage()
        } else {
            showStraightenConfirm = true
        }
    }

    private func straightenCurrentImage() {
        guard let image = selectedImage, !isProcessing else { return }
        isProcessing = true
        TicketStraightener.straighten(image) { result in
            isProcessing = false
            if let result = result {
                setTicketImage(result)
            } else {
                showInfo("Không nhận ra khung tờ vé trong ảnh. Hãy thử ảnh chụp trên nền tương phản, hoặc dùng \"Quét vé\".")
            }
        }
    }

    // MARK: - Màn hình trống

    private var emptyStateView: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.14))
                    .frame(width: 112, height: 112)
                Image(systemName: "ticket.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.accentColor)
            }

            VStack(spacing: 6) {
                Text("Dò vé lô tô nhanh & gọn")
                    .font(.title3.bold())
                Text("Quét tờ vé để app tự cắt và nắn thẳng, hoặc chọn ảnh từ thư viện để chấm màu, tô màu và chỉnh độ đậm nhạt.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            VStack(spacing: 12) {
                Button {
                    presentScanner()
                } label: {
                    Label("Quét vé", systemImage: "doc.viewfinder")
                        .font(.headline)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                HStack(spacing: 14) {
                    Button {
                        presentPicker(.camera)
                    } label: {
                        Label("Chụp ảnh", systemImage: "camera.fill")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.secondary.opacity(0.16))
                            .foregroundColor(.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Button {
                        presentPicker(.photoLibrary)
                    } label: {
                        Label("Thư viện", systemImage: "photo.fill")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.secondary.opacity(0.16))
                            .foregroundColor(.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            Spacer()
        }
    }

    // MARK: - Bảng điều khiển

    private var controlPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Picker("Chế độ", selection: $currentMode) {
                    ForEach(DrawMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Button {
                    isMoveMode.toggle()
                } label: {
                    Image(systemName: isMoveMode ? "hand.raised.fill" : "hand.raised")
                        .font(.title3)
                        .foregroundColor(isMoveMode ? .white : .accentColor)
                        .frame(width: 38, height: 32)
                        .background(isMoveMode ? Color.accentColor : Color.secondary.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Button {
                    withAnimation(.spring(response: 0.25)) {
                        isPanelExpanded.toggle()
                    }
                } label: {
                    Image(systemName: isPanelExpanded ? "chevron.down.circle.fill" : "chevron.up.circle.fill")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
            }

            if isPanelExpanded {
                HStack(spacing: 12) {
                    ForEach(presetColors, id: \.self) { color in
                        let isSelected = selectedColor == color
                        Circle()
                            .fill(color)
                            .frame(width: 28, height: 28)
                            .overlay(
                                Circle()
                                    .stroke(Color.primary, lineWidth: isSelected ? 2.5 : 0)
                                    .padding(-2)
                            )
                            .scaleEffect(isSelected ? 1.1 : 1.0)
                            .onTapGesture {
                                selectedColor = color
                            }
                    }
                    Spacer()
                    ColorPicker("", selection: $selectedColor, supportsOpacity: false)
                        .labelsHidden()
                }

                HStack(spacing: 8) {
                    Image(systemName: "drop.halffull")
                        .foregroundColor(.secondary)
                        .frame(width: 20)
                    Text("Độ đậm")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(width: 46, alignment: .leading)
                    Slider(value: $opacity, in: 0.1...1.0)
                    Text("\(Int(opacity * 100))%")
                        .font(.caption.monospacedDigit().bold())
                        .frame(width: 38, alignment: .trailing)
                }

                HStack(spacing: 8) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .frame(width: 20)
                    Text("Cỡ nét")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(width: 46, alignment: .leading)
                    Slider(value: $brushSize, in: 10...60)
                    Text("\(Int(brushSize))")
                        .font(.caption.monospacedDigit().bold())
                        .frame(width: 38, alignment: .trailing)
                }
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
    }
}

/// Bảng chọn khi quét được nhiều tờ vé cùng lúc (app đang làm việc với một vé mỗi lần).
struct PagePickerSheet: View {
    let pages: [UIImage]
    let onSelect: (UIImage) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(pages.indices, id: \.self) { index in
                        Button {
                            onSelect(pages[index])
                        } label: {
                            Image(uiImage: pages[index])
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.secondary.opacity(0.4))
                                )
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Chọn tờ vé")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy", action: onCancel)
                }
            }
        }
    }
}
