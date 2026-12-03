import Testing
import Foundation
import ImageIO
import UIKit
@testable import RecipeFinder

/// Shared helpers for the picture-download tests.
enum RemoteImageFixtures {
    /// PNG bytes of a solid image at an exact pixel size.
    static func png(width: Int, height: Int) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        return renderer.pngData { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// (type identifier, width, height) of encoded image bytes.
    static func describe(_ data: Data) -> (type: String?, width: Int, height: Int) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return (nil, 0, 0) }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        return (
            CGImageSourceGetType(source) as String?,
            properties?[kCGImagePropertyPixelWidth] as? Int ?? 0,
            properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
        )
    }
}

@Suite("RemoteRecipeImage")
struct RemoteRecipeImageTests {

    @Test("Public https links are downloadable", arguments: [
        "https://example.com/pie.jpg", "HTTPS://Example.com/a.webp", "  https://example.com/pie.jpg  "
    ])
    func webLinksAreDownloadable(reference: String) {
        #expect(RemoteRecipeImage.downloadableURL(from: reference)?.host?.lowercased() == "example.com")
    }

    @Test("Anything that isn't a public https link is never fetched", arguments: [
        "", "RecipeImages/ABC.jpg", "/var/mobile/RecipeImages/ABC.jpg", "file:///etc/passwd",
        "ftp://example.com/pie.jpg", "data:image/png;base64,AAAA", "javascript:alert(1)", "https://", "pie",
        "http://example.com/pie.jpg", "https://localhost/pie.jpg", "https://printer.local/pie.jpg",
        "https://192.168.1.1/pie.jpg", "https://10.0.0.2/pie.jpg", "https://127.0.0.1/pie.jpg",
        "https://172.20.1.1/pie.jpg", "https://169.254.1.1/pie.jpg", "https://[::1]/pie.jpg"
    ])
    func otherReferencesAreNotDownloadable(reference: String) {
        #expect(RemoteRecipeImage.downloadableURL(from: reference) == nil)
        #expect(RemoteRecipeImage.storedPath(for: reference) == nil)
    }

    /// Every way the system resolver (inet_aton rules) reads a number as an IPv4 address, plus forms it can't read.
    @Test("Other spellings of a local address are never fetched", arguments: [
        "https://2130706433/pie.jpg", "https://0x7f.0.0.1/pie.jpg", "https://0x7f000001/pie.jpg",
        "https://127.1/pie.jpg", "https://0177.0.0.1/pie.jpg", "https://10.1/pie.jpg", "https://192.168.1/pie.jpg",
        "https://3232235777/pie.jpg", "https://0/pie.jpg", "https://127.0.0.1./pie.jpg", "https://localhost./pie.jpg",
        "https://224.0.0.1/pie.jpg", "https://255.255.255.255/pie.jpg", "https://100.64.0.1/pie.jpg",
        "https://1.2.3.999/pie.jpg", "https://08.8.8.8/pie.jpg", "https://example.123/pie.jpg",
        "https://127.0.0.1../pie.jpg", "https://localhost../pie.jpg"
    ])
    func numericLocalFormsAreNotDownloadable(reference: String) {
        #expect(RemoteRecipeImage.downloadableURL(from: reference) == nil)
    }

    @Test("Public addresses that only look private are allowed", arguments: [
        "https://172.32.0.1/pie.jpg", "https://8.8.8.8/pie.jpg", "https://cdn.10.example.com/pie.jpg",
        "https://134744072/pie.jpg", "https://0x08.8.8.8/pie.jpg", "https://cdn.example.com./pie.jpg"
    ])
    func publicAddressesAreAllowed(reference: String) {
        #expect(RemoteRecipeImage.downloadableURL(from: reference) != nil)
    }

    @Test("A missing reference is not downloadable")
    func nilIsNotDownloadable() {
        #expect(RemoteRecipeImage.downloadableURL(from: nil) == nil)
    }

    @Test("Each picture URL has its own stable file under RecipeImages")
    func storedPathIsStablePerURL() throws {
        let pie = try #require(RemoteRecipeImage.storedPath(for: "https://example.com/pie.jpg"))
        #expect(pie == RemoteRecipeImage.storedPath(for: "https://example.com/pie.jpg"))
        #expect(pie != RemoteRecipeImage.storedPath(for: "https://example.com/cake.jpg"))
        #expect(pie.hasPrefix("RecipeImages/web-"))
        #expect(pie.hasSuffix(".jpg"))
    }

