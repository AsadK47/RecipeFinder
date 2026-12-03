import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Trust-boundary rules for a recipe website's picture: public https links only, size- and pixel-capped, decoded
/// with ImageIO (never trusted by extension or MIME type) and re-encoded as a downscaled JPEG we own.
enum RemoteRecipeImage {
    static let maxBytes = 10 * 1024 * 1024
    static let maxPixelSize = 1600
    /// Header-declared pixels above this are refused before decoding (a small file can claim a huge canvas).
    static let maxSourcePixels = 50_000_000
    /// Matches `AppTheme.jpegCompressionQuality` (user photos); kept here so decoding stays off the main actor.
    static let jpegQuality = 0.8

    /// The https URL to download for a stored image reference; nil for local files, other schemes and hosts on the
    /// phone's own network (no surprise local-network traffic from an imported page).
    static func downloadableURL(from reference: String?) -> URL? {
        guard let reference = reference?.trimmingCharacters(in: .whitespacesAndNewlines), !reference.isEmpty,
              let url = URL(string: reference),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(), !host.isEmpty,
              !isPrivateHost(host) else { return nil }
        return url
    }

    /// Where the phone's copy of a web picture lives, keyed by its URL so the recipe keeps the URL as its source
    /// (refresh, export and backups compare and carry the URL) and recipes sharing a picture share one file.
    static func storedPath(for reference: String?) -> String? {
        guard let url = downloadableURL(from: reference) else { return nil }
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let hex = digest.prefix(16).map { String(format: "%02x", $0) }.joined()
        return "RecipeImages/web-\(hex).jpg"
    }

    /// True for any host the system resolver would read as a local or non-public address, without a DNS lookup:
    /// names like `localhost`, IPv6 literals, and every IPv4 spelling `inet_aton` accepts (`2130706433`, `0x7f.1`,
    /// `127.1`, `0177.0.0.1`). A host ending in a numeric label that isn't a valid address is refused too —
    /// no public name ends in one.
    static func isPrivateHost(_ host: String) -> Bool {
        var trimmed = Substring(host)
        while trimmed.hasSuffix(".") { trimmed = trimmed.dropLast() }
        let host = String(trimmed)
        if host.isEmpty || host == "localhost" || host.hasSuffix(".localhost") || host.hasSuffix(".local") {
            return true
        }
        // IPv6 literals: there's no reason for a recipe picture to use one.
        if host.contains(":") { return true }
        if let address = ipv4Address(host) { return isPrivateIPv4(address) }
        let lastLabel = host.split(separator: ".", omittingEmptySubsequences: false).last.map(String.init) ?? host
        return looksNumeric(lastLabel)
    }

    /// True for a resolved numeric address (as `getnameinfo` prints it) that isn't on the public internet.
    /// Anything that doesn't parse is treated as private, so a surprise never opens the door.
    static func isPrivateAddress(_ address: String) -> Bool {
        let address = address.split(separator: "%", maxSplits: 1).first.map(String.init) ?? address
        if !address.contains(":") {
            guard address.split(separator: ".").count == 4, let ipv4 = ipv4Address(address) else { return true }
            return isPrivateIPv4(ipv4)
        }
        var raw = in6_addr()
        guard inet_pton(AF_INET6, address, &raw) == 1 else { return true }
        let bytes = withUnsafeBytes(of: &raw) { Array($0) }
        guard bytes.count == 16 else { return true }
        let embeddedIPv4 = bytes[12...].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        if bytes[0..<10].allSatisfy({ $0 == 0 }) && bytes[10] == 0xFF && bytes[11] == 0xFF {
            return isPrivateIPv4(embeddedIPv4)                                    // ::ffff:a.b.c.d
        }
        if bytes[0..<12].elementsEqual([0x00, 0x64, 0xFF, 0x9B, 0, 0, 0, 0, 0, 0, 0, 0]) {
            return isPrivateIPv4(embeddedIPv4)                                    // 64:ff9b::/96 (NAT64)
        }
        if bytes[0..<12].allSatisfy({ $0 == 0 }) { return isPrivateIPv4(embeddedIPv4) } // ::, ::1, ::a.b.c.d
        if bytes[0..<6].elementsEqual([0x00, 0x64, 0xFF, 0x9B, 0x00, 0x01]) { return true } // 64:ff9b:1::/48
        if bytes[0] & 0xFE == 0xFC { return true }                               // fc00::/7 unique local
        if bytes[0] == 0xFE && bytes[1] & 0x80 == 0x80 { return true }           // fe80::/10, fec0::/10
        if bytes[0] == 0xFF { return true }                                      // multicast
        return false
    }

