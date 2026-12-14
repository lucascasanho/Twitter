import Foundation
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

struct MediaClip {
    let gif: Bool
    let sources: [URL]

    static func allowed(_ url: URL) -> Bool {
        url.scheme == "https" && ["video.twimg.com", "pbs.twimg.com"].contains(url.host ?? "")
            && url.user == nil && url.password == nil && url.port == nil && url.fragment == nil
    }

    static func format(_ url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        if ["mp4","gif","m3u8"].contains(ext) { return ext }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first(where: { $0.name == "format" })?.value?.lowercased() ?? ""
    }

    static func resolution(_ url: URL) -> Int? {
        guard format(url) == "mp4" else { return nil }
        for part in url.pathComponents {
            let dimensions = part.split(separator: "x")
            if dimensions.count == 2, let x = Int(dimensions[0]), let y = Int(dimensions[1]),
               x > 0, y > 0, max(x, y) <= 16384 { return min(x, y) }
        }
        return nil
    }

    var sizes: [Int] { Set(sources.compactMap(Self.resolution)).sorted(by: >) }
    func choosing(_ size: Int) -> MediaClip {
        guard !gif, sizes.contains(size) else { return self }
        let urls = sources.filter { Self.resolution($0) == size }
        return MediaClip(["gif": false, "urls": urls.map(\.absoluteString)]) ?? self
    }

    var videoAlternative: MediaClip? {
        guard gif else { return nil }
        return MediaClip(["gif": false, "urls": sources.map(\.absoluteString)])
    }

    init?(_ body: [String: Any]) {
        guard let strings = body["urls"] as? [String], let animated = body["gif"] as? Bool else { return nil }
        let urls = strings.prefix(24).compactMap { $0.utf8.count <= 4096 ? URL(string: $0) : nil }
            .filter(Self.allowed)
        gif = animated
        // The page passes variants in descending bitrate order. Keep that order within each format.
        sources = (animated ? ["gif", "mp4", "m3u8"] : ["mp4", "m3u8"]).flatMap { ext in
            urls.filter { Self.format($0) == ext }
        }
        if sources.isEmpty { return nil }
    }
}

enum MediaError: LocalizedError {
    case invalid, unsupported, tooLarge, photos, expired, http(Int)
    var errorDescription: String? {
        switch self {
        case .invalid: return "A mídia está indisponível, incompleta ou em um formato inválido."
        case .unsupported: return "Esta transmissão não oferece um MP4 ou HLS fMP4 compatível."
        case .tooLarge: return "A mídia excede o limite de tamanho ou duração para processamento local."
        case .photos: return "Permita adicionar itens ao Fotos nos Ajustes ou escolha Arquivos."
        case .expired: return "O servidor recusou o link ou a mídia expirou. Abra o tweet, puxe para atualizar e tente de novo."
        case .http(let status): return "O servidor de mídia respondeu com HTTP \(status). Tente novamente mais tarde."
        }
    }
}

typealias ReportProgress = @Sendable (Double) -> Void

private final class TransferDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let report: ReportProgress
    private(set) var oversized = false
    let limit: Int64
    init(limit: Int64, report: @escaping ReportProgress) {
        self.limit = limit
        self.report = report
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        // Allow CDN redirects only. Never forward cookies, credentials or headers.
        guard let url = request.url, MediaClip.allowed(url) else { completionHandler(nil); return }
        completionHandler(URLRequest(url: url))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite total: Int64) {
        if totalBytesWritten > limit || total > limit { oversized = true; downloadTask.cancel(); return }
        if total > 0 { report(min(Double(totalBytesWritten) / Double(total), 1)) }
    }
}

typealias MediaLoader = (URL, URLSession, Int64, @escaping ReportProgress) async throws -> URL

enum TransferStep: String {
    case preparing = "Preparando", downloading = "Baixando", processing = "Processando vídeo"
    case converting = "Convertendo GIF", saving = "Salvando", ready = "Pronto para salvar"
    case saved = "Concluído", failed = "Falhou", cancelled = "Cancelado"
}

enum MediaTransfer {
    static let maxBytes: Int64 = 512 * 1024 * 1024

    static func sameFile(_ original: URL, _ destination: URL) -> Bool? {
        do {
            let a = try FileHandle(forReadingFrom: original)
            defer { try? a.close() }
            let b = try FileHandle(forReadingFrom: destination)
            defer { try? b.close() }
            var bytes = 0
            while let chunk = try a.read(upToCount: 65536), !chunk.isEmpty {
                guard try b.read(upToCount: chunk.count) == chunk else { return false }
                bytes += chunk.count
            }
            let extra = try b.read(upToCount: 1)
            return bytes > 0 && (extra?.isEmpty ?? true)
        } catch { return nil }
    }