    @Test("A picture declaring more pixels than the cap is refused before decoding")
    func hugeCanvasIsRejected() {
        let png = RemoteImageFixtures.png(width: 100, height: 100)
        #expect(throws: RemoteImageError.tooLarge) {
            try RemoteRecipeImage.normalisedJPEG(from: png, maxSourcePixels: 9_999)
        }
    }

    @Test("A big picture becomes a JPEG no wider than 1600px, keeping its shape")
    func bigPictureIsDownscaledToJPEG() throws {
        let jpeg = try RemoteRecipeImage.normalisedJPEG(from: RemoteImageFixtures.png(width: 3200, height: 2000))
        let info = RemoteImageFixtures.describe(jpeg)
        #expect(info.type == "public.jpeg")
        #expect(info.width == 1600)
        #expect(info.height == 1000)
    }

    @Test("A small picture keeps its size")
    func smallPictureIsNotUpscaled() throws {
        let jpeg = try RemoteRecipeImage.normalisedJPEG(from: RemoteImageFixtures.png(width: 120, height: 80))
        let info = RemoteImageFixtures.describe(jpeg)
        #expect(info.type == "public.jpeg")
        #expect(info.width == 120)
        #expect(info.height == 80)
    }

    @Test("A web page served instead of a picture is rejected")
    func htmlIsNotAnImage() {
        let html = Data("<!doctype html><html><body>Not found</body></html>".utf8)
        #expect(throws: RemoteImageError.notAnImage) { try RemoteRecipeImage.normalisedJPEG(from: html) }
    }

    @Test("Empty bytes are rejected")
    func emptyIsNotAnImage() {
        #expect(throws: RemoteImageError.notAnImage) { try RemoteRecipeImage.normalisedJPEG(from: Data()) }
    }

    @Test("Bytes over the 10 MB cap are rejected before decoding")
    func oversizedIsRejected() {
        let huge = Data(count: RemoteRecipeImage.maxBytes + 1)
        #expect(throws: RemoteImageError.tooLarge) { try RemoteRecipeImage.normalisedJPEG(from: huge) }
    }
}

/// Resolver stand-in: canned addresses per host, so no test touches DNS. `SystemHostResolver` itself is a thin
/// getaddrinfo wrapper — exempt as an Apple framework internal (RecipeFinderTests/CLAUDE.md › Coverage).
private struct FakeHostResolver: HostResolving {
    let addresses: [String: [String]]
    func addresses(for host: String) async -> [String] { addresses[host] ?? [] }
}

@Suite("Picture host checks")
struct PictureHostCheckTests {

    @Test("Resolved addresses on the phone's own network are private", arguments: [
        "127.0.0.1", "10.0.0.2", "192.168.0.1", "172.16.5.4", "169.254.1.1", "0.0.0.0",
        "::1", "::", "fe80::1", "fe80::1%en0", "fd00::1", "fc00::5", "ff02::1",
        "::ffff:192.168.0.1", "::ffff:127.0.0.1", "64:ff9b::a00:1", "", "not an address",
        "::7f00:1", "::c0a8:1", "fec0::1", "64:ff9b:1::8.8.8.8"
    ])
    func privateAddresses(address: String) {
        #expect(RemoteRecipeImage.isPrivateAddress(address))
    }

    @Test("Resolved public addresses are allowed", arguments: [
        "93.184.216.34", "8.8.8.8", "2606:2800:220:1:248:1893:25c8:1946", "::ffff:93.184.216.34",
        "198.18.0.1", "64:ff9b::808:808"
    ])
    func publicAddresses(address: String) {
        #expect(!RemoteRecipeImage.isPrivateAddress(address))
    }

    @Test("A name that resolves to a home-network address is refused")
    func nameResolvingPrivateIsRefused() async throws {
        let gate = PublicImageURLGate(resolver: FakeHostResolver(addresses: [
            "192.168.0.1.nip.io": ["192.168.0.1"], "mixed.example.com": ["93.184.216.34", "10.0.0.1"]
        ]))
        #expect(await !gate.allows(try #require(URL(string: "https://192.168.0.1.nip.io/pie.jpg"))))
        #expect(await !gate.allows(try #require(URL(string: "https://mixed.example.com/pie.jpg"))))
    }

