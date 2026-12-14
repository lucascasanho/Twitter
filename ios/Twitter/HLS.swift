import AVFoundation
import Foundation

// Only accept finite, clear fMP4 playlists. Resolve every URI against the
// same CDN allowlist, including the selected audio rendition and init maps.
enum HLS {
    struct Playlist {
        let url: URL
        let lines: [String]

        init(_ text: String, url: URL) throws {
            self.url = url
            lines = text.split(whereSeparator: { $0.isNewline }).map { $0.trimmingCharacters(in: .whitespaces) }
            guard lines.first == "#EXTM3U", !lines.contains(where: {
                $0.hasPrefix("#EXT-X-KEY") || $0.hasPrefix("#EXT-X-SESSION-KEY") ||
                $0.hasPrefix("#EXT-X-BYTERANGE") || $0.hasPrefix("#EXT-X-DISCONTINUITY") ||
                $0.hasPrefix("#EXT-X-GAP") || $0.contains("BYTERANGE=")
            }) else { throw MediaError.unsupported }
        }

        func resolve(_ path: String) throws -> URL {
            guard !path.isEmpty, !path.hasPrefix("#"), let result = URL(string: path, relativeTo: url)?.absoluteURL,
                  MediaClip.allowed(result) else { throw MediaError.unsupported }
            return result
        }

        func attribute(_ name: String, in line: String) -> String? {
            guard let range = line.range(of: "(?:^|[:,])" + name + "=", options: .regularExpression) else { return nil }
            let suffix = line[range.upperBound...]
            if suffix.first == "\"" { return String(suffix.dropFirst().prefix(while: { $0 != "\"" })) }
            return String(suffix.prefix(while: { $0 != "," }))
        }

        func best() throws -> [URL] {
            let variants = lines.indices.filter { lines[$0].hasPrefix("#EXT-X-STREAM-INF:") }
            func bitrate(_ index: Int) -> Int { Int(attribute("BANDWIDTH", in: lines[index]) ?? "") ?? 0 }
            guard let index = variants.max(by: { bitrate($0) < bitrate($1) }) else { return [] }
            guard index + 1 < lines.count else { throw MediaError.invalid }
            var result = [try resolve(lines[index + 1])]
            if let group = attribute("AUDIO", in: lines[index]) {
                let tracks = lines.filter {
                    $0.hasPrefix("#EXT-X-MEDIA:") && attribute("TYPE", in: $0) == "AUDIO" &&
                    attribute("GROUP-ID", in: $0) == group
                }
                guard let audio = tracks.first(where: { attribute("DEFAULT", in: $0) == "YES" }) ?? tracks.first
                else { throw MediaError.unsupported }
                if let path = attribute("URI", in: audio) { result.append(try resolve(path)) }
            }
            return result
        }

        func parts() throws -> [URL] {
            let maps = lines.filter { $0.hasPrefix("#EXT-X-MAP:") }
            let segments = lines.filter { !$0.hasPrefix("#") && !$0.isEmpty }
            guard maps.count == 1, let path = attribute("URI", in: maps[0]), lines.contains("#EXT-X-ENDLIST"),
                  lines.last == "#EXT-X-ENDLIST", lines.first(where: { $0.hasPrefix("#EXT-X-MAP:") || !$0.hasPrefix("#") }) == maps.first,
                  !segments.isEmpty, segments.count <= 2000 else { throw MediaError.unsupported }
            return try ([path] + segments).map(resolve)
        }
    }

    static func download(_ url: URL, session: URLSession, to output: URL, loader: MediaLoader,
                         phase: @escaping @Sendable (TransferStep) -> Void, report: @escaping ReportProgress) async throws {
        func load(_ url: URL) async throws -> Playlist {
            let temp = try await loader(url, session, 1024 * 1024) { _ in }
            defer { try? FileManager.default.removeItem(at: temp) }
            return try Playlist(String(contentsOf: temp, encoding: .utf8), url: url)
        }
        let master = try await load(url)
        let selected = try master.best()
        var playlists = [Playlist]()
        if selected.isEmpty { playlists.append(master) }
        for uri in selected { playlists.append(try await load(uri)) }
        let groups = try playlists.map { try $0.parts() }
        let total = groups.reduce(0) { $0 + $1.count }
        var completed = 0
        var remaining = MediaTransfer.maxBytes
        let composition = AVMutableComposition()
        var expectsAudio = false
        for (index, group) in groups.enumerated() {
            let file = output.deletingLastPathComponent().appendingPathComponent("track-\(index).mp4")
            try Data().write(to: file)
            let handle = try FileHandle(forWritingTo: file)
            do {
                for (position, part) in group.enumerated() {
                    try Task.checkCancellation()
                    let temp = try await loader(part, session, min(remaining, 32 * 1024 * 1024)) { _ in }
                    defer { try? FileManager.default.removeItem(at: temp) }
                    let data = try Data(contentsOf: temp, options: .mappedIfSafe)
                    let box = position == 0 ? "moov" : "moof"
                    guard data.count >= 8, data.range(of: Data(box.utf8)) != nil,
                          position == 0 || data.range(of: Data("mdat".utf8)) != nil else { throw MediaError.invalid }
                    guard data.count <= remaining else { throw MediaError.tooLarge }
                    remaining -= Int64(data.count)
                    try handle.write(contentsOf: data)
                    completed += 1
                    report(Double(completed) / Double(total))
                }
                try handle.close()
            } catch {
                try? handle.close()
                throw error
            }
            let asset = AVURLAsset(url: file)
            let types: [AVMediaType] = groups.count == 1 ? [.video, .audio] : [index == 0 ? .video : .audio]
            for type in types {
                guard let source = try await asset.loadTracks(withMediaType: type).first else {
                    if groups.count == 1 && type == .audio { continue }
                    throw MediaError.invalid
                }
                if type == .audio { expectsAudio = true }
                guard let dest = composition.addMutableTrack(withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid)
                else { throw MediaError.unsupported }
                let range = try await source.load(.timeRange)
                try dest.insertTimeRange(range, of: source, at: .zero)
                if type == .video { dest.preferredTransform = try await source.load(.preferredTransform) }
            }
        }
        try Task.checkCancellation()
        phase(.processing)
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough)
        else { throw MediaError.unsupported }
        if #available(iOS 18, macOS 15, *) {
            try await export.export(to: output, as: .mp4)
        } else {
            try await exportLegacy(export, to: output)
        }
        if expectsAudio {
            let audio = try await AVURLAsset(url: output).loadTracks(withMediaType: .audio)
            guard !audio.isEmpty else { throw MediaError.invalid }
        }
        for index in groups.indices {
            try? FileManager.default.removeItem(at: output.deletingLastPathComponent().appendingPathComponent("track-\(index).mp4"))
        }
    }

    // Only cancelExport crosses queues. The exporting task owns all other access.
    private struct Cancellation: @unchecked Sendable {
        let session: AVAssetExportSession
        func cancel() { session.cancelExport() }
    }

    @available(iOS, deprecated: 18)
    @available(macOS, deprecated: 15)
    private static func exportLegacy(_ export: AVAssetExportSession, to output: URL) async throws {
        let cancellation = Cancellation(session: export)
        export.outputURL = output
        export.outputFileType = .mp4
        await withTaskCancellationHandler(operation: { await export.export() }, onCancel: { cancellation.cancel() })
        try Task.checkCancellation()
        guard export.status == .completed else { throw MediaError.unsupported }
    }
}