    static func fetch(_ url: URL, session: URLSession, limit: Int64 = maxBytes,
                      report: @escaping ReportProgress) async throws -> URL {
        try Task.checkCancellation()
        guard MediaClip.allowed(url) else { throw MediaError.invalid }
        let delegate = TransferDelegate(limit: limit, report: report)
        let file: URL, response: URLResponse
        do { (file, response) = try await session.download(for: URLRequest(url: url), delegate: delegate) }
        catch {
            if delegate.oversized { throw MediaError.tooLarge }
            throw error
        }
        do {
            guard let http = response as? HTTPURLResponse, let final = http.url, MediaClip.allowed(final) else {
                throw MediaError.invalid
            }
            if [401,403,404,410].contains(http.statusCode) { throw MediaError.expired }
            if http.statusCode == 206 {
                let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size > 0, http.value(forHTTPHeaderField: "Content-Range") == "bytes 0-\(size - 1)/\(size)" else {
                    throw MediaError.invalid
                }
            } else if http.statusCode != 200 { throw MediaError.http(http.statusCode) }
            let size = Int64(try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
            guard size <= limit else { throw MediaError.tooLarge }
            guard size > 0, response.expectedContentLength < 0 || response.expectedContentLength == size ||
                http.value(forHTTPHeaderField: "Content-Encoding") != nil else { throw MediaError.invalid }
            try Task.checkCancellation()
            return file
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    static func run(_ clip: MediaClip, in folder: URL, loader: MediaLoader = fetch,
                    phase: @escaping @Sendable (TransferStep) -> Void = { _ in }, report: @escaping ReportProgress) async throws -> URL {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 600
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        var failure: Error = MediaError.invalid
        for source in clip.sources {
            try Task.checkCancellation()
            let dir = folder.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let video = dir.appendingPathComponent("Twitter.mp4")
            let animation = dir.appendingPathComponent("Twitter.gif")

            do {
                phase(.downloading)
                report(0)
                switch MediaClip.format(source) {
                case "gif":
                    let temp = try await loader(source, session, 64 * 1024 * 1024, report)
                    defer { try? FileManager.default.removeItem(at: temp) }
                    try FileManager.default.moveItem(at: temp, to: animation)
                    try GIFEncoder.verify(animation)
                    return animation
                case "m3u8":
                    try await HLS.download(source, session: session, to: video, loader: loader, phase: phase, report: report)
                default:
                    let temp = try await loader(source, session, maxBytes, report)
                    defer { try? FileManager.default.removeItem(at: temp) }
                    try FileManager.default.moveItem(at: temp, to: video)
                }
                phase(.processing)
                let asset = AVURLAsset(url: video)
                let duration = try await asset.load(.duration).seconds
                guard duration.isFinite, duration > 0, try await asset.load(.isPlayable),
                      !(try await asset.load(.hasProtectedContent)), let track = try await asset.loadTracks(withMediaType: .video).first
                else { throw MediaError.invalid }
                let probe = AVAssetImageGenerator(asset: asset)
                probe.maximumSize = CGSize(width: 128, height: 128)
                probe.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
                probe.requestedTimeToleranceAfter = probe.requestedTimeToleranceBefore
                let range = try await track.load(.timeRange)
                _ = try await probe.image(at: range.start)
                _ = try await probe.image(at: CMTime(seconds: range.start.seconds + range.duration.seconds * 0.95,
                                                       preferredTimescale: 600))
                try Task.checkCancellation()
                if !clip.gif { return video }
                phase(.converting)
                let fps = try await track.load(.nominalFrameRate)
                try await GIFEncoder.write(asset, seconds: duration, fps: Double(fps), to: animation) {
                    report($0)
                }
                try? FileManager.default.removeItem(at: video)
                return animation
            } catch {
                try? FileManager.default.removeItem(at: dir)
                try Task.checkCancellation()
                failure = error
                if case MediaError.http(429) = error { break }
            }
        }
        throw failure
    }
}

enum GIFEncoder {
    static func verify(_ url: URL, expected: Int? = nil) throws {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetType(source) == UTType.gif.identifier as CFString,
              CGImageSourceGetStatus(source) == .statusComplete else { throw MediaError.invalid }
        let count = CGImageSourceGetCount(source)
        if expected != nil {
            let properties = CGImageSourceCopyProperties(source, nil) as? [String: Any]
            let gif = properties?[kCGImagePropertyGIFDictionary as String] as? [String: Any]
            guard gif?[kCGImagePropertyGIFLoopCount as String] as? Int == 0 else { throw MediaError.invalid }
        }
        guard count > 1, expected == nil || count == expected,
              CGImageSourceCreateImageAtIndex(source, 0, nil) != nil,
              CGImageSourceCreateImageAtIndex(source, count - 1, nil) != nil else { throw MediaError.invalid }
    }

    static func write(_ asset: AVAsset, seconds: Double, fps: Double, to url: URL, report: ReportProgress) async throws {
        guard seconds.isFinite, seconds >= 0.04, seconds <= 60 else { throw MediaError.tooLarge }
        let count = max(2, Int((seconds * min(30, fps.isFinite && fps > 0 ? fps : 24)).rounded()))
        let frames = AVAssetImageGenerator(asset: asset)
        frames.appliesPreferredTrackTransform = true
        frames.maximumSize = CGSize(width: 960, height: 960)
        frames.requestedTimeToleranceBefore = .zero
        frames.requestedTimeToleranceAfter = .zero
        guard let output = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, count, nil)
        else { throw MediaError.invalid }
        CGImageDestinationSetProperties(output, [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
        ] as CFDictionary)
        // Round absolute timestamps to centiseconds so fractional FPS doesn't accumulate drift.
        func ticks(_ index: Int) -> Int { Int((Double(index) * seconds * 100 / Double(count)).rounded()) }
        for i in 0..<count {
            try Task.checkCancellation()
            let time = CMTime(seconds: Double(i) * seconds / Double(count), preferredTimescale: 60000)
            let (image, _) = try await frames.image(at: time)
            autoreleasepool {
                let delay = Double(ticks(i + 1) - ticks(i)) / 100
                CGImageDestinationAddImage(output, image, [
                    kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay,
                                                   kCGImagePropertyGIFUnclampedDelayTime: delay]
                ] as CFDictionary)
            }
            report(Double(i + 1) / Double(count))
        }
        try Task.checkCancellation()
        guard CGImageDestinationFinalize(output) else { throw MediaError.invalid }
        try verify(url, expected: count)
    }
}
