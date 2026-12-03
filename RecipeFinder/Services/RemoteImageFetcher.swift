import Foundation

/// Why a recipe's web picture couldn't be kept; the import itself never fails because of these.
enum RemoteImageError: LocalizedError, Equatable {
    case unsupportedURL
    case badResponse(statusCode: Int)
    case tooLarge
    case notAnImage

    var errorDescription: String? {
        switch self {
        case .unsupportedURL: "The picture's address isn't a public https link."
        case .badResponse(let code): "The website answered \(code) for the picture."
        case .tooLarge: "The picture is too large to keep."
        case .notAnImage: "The link isn't a picture."
        }
    }
}

/// Network seam for downloading a recipe's picture, so the localiser is tested offline with a fake.
protocol RemoteImageFetching: Sendable {
    /// Returns the body, throwing `RemoteImageError.tooLarge` as soon as it passes `maxBytes`.
    func fetchImageData(from url: URL, maxBytes: Int) async throws -> Data
}

/// Live fetcher: streams the body so an oversized or lying `Content-Length` response is cut off at the cap.
/// Ephemeral (no cookies or cache kept) and skips Low Data Mode — pictures can wait for a better connection.
/// Every hop — the first URL and each redirect — must be a public https link whose name resolves only to public
/// addresses, so an imported page can't point the phone at the cook's router or NAS.
struct URLSessionRemoteImageFetcher: RemoteImageFetching {
    private let session: URLSession
    private let gate: PublicImageURLGate

    init(
        session: URLSession = URLSession(configuration: .ephemeral),
        resolver: any HostResolving = SystemHostResolver()
    ) {
        self.session = session
        self.gate = PublicImageURLGate(resolver: resolver)
    }

    func fetchImageData(from url: URL, maxBytes: Int) async throws -> Data {
        guard await gate.allows(url) else { throw RemoteImageError.unsupportedURL }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        // Same browser identity as the page import, so sites that block unknown clients serve the picture too.
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.allowsConstrainedNetworkAccess = false
        let (bytes, response) = try await session.bytes(
            for: request, delegate: RemoteImageRedirectGuard(gate: gate)
        )
        guard let http = response as? HTTPURLResponse else { throw RemoteImageError.badResponse(statusCode: 0) }
        guard (200..<300).contains(http.statusCode) else {
            throw RemoteImageError.badResponse(statusCode: http.statusCode)
        }
        if http.expectedContentLength > Int64(maxBytes) { throw RemoteImageError.tooLarge }
        var data = Data()
        data.reserveCapacity(Int(max(0, min(http.expectedContentLength, Int64(maxBytes)))))
        for try await byte in bytes {
            data.append(byte)
            if data.count > maxBytes { throw RemoteImageError.tooLarge }
        }
        return data
    }
}

/// DNS seam for the picture download, so host checks are tested offline.
protocol HostResolving: Sendable {
    /// Numeric addresses (as `getnameinfo` prints them) the name resolves to; empty when it doesn't resolve.
    func addresses(for host: String) async -> [String]
}

/// Live resolver: the system's `getaddrinfo`, run off the caller's executor because it blocks.
struct SystemHostResolver: HostResolving {
    func addresses(for host: String) async -> [String] {
        await Task.detached(priority: .utility) { Self.resolve(host) }.value
    }

    private static func resolve(_ host: String) -> [String] {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var list: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, "443", &hints, &list) == 0, let first = list else { return [] }
        defer { freeaddrinfo(first) }
        var addresses: [String] = []
        var cursor: UnsafeMutablePointer<addrinfo>? = first
        while let entry = cursor {
            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if let address = entry.pointee.ai_addr,
               getnameinfo(address, entry.pointee.ai_addrlen, &buffer, socklen_t(buffer.count), nil, 0,
                           NI_NUMERICHOST) == 0 {
                let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
                addresses.append(String(decoding: bytes, as: UTF8.self))
            }
            cursor = entry.pointee.ai_next
        }
        return addresses
    }
}

/// Whether a picture URL may be fetched: a public https link (`RemoteRecipeImage.downloadableURL`) whose name
/// resolves, and only to public addresses. Fails closed when the name doesn't resolve.
/// The connection does its own lookup afterwards, so a name re-pointed in between (DNS rebinding) isn't caught;
/// the picture is a blind GET whose reply must decode as an image, which keeps that residue small.
struct PublicImageURLGate: Sendable {
    let resolver: any HostResolving

    func allows(_ url: URL?) async -> Bool {
        guard let url = RemoteRecipeImage.downloadableURL(from: url?.absoluteString),
              let host = url.host?.lowercased() else { return false }
        if RemoteRecipeImage.ipv4Address(host) != nil { return true }   // a literal already passed `isPrivateHost`
        let addresses = await resolver.addresses(for: host)
        return !addresses.isEmpty && !addresses.contains(where: RemoteRecipeImage.isPrivateAddress)
    }
}

/// Follows a picture's redirect only when the new target passes the same gate as the first URL; otherwise the
/// 3xx is returned as the response and the download fails with `badResponse`.
final class RemoteImageRedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    private let gate: PublicImageURLGate

    init(gate: PublicImageURLGate) {
        self.gate = gate
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        await gate.allows(request.url) ? request : nil
    }
}
