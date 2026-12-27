import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// QR codes with medium error correction, enough slack to survive screen
/// glare when scanned by a phone.
public enum QRCodeService {

    private static let context = CIContext(options: [.useSoftwareRenderer: true, .cacheIntermediates: false])
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 16
        return cache
    }()

    /// Returns a `size`x`size` point image backed by a one-pixel-per-module
    /// bitmap. Draw it with `.interpolation(.none)` to keep modules crisp.
    public static func generate(from string: String, size: CGFloat = 160) -> NSImage? {
        let key = "\(string)|\(size)" as NSString
        if let cached = cache.object(forKey: key) { return cached }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let bitmap = context.createCGImage(output, from: output.extent)
        else { return nil }

        let image = NSImage(cgImage: bitmap, size: NSSize(width: size, height: size))
        cache.setObject(image, forKey: key)
        return image
    }
}
