import AVFoundation
import ImageIO
import Foundation

@main
struct MediaTests {
    static func main() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let base = "https://video.twimg.com/"
        let clip = MediaClip(["gif": true, "urls": [base+"a.m3u8",base+"b.mp4",base+"c.gif","https://evil.example/a.gif"]])!
        precondition(clip.sources.map(\.pathExtension) == ["gif","mp4","m3u8"])
        precondition(clip.videoAlternative?.sources.map(\.pathExtension) == ["mp4","m3u8"])
        let variants = MediaClip(["gif":false,"urls":[base+"vid/avc1/1280x720/high.mp4",base+"vid/360x640/low.mp4"]])!
        precondition(variants.sizes == [720,360])
        precondition(variants.choosing(360).sources.map(\.lastPathComponent) == ["low.mp4"])
        precondition(variants.choosing(1080).sources == variants.sources)
        let queryGIF = MediaClip(["gif":true,"urls":["https://pbs.twimg.com/media/abc?format=gif&name=orig"]])!
        precondition(queryGIF.videoAlternative == nil)
        precondition(MediaClip.format(queryGIF.sources[0]) == "gif")
        for bad in ["http://video.twimg.com/a.mp4","https://video.twimg.com.evil.example/a.mp4","https://user@video.twimg.com/a.mp4"] {
            precondition(MediaClip(["gif":false,"urls":[bad]]) == nil)
        }
        let url = URL(string: base+"main.m3u8")!
        let master = try HLS.Playlist("""
        #EXTM3U
        #EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aac",DEFAULT=YES,URI="a.m3u8"
        #EXT-X-STREAM-INF:BANDWIDTH=100
        low.m3u8
        #EXT-X-STREAM-INF:BANDWIDTH=900,AUDIO="aac"
        high.m3u8
        """, url: url)
        let chosen = try master.best()
        precondition(chosen.map(\.lastPathComponent) == ["high.m3u8","a.m3u8"])
        let parts = try HLS.Playlist("#EXTM3U\n#EXT-X-MAP:URI=\"init.mp4\"\n1.m4s\n#EXT-X-ENDLIST",url: url).parts()
        precondition(parts.map(\.lastPathComponent) == ["init.mp4","1.m4s"])
        precondition((try? master.resolve("https://evil.example/init.mp4")) == nil)
        precondition((try? HLS.Playlist("#EXTM3U\n#EXT-X-KEY:METHOD=AES-128", url: url)) == nil)

        let input = URL(fileURLWithPath: CommandLine.arguments[1])
        let asset = AVURLAsset(url: input)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        let video = try await asset.loadTracks(withMediaType: .video)
        let duration = try await asset.load(.duration).seconds
        precondition(audio.count == 1 && video.count == 1 && abs(duration - 1) < 0.05)
        let output = dir.appendingPathComponent("animation.gif")
        try await GIFEncoder.write(asset, seconds: duration, fps: 10, to: output) { _ in }
        try GIFEncoder.verify(output, expected: 10)
        do {
            try GIFEncoder.verify(input)
            fatalError("An MP4 is not a GIF")
        } catch MediaError.invalid {}
        let source = CGImageSourceCreateWithURL(output as CFURL, nil)!
        let properties = CGImageSourceCopyProperties(source, nil) as! [String: Any]
        let gif = properties[kCGImagePropertyGIFDictionary as String] as! [String: Any]
        precondition(gif[kCGImagePropertyGIFLoopCount as String] as? Int == 0)
        var seconds = 0.0
        var distinct = Set<Data>()
        for i in 0..<10 {
            let info = CGImageSourceCopyPropertiesAtIndex(source,i,nil) as! [String: Any]
            let frame = info[kCGImagePropertyGIFDictionary as String] as! [String: Any]
            seconds += frame[kCGImagePropertyGIFDelayTime as String] as! Double
            let image = CGImageSourceCreateImageAtIndex(source,i,nil)!
            precondition(image.width == 96 && image.height == 64)
            distinct.insert(image.dataProvider!.data! as Data)
        }
        precondition(abs(seconds - duration) < 0.02 && distinct.count > 1)
        // Feed synthetic bytes through the actual transfer pipeline, with no network or credentials.
        let original = try Data(contentsOf: input)
        let fragmented = try Data(contentsOf: input.deletingLastPathComponent().appendingPathComponent("fragmented.mp4"))
        let offset = fragmented.range(of: Data("moof".utf8))!.lowerBound - 4
        let loader: MediaLoader = { url, _, _, report in
            let file = dir.appendingPathComponent(UUID().uuidString)
            switch url.lastPathComponent {
            case "broken.mp4": try Data("html".utf8).write(to: file)
            case "video.mp4": try original.write(to: file)
            case "main.m3u8":
                try Data("#EXTM3U\n#EXT-X-MAP:URI=\"init.mp4\"\n1.m4s\n#EXT-X-ENDLIST".utf8).write(to: file)
            case "init.mp4": try fragmented.prefix(offset).write(to: file)
            case "1.m4s": try fragmented.dropFirst(offset).write(to: file)
            case "original.gif": try FileManager.default.copyItem(at: output, to: file)
            default: throw MediaError.invalid
            }
            report(1)
            return file
        }
        func transfer(_ path: String, gif: Bool = false) async throws -> URL {
            let item = MediaClip(["gif":gif,"urls":[base+path]])!
            return try await MediaTransfer.run(item, in: dir, loader: loader) { _ in }
        }
        let copy = try await transfer("video.mp4")
        let exported = dir.appendingPathComponent("delivery.mp4")
        try FileManager.default.copyItem(at: copy, to: exported)
        precondition(MediaTransfer.sameFile(copy, exported) == true)
        try original.prefix(50).write(to: exported)
        precondition(MediaTransfer.sameFile(copy, exported) == false)
        do { _ = try await transfer("broken.mp4"); fatalError("Expected rejection") } catch {}
        let fallback = MediaClip(["gif":false,"urls":[base+"missing.mp4",base+"video.mp4"]])!
        let fallbackURL = try await MediaTransfer.run(fallback, in: dir, loader: loader) { _ in }
        let fallbackData = try Data(contentsOf: fallbackURL)
        precondition(fallbackData == original)
        let bytes = try Data(contentsOf: copy)
        precondition(bytes == original)
        let direct = try await transfer("original.gif", gif: true)
        let directBytes = try Data(contentsOf: direct)
        let generatedBytes = try Data(contentsOf: output)
        precondition(directBytes == generatedBytes)
        let converted = try await transfer("video.mp4", gif: true)
        try GIFEncoder.verify(converted, expected: 10)
        let saved = try await transfer("main.m3u8")
        let muxed = AVURLAsset(url: saved)
        let streams = try await muxed.loadTracks(withMediaType: .audio)
        let tracks = try await muxed.loadTracks(withMediaType: .video)
        precondition(streams.count == 1 && tracks.count == 1)
        let before = try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
        let interrupted: MediaLoader = { _, _, _, _ in
            withUnsafeCurrentTask { $0?.cancel() }
            throw CancellationError()
        }
        let task = Task {
            try await MediaTransfer.run(clip, in: dir, loader: interrupted) { _ in }
        }
        do {
            _ = try await task.value
            fatalError("Cancellation expected")
        } catch is CancellationError {}
        let after = try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
        precondition(before == after)
        print("MP4/GIF byte preservation, HLS mux, cancellation and cleanup passed")
        print("AVFoundation audio/video fixture, animated GIF and HLS checks passed")
    }
}
