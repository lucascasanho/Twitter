import SwiftUI
import UniformTypeIdentifiers
import CoreTransferable

extension UTType {
    static let twitterDraft = UTType(exportedAs: "social.espelunca.twitter.draft", conformingTo: .data)
}

/// Explicit, portable draft. Never store session, destinations or account metadata.
struct TweetDraft: Codable, FileDocument, Transferable {
    static let maximum = 8 * 1024 * 1024
    static var readableContentTypes: [UTType] { [.twitterDraft] }
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .twitterDraft)
    }

    var text = ""
    var data: Data?
    var mime: String?
    var valid: Bool {
        guard text.utf16.count <= 50000 else { return false }
        if let data {
            return !data.isEmpty && data.count <= Self.maximum &&
                ["image/jpeg","image/png","image/gif","image/heic","image/webp","video/mp4","video/quicktime"].contains(mime ?? "")
        }
        return mime == nil
    }
    var empty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && data == nil }
    init(text: String = "") { self.text = text }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self = try Self.read(bytes)
    }
    static func read(_ data: Data) throws -> Self {
        guard data.count <= 12 * 1024 * 1024 else { throw CocoaError(.fileReadTooLarge) }
        let draft = try JSONDecoder().decode(Self.self, from: data)
        guard draft.valid else { throw CocoaError(.fileReadCorruptFile) }
        return draft
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard valid else { throw CocoaError(.fileWriteUnknown) }
        return FileWrapper(regularFileWithContents: try JSONEncoder().encode(self))
    }
}
