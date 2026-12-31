import Foundation
import Darwin
#if !os(watchOS)
import SwiftUI
import UniformTypeIdentifiers
#endif

/// What Wavely needs to know about a .movpkg HLS package folder.
struct MovpkgInfo {
    let masterRelativePath: String
    let duration: TimeInterval
    let hasVideo: Bool
}

enum MovpkgError: LocalizedError {
    case notAPackage
    case invalidPackage
    case missingPlaylist
    case drmProtected
    case unreadable

    var errorDescription: String? {
        switch self {
        case .notAPackage:
            return "This .movpkg is not a package folder. Choose a .movpkg file from this device."
        case .invalidPackage:
            return "This .movpkg is incomplete: root.xml, boot.xml, or its Data folder is missing."
        case .missingPlaylist:
            return "This .movpkg has no readable HLS playlist."
        case .drmProtected:
            return "This .movpkg is protected by Apple Music (FairPlay). It can only play in the Music app. Choose an unencrypted .movpkg."
        case .unreadable:
            return "Couldn't read this .movpkg."
        }
    }
}

/// Reads .movpkg packages. On disk a .movpkg is an HLS package folder with
/// root.xml, boot.xml, and a Data folder holding the master playlist.
/// Encrypted Apple Music downloads use FairPlay keys and can't play in Wavely.
enum Movpkg {
    static let fileExtension = "movpkg"

    static func isMovpkg(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == fileExtension
    }

    static func inspect(packageURL: URL) throws -> MovpkgInfo {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: packageURL.path, isDirectory: &isDir) else { throw MovpkgError.unreadable }
        guard isDir.boolValue else { throw MovpkgError.notAPackage }

        let masterRelativePath = try findMasterPlaylist(in: packageURL)
        let masterURL = packageURL.appendingPathComponent(masterRelativePath)
        guard let masterText = try? String(contentsOf: masterURL, encoding: .utf8) else { throw MovpkgError.missingPlaylist }
        try checkNotProtected(masterText)

        let masterDir = (masterRelativePath as NSString).deletingLastPathComponent

