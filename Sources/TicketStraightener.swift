import UIKit
import Vision
import CoreImage

/// Tự tìm khung tờ vé trong một ảnh có sẵn (ảnh thư viện / ảnh chụp thường)
/// rồi cắt và nắn thẳng phối cảnh. Trả về nil nếu không nhận ra khung vé.
enum TicketStraightener {

    static func straighten(_ image: UIImage, completion: @escaping (UIImage?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = process(image)
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    private static func process(_ image: UIImage) -> UIImage? {
        let upright = uprightImage(image, maxDimension: 3000)
        guard let cgImage = upright.cgImage else { return nil }

        guard let quad = detectQuad(in: cgImage) else { return nil }

        // Khung quá nhỏ (< 20% ảnh) thường là một khối số chứ không phải cả tờ vé.
        let area = quad.boundingBox.width * quad.boundingBox.height
        guard area >= 0.2 else { return nil }

        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)
        // Vision và Core Image cùng dùng gốc toạ độ ở góc dưới-trái.
        func pixel(_ p: CGPoint) -> CIVector {
            CIVector(x: p.x * width, y: p.y * height)
        }

        guard let filter = CIFilter(name: "CIPerspectiveCorrection") else { return nil }
        filter.setValue(CIImage(cgImage: cgImage), forKey: kCIInputImageKey)
        filter.setValue(pixel(quad.topLeft), forKey: "inputTopLeft")
        filter.setValue(pixel(quad.topRight), forKey: "inputTopRight")
        filter.setValue(pixel(quad.bottomRight), forKey: "inputBottomRight")
        filter.setValue(pixel(quad.bottomLeft), forKey: "inputBottomLeft")

        guard let output = filter.outputImage else { return nil }
        let context = CIContext()
        guard let outCG = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: outCG, scale: 1, orientation: .up)
    }

    /// Thử dò "tài liệu" trước (iOS 15+), nếu không ra thì dò hình chữ nhật.
    private static func detectQuad(in cgImage: CGImage) -> VNRectangleObservation? {
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])

        let documentRequest = VNDetectDocumentSegmentationRequest()
        if (try? handler.perform([documentRequest])) != nil,
           let first = documentRequest.results?.first {
            return first
        }

        let rectRequest = VNDetectRectanglesRequest()
        rectRequest.minimumConfidence = 0.6
        rectRequest.minimumSize = 0.3
        rectRequest.minimumAspectRatio = 0.3
        rectRequest.maximumObservations = 1
        rectRequest.quadratureToleranceDegrees = 30
        if (try? handler.perform([rectRequest])) != nil {
            return rectRequest.results?.first
        }
        return nil
    }

    /// Vẽ lại ảnh theo chiều đứng đúng (bỏ cờ orientation) và thu nhỏ nếu quá lớn.
    private static func uprightImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let ratio = min(1, maxDimension / max(size.width, size.height))
        let target = CGSize(width: size.width * ratio, height: size.height * ratio)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