    /// The 32-bit address a host spells under `inet_aton` rules (1–4 parts; `0x` hex, leading-zero octal,
    /// the last part filling the remaining bytes), or nil when it isn't one.
    static func ipv4Address(_ host: String) -> UInt32? {
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count) else { return nil }
        var values: [UInt32] = []
        for part in parts {
            guard let value = inetAtonPart(Substring(part)) else { return nil }
            values.append(value)
        }
        guard let last = values.last else { return nil }
        let leading = values.dropLast()
        guard leading.allSatisfy({ $0 <= 255 }) else { return nil }
        let lastBits = UInt32(8 * (4 - leading.count))
        guard lastBits == 32 || last < (UInt32(1) << lastBits) else { return nil }
        return leading.reduce(UInt32(0)) { $0 << 8 | $1 } << lastBits | last
    }

    private static func inetAtonPart(_ part: Substring) -> UInt32? {
        let lower = part.lowercased()
        let (digits, radix): (Substring, Int) = lower.hasPrefix("0x") ? (lower.dropFirst(2), 16)
            : lower.count > 1 && lower.hasPrefix("0") ? (lower.dropFirst(), 8)
            : (Substring(lower), 10)
        // `UInt32(_:radix:)` alone would also take a sign, which `inet_aton` doesn't.
        guard !digits.isEmpty,
              digits.allSatisfy({ $0.isASCII && ($0.hexDigitValue.map { $0 < radix } ?? false) }) else { return nil }
        return UInt32(digits, radix: radix)
    }

    private static func looksNumeric(_ label: String) -> Bool {
        let lower = label.lowercased()
        if lower.hasPrefix("0x") { return lower.dropFirst(2).allSatisfy(\.isHexDigit) }
        return !lower.isEmpty && lower.allSatisfy { $0.isASCII && $0.isNumber }
    }

    private static func isPrivateIPv4(_ address: UInt32) -> Bool {
        let first = address >> 24, second = (address >> 16) & 0xFF
        switch (first, second) {
        case (0, _), (10, _), (127, _), (169, 254), (192, 168): return true
        // 198.18/15 is left out: VPN apps' fake-IP DNS answers every lookup from it.
        case (172, 16...31), (100, 64...127): return true
        case (224...255, _): return true                                          // multicast, reserved, broadcast
        default: return false
        }
    }

    /// Decodes untrusted bytes and returns a JPEG whose longest side is at most `maxPixelSize` (never upscaled).
    static func normalisedJPEG(
        from data: Data,
        maxPixelSize: Int = RemoteRecipeImage.maxPixelSize,
        maxSourcePixels: Int = RemoteRecipeImage.maxSourcePixels
    ) throws -> Data {
        guard data.count <= maxBytes else { throw RemoteImageError.tooLarge }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let typeIdentifier = CGImageSourceGetType(source) as String?,
              UTType(typeIdentifier)?.conforms(to: .image) == true,
              CGImageSourceGetCount(source) > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0 else { throw RemoteImageError.notAnImage }
        let pixels = width.multipliedReportingOverflow(by: height)
        guard !pixels.overflow, pixels.partialValue <= maxSourcePixels else { throw RemoteImageError.tooLarge }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(maxPixelSize, max(width, height)),
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw RemoteImageError.notAnImage
        }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil
        ) else { throw RemoteImageError.notAnImage }
        let quality: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: jpegQuality]
        CGImageDestinationAddImage(destination, image, quality as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw RemoteImageError.notAnImage }
        return output as Data
    }
}