    @Test("A name that doesn't resolve is refused (fail closed)")
    func unresolvedNameIsRefused() async throws {
        let gate = PublicImageURLGate(resolver: FakeHostResolver(addresses: [:]))
        #expect(await !gate.allows(try #require(URL(string: "https://nowhere.example.com/pie.jpg"))))
    }

    @Test("A public name and a public literal are allowed")
    func publicNameIsAllowed() async throws {
        let gate = PublicImageURLGate(resolver: FakeHostResolver(addresses: ["cdn.example.com": ["93.184.216.34"]]))
        #expect(await gate.allows(try #require(URL(string: "https://cdn.example.com/pie.jpg"))))
        #expect(await gate.allows(try #require(URL(string: "https://8.8.8.8/pie.jpg"))))
    }

    @Test("Redirects are followed only to public https pictures", arguments: [
        ("https://cdn.example.com/pie.jpg", true), ("http://cdn.example.com/pie.jpg", false),
        ("https://192.168.0.1/admin", false), ("https://127.1/x", false), ("https://home.example.com/x", false)
    ])
    func redirectsAreChecked(target: String, followed: Bool) async throws {
        let redirectGuard = RemoteImageRedirectGuard(gate: PublicImageURLGate(resolver: FakeHostResolver(addresses: [
            "cdn.example.com": ["93.184.216.34"], "home.example.com": ["192.168.0.10"]
        ])))
        let from = try #require(URL(string: "https://public.example.com/pie.jpg"))
        let to = try #require(URL(string: target))
        let response = try #require(HTTPURLResponse(
            url: from, statusCode: 302, httpVersion: nil, headerFields: ["Location": target]
        ))
        // Never resumed: the task only stands in for the delegate call's arguments.
        let session = URLSession(configuration: .ephemeral)
        let task = session.dataTask(with: from)
        let next = await redirectGuard.urlSession(
            session, task: task, willPerformHTTPRedirection: response, newRequest: URLRequest(url: to)
        )
        #expect((next?.url == to) == followed)
        #expect(followed || next == nil)
        session.invalidateAndCancel()
    }

    @Test("The live fetcher refuses a name resolving to a home-network address before any request")
    func fetcherRefusesPrivateResolution() async throws {
        let fetcher = URLSessionRemoteImageFetcher(
            resolver: FakeHostResolver(addresses: ["router.example.com": ["192.168.0.1"]])
        )
        let url = try #require(URL(string: "https://router.example.com/pie.jpg"))
        await #expect(throws: RemoteImageError.unsupportedURL) {
            try await fetcher.fetchImageData(from: url, maxBytes: RemoteRecipeImage.maxBytes)
        }
    }
}

/// Offline server for the live fetcher: every https://8.8.8.8 request is redirected to `https://192.168.0.1/admin`;
/// any other request is recorded (it must never happen) and fails.
private final class RedirectingURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var unexpected: [URL] = []
    static var unexpectedRequests: [URL] { lock.withLock { unexpected } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        if url.host == "8.8.8.8", let target = URL(string: "https://192.168.0.1/admin"),
           let response = HTTPURLResponse(
               url: url, statusCode: 302, httpVersion: "HTTP/1.1", headerFields: ["Location": target.absoluteString]
           ) {
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: response)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocolDidFinishLoading(self)
        } else {
            Self.lock.withLock { Self.unexpected.append(url) }
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
        }
    }

    override func stopLoading() {}
}

@Suite("Picture redirects on the live fetcher")
struct PictureRedirectWiringTests {
    @Test("A public picture redirecting to the home network never reaches it")
    func redirectToPrivateIsNotFollowed() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RedirectingURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let fetcher = URLSessionRemoteImageFetcher(session: session, resolver: FakeHostResolver(addresses: [:]))
        let url = try #require(URL(string: "https://8.8.8.8/pie.jpg"))
        await #expect(throws: (any Error).self) {
            try await fetcher.fetchImageData(from: url, maxBytes: RemoteRecipeImage.maxBytes)
        }
        #expect(!RedirectingURLProtocol.unexpectedRequests.contains { $0.host == "192.168.0.1" })
    }
}
