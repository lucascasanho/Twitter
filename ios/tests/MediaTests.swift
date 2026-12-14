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
        try GIFEncoder.write(asset, seconds: duration, fps: 10, to: output) { _ in }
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
        print("AVFoundation audio/video fixture, animated GIF and HLS checks passed")
    }
}