        // Find the first variant playlist in the master playlist.
        var variantURI: String?
        var streamInfo: String?
        for rawLine in masterText.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if line.hasPrefix("#EXT-X-STREAM-INF:") {
                streamInfo = line
            } else if !line.hasPrefix("#"), streamInfo != nil {
                variantURI = line
                break
            }
        }
        var hasVideo = streamInfo.map(streamIsVideo) ?? false

        let mediaRelativePath: String
        let mediaText: String
        if let variantURI, let resolved = resolve(relativePath: variantURI, against: masterDir) {
            mediaRelativePath = resolved
            let mediaURL = packageURL.appendingPathComponent(resolved)
            guard let text = try? String(contentsOf: mediaURL, encoding: .utf8) else { throw MovpkgError.missingPlaylist }
            mediaText = text
        } else {
            mediaRelativePath = masterRelativePath
            mediaText = masterText
        }
        try checkNotProtected(mediaText)

        if !hasVideo {
            hasVideo = mediaText.contains("avc1") || mediaText.contains("hvc1")
                || mediaText.contains("hev1") || mediaText.contains("vp09") || mediaText.contains("av01")
        }
        return MovpkgInfo(
            masterRelativePath: mediaRelativePath,
            duration: parseDuration(mediaText),
            hasVideo: hasVideo
        )
    }

    // MARK: - Package lookup

    private static func findMasterPlaylist(in packageURL: URL) throws -> String {
        let fm = FileManager.default
        let rootXML = packageURL.appendingPathComponent("root.xml")
        let bootXML = packageURL.appendingPathComponent("boot.xml")
        guard fm.fileExists(atPath: rootXML.path) || fm.fileExists(atPath: bootXML.path) else {
            throw MovpkgError.invalidPackage
        }

        if let boot = try? String(contentsOf: bootXML, encoding: .utf8) {
            let dataDir = (firstMatch(#"<DataItems[^>]*Directory="([^"]+)""#, in: boot) ?? "Data")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            for block in allMatches(#"<DataItem>([\s\S]*?)</DataItem>"#, in: boot) where block.contains("<Role>Master</Role>") {
                guard let rawPath = firstMatch(#"<DataPath>\s*([^<]+?)\s*</DataPath>"#, in: block) else { continue }
                let cleaned = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
                let relative = dataDir.isEmpty ? cleaned : dataDir + "/" + cleaned
                if fm.fileExists(atPath: packageURL.appendingPathComponent(relative).path) {
                    return relative
                }
            }
        }

        let dataURL = packageURL.appendingPathComponent("Data")
        if let names = try? fm.contentsOfDirectory(atPath: dataURL.path) {
            let playlists = names.filter { $0.lowercased().hasSuffix(".m3u8") }.sorted()
            if let master = playlists.first(where: { $0.lowercased().contains("master") }) ?? playlists.first {
                return "Data/" + master
            }
        }

        if let names = try? fm.contentsOfDirectory(atPath: packageURL.path) {
            let playlists = names.filter { $0.lowercased().hasSuffix(".m3u8") }.sorted()
            if let master = playlists.first(where: { $0.lowercased().contains("master") }) ?? playlists.first {
                return master
            }
            for name in names where name != "Data" {
                let subURL = packageURL.appendingPathComponent(name)
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: subURL.path, isDirectory: &isDir), isDir.boolValue else { continue }
                if let subNames = try? fm.contentsOfDirectory(atPath: subURL.path),
                   let playlist = subNames.filter({ $0.lowercased().hasSuffix(".m3u8") }).sorted().first {
                    return name + "/" + playlist
                }
            }
        }
        throw MovpkgError.missingPlaylist
    }

    private static func checkNotProtected(_ text: String) throws {
        if text.contains("skd://") || text.contains("com.apple.streamingkeydelivery") || text.contains("SAMPLE-AES") {
            throw MovpkgError.drmProtected
        }
    }

    private static func streamIsVideo(_ line: String) -> Bool {
        if line.contains("RESOLUTION=") { return true }
        for codec in ["avc1", "hvc1", "hev1", "vp09", "av01"] where line.contains(codec) {
            return true
        }
        return false
    }

    private static func parseDuration(_ text: String) -> TimeInterval {
        let pattern = "#EXTINF:([0-9]+(?:\\.[0-9]+)?)"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return 0 }
        let ns = text as NSString
        var total: TimeInterval = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) where match.numberOfRanges > 1 {
            total += TimeInterval(ns.substring(with: match.range(at: 1))) ?? 0
        }
        return total
    }

    private static func resolve(relativePath: String, against directory: String) -> String? {
        let decoded = relativePath.removingPercentEncoding ?? relativePath
        let lower = decoded.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("skd://") { return nil }
        var parts: [String] = decoded.hasPrefix("/") ? [] : directory.split(separator: "/").map(String.init)
        for component in decoded.split(separator: "/", omittingEmptySubsequences: true) {
            let piece = String(component)
            if piece == "." { continue }
            if piece == ".." {
                guard parts.popLast() != nil else { return nil }
            } else {
                parts.append(piece)
            }
        }
        return parts.isEmpty ? nil : parts.joined(separator: "/")
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > 1 else { return nil }
        return ns.substring(with: match.range(at: 1))
    }

    private static func allMatches(_ pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { match in
            guard match.numberOfRanges > 1 else { return nil }
            return ns.substring(with: match.range(at: 1))
        }
    }
}

// MARK: - Loopback HTTP server

/// Serves one .movpkg folder to AVPlayer on 127.0.0.1. AVPlayer can't read HLS
/// playlists from file URLs, so the package is served over local HTTP instead.
final class LocalHTTPServer {
    private let root: URL
    private let queue = DispatchQueue(label: "com.wavely.movpkg-server", qos: .userInitiated)
    private let lock = NSLock()
    private var listenFD: Int32 = -1
    private var running = false
    private(set) var port: UInt16 = 0

    init(root: URL) {
        self.root = root.standardizedFileURL
    }

    deinit {
        stop()
    }

    /// Starts serving and returns the URL of the master playlist.
    func start(masterRelativePath: String) throws -> URL {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw MovpkgError.unreadable }
        var yes: Int32 = 1
        let optionSize = socklen_t(MemoryLayout<Int32>.size)
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, optionSize)
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, optionSize)

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = 0
        address.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let addressSize = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, addressSize) }
        }
        guard bound == 0, listen(fd, 16) == 0 else {
            close(fd)
            throw MovpkgError.unreadable
        }

        var local = sockaddr_in()
        var localSize = addressSize
        let named = withUnsafeMutablePointer(to: &local) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &localSize) }
        }
        guard named == 0 else {
            close(fd)
            throw MovpkgError.unreadable
        }
        port = UInt16(bigEndian: local.sin_port)

        lock.lock()
        listenFD = fd
        running = true
        lock.unlock()

        queue.async { [weak self] in self?.acceptLoop(fd) }

        let encodedPath = masterRelativePath
            .split(separator: "/")
            .map { String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0) }
            .joined(separator: "/")
        guard let url = URL(string: "http://127.0.0.1:\(port)/\(encodedPath)") else {
            stop()
            throw MovpkgError.unreadable
        }
        return url
    }

    func stop() {
        lock.lock()
        running = false
        let fd = listenFD
        listenFD = -1
        lock.unlock()
        guard fd >= 0 else { return }
        shutdown(fd, SHUT_RDWR)
        close(fd)
    }

    private func acceptLoop(_ fd: Int32) {
        while true {
            lock.lock()
            let active = running
            lock.unlock()
            if !active { break }

            var clientAddress = sockaddr_in()
            var clientSize = socklen_t(MemoryLayout<sockaddr_in>.size)
            let client = withUnsafeMutablePointer(to: &clientAddress) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { accept(fd, $0, &clientSize) }
            }
            if client < 0 {
                if errno == EINTR { continue }
                break
            }
            handleClient(client)
            close(client)
        }
    }

    private func handleClient(_ client: Int32) {
        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        let timeoutSize = socklen_t(MemoryLayout<timeval>.size)
        setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &timeout, timeoutSize)
        setsockopt(client, SOL_SOCKET, SO_SNDTIMEO, &timeout, timeoutSize)

        let terminator = Data("\r\n\r\n".utf8)
        var request = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while request.count < 65536 {
            let count = recv(client, &buffer, buffer.count, 0)
            if count <= 0 { break }
            request.append(buffer, count: count)
            if request.range(of: terminator) != nil { break }
        }
        guard let headEnd = request.range(of: terminator),
              let head = String(data: request.subdata(in: 0..<headEnd.lowerBound), encoding: .utf8) else { return }

        let lines = head.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return }
        let parts = requestLine.split(separator: " ", maxSplits: 2).map(String.init)
        guard parts.count >= 2 else { return }
        let method = parts[0].uppercased()
        let pathPart = parts[1].split(separator: "?", maxSplits: 1).first.map(String.init) ?? parts[1]
        guard let decodedPath = pathPart.removingPercentEncoding else {
            send404(client)
            return
        }

        var components: [String] = []
        for component in decodedPath.split(separator: "/") {
            let piece = String(component)
            if piece == ".." {
                send404(client)
                return
            }
            if piece == "." || piece.isEmpty { continue }
            components.append(piece)
        }
        let fileURL = components.isEmpty
            ? root
            : components.reduce(root) { $0.appendingPathComponent($1) }.standardizedFileURL
        guard fileURL.path.hasPrefix(root.path + "/") || fileURL.path == root.path else {
            send404(client)
            return
        }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: fileURL.path, isDirectory: &isDir), !isDir.boolValue,
              let data = try? Data(contentsOf: fileURL) else {
            send404(client)
            return
        }

        var start = 0
        var end = max(0, data.count - 1)
        var isPartial = false
        if let rangeLine = lines.first(where: { $0.lowercased().hasPrefix("range:") }),
           let colon = rangeLine.firstIndex(of: ":"),
           let spec = Optional(rangeLine[rangeLine.index(after: colon)...].trimmingCharacters(in: .whitespaces)),
           spec.hasPrefix("bytes="), !data.isEmpty {
            let bounds = spec.dropFirst("bytes=".count).split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
            if bounds.count == 2 {
                if bounds[0].isEmpty, let suffix = Int(bounds[1]) {
                    start = max(0, data.count - suffix)
                    end = data.count - 1
                } else {
                    if let value = Int(bounds[0]) { start = max(0, min(value, data.count - 1)) }
                    if let value = Int(bounds[1]) { end = min(value, data.count - 1) }
                }
                if end >= start { isPartial = true }
            }
        }
        let body = (!data.isEmpty && start <= end) ? data.subdata(in: start..<(end + 1)) : Data()
        let ext = fileURL.pathExtension.lowercased()
        var header = isPartial ? "HTTP/1.1 206 Partial Content\r\n" : "HTTP/1.1 200 OK\r\n"
        header += "Content-Type: \(contentType(for: ext))\r\n"
        header += "Content-Length: \(body.count)\r\n"
        header += "Accept-Ranges: bytes\r\n"
        if isPartial {
            header += "Content-Range: bytes \(start)-\(end)/\(data.count)\r\n"
        }
        header += "Cache-Control: no-cache\r\nConnection: close\r\n\r\n"
        sendAll(client, Data(header.utf8))
        if method != "HEAD" {
            sendAll(client, body)
        }
    }

    private func contentType(for ext: String) -> String {
        switch ext {
        case "m3u8": return "application/vnd.apple.mpegurl"
        case "ts": return "video/mp2t"
        case "m4s", "mp4", "m4v", "mov": return "video/mp4"
        case "m4a", "aac": return "audio/mp4"
        case "mp3": return "audio/mpeg"
        default: return "application/octet-stream"
        }
    }

    private func send404(_ client: Int32) {
        let response = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
        sendAll(client, Data(response.utf8))
    }

    private func sendAll(_ client: Int32, _ data: Data) {
        guard !data.isEmpty else { return }
        var sent = 0
        data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.bindMemory(to: UInt8.self).baseAddress else { return }
            while sent < data.count {
                let count = send(client, base + sent, data.count - sent, 0)
                if count <= 0 {
                    if errno == EINTR { continue }
                    break
                }
                sent += count
            }
        }
    }
}

// MARK: - Picker

/// Small button that asks the parent screen to open its .movpkg file picker.
struct MovpkgImportButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 13, weight: .heavy))
                Text("Add .movpkg")
                    .font(.wavely(12))
            }
            .foregroundColor(WavelyColors.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                Capsule(style: .continuous)
                    .fill(WavelyColors.card)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(WavelyColors.hairline, lineWidth: 1)
                    )
            )
        }
        .wavelyButton()
    }
}

/// Presents the picker for unencrypted .movpkg packages.
struct MovpkgImporterModifier: ViewModifier {
    @EnvironmentObject var services: AppServices
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        #if os(watchOS) || os(tvOS)
        content
        #else
        content.fileImporter(
            isPresented: $isPresented,
            allowedContentTypes: LocalMusicLibrary.movpkgContentTypes,
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task { await services.localMusic.importFiles([url]) }
            case .failure(let error):
                services.localMusic.lastImportError = "Couldn't open the .movpkg. \(error.localizedDescription)"
            }
        }
        #endif
    }
}
