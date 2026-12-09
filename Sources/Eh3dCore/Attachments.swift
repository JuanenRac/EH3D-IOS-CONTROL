// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Attachments.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the attachments of an `.eh3d` project, read from the file a person chooses (docs/FORMAT_EH3D.md of EH3D-COMMON): a ZIP with `attachments/index.json` and the bytes under
// `attachments/blobs/<sha256>/00000, 00001...`. The same rules as EH3D-STUDIO and the Android app: only the parts that are asked for are read, nothing is sent anywhere and nothing is run; text and
// pictures are shown, any other kind can only be saved as a copy, and a content that does not have its SHA-256 is refused. The names of the ZIP are never used as paths of the phone.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Compression
import CryptoKit
import Foundation

/// Why a project, or one of its attachments, cannot be read.
public enum Eh3dProblem: Error, Equatable, Sendable { case notProject, unsupported, damaged, tooLarge }

/// The file of a project, read by pieces: only what is asked for is taken into memory.
public protocol ByteSource: Sendable {
    var size: Int64 { get }
    /// Exactly `count` bytes from `from`, or fewer when the file ends before.
    func read(from: Int64, count: Int) throws -> Data
}

public struct MemorySource: ByteSource {
    private let data: Data
    public init(_ data: Data) { self.data = Data(data) }
    public var size: Int64 { Int64(data.count) }
    public func read(from: Int64, count: Int) throws -> Data {
        let start = min(Int(from), data.count)
        return data.subdata(in: start..<min(start + count, data.count))
    }
}

/// The chosen file, read where it is. Access to a file picked outside the app is held while this lives.
public final class FileSource: ByteSource, @unchecked Sendable {
    private let url: URL
    private let handle: FileHandle
    private let scoped: Bool
    private let lock = NSLock()
    public let size: Int64

    public init(url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        do {
            let handle = try FileHandle(forReadingFrom: url)
            self.size = Int64(try handle.seekToEnd())
            self.handle = handle
        } catch {
            if scoped { url.stopAccessingSecurityScopedResource() }
            throw error
        }
        self.url = url
        self.scoped = scoped
    }

    public func read(from: Int64, count: Int) throws -> Data {
        lock.lock(); defer { lock.unlock() }
        try handle.seek(toOffset: UInt64(from))
        var out = Data()
        while out.count < count {
            guard let more = try handle.read(upToCount: count - out.count), !more.isEmpty else { break }
            out.append(more)
        }
        return out
    }

    deinit {
        try? handle.close()
        if scoped { url.stopAccessingSecurityScopedResource() }
    }
}

public struct ZipEntryInfo: Equatable, Sendable {
    public var method: Int
    public var packed: Int64
    public var size: Int64
    public var offset: Int64
    public init(method: Int, packed: Int64, size: Int64, offset: Int64) { self.method = method; self.packed = packed; self.size = size; self.offset = offset }
}

public struct Attachment: Equatable, Sendable {
    public let sha256: String
    public let name: String
    public let size: Int64
    public let kind: String
    /// The address of a file that is not inside, to be written out and never opened by itself.
    public let url: String?
    public let components: [String]
    /// A program, a script, an office file with macros, an archive, a page that can run code or a kind nobody knows: saving it asks first.
    public let asks: Bool
}

public struct Eh3dProject: Sendable {
    public let source: any ByteSource
    public let entries: [String: ZipEntryInfo]
    public let attachments: [Attachment]
}

/// How an attachment is shown: as text, as a picture or not at all.
public enum AttachmentView: String, Sendable { case text, image, nothing = "none" }

public enum Attachments {
    /// The most the app takes: the index, a text or a picture it shows, a copy it saves, one part of an attachment (the suite writes parts of 32 MiB).
    public static let maxIndex: Int64 = 8 * 1024 * 1024
    public static let maxText: Int64 = 1024 * 1024
    public static let maxImage: Int64 = 32 * 1024 * 1024
    public static let maxSave: Int64 = 256 * 1024 * 1024
    public static let maxPart: Int64 = 64 * 1024 * 1024
    public static let mostEntries = 60000
    private static let mostDirectory: Int64 = 32 * 1024 * 1024
    private static let mostShown = 300

    private static let kinds: Set<String> = ["pdf", "markdown", "text", "image", "report", "office", "project", "cad", "video", "audio", "archive"]
    private static let runs = #"\.(exe|msi|com|scr|dll|bat|cmd|ps1|vbs|js|jar|sh|py|pl|rb|lnk|reg|hta|html?|xhtml|svgz?|xml|docm|xlsm|pptm|zip|7z|rar|gz|tar|iso|apk|app|dmg|deb|rpm)$"#
    private static let reserved = #"^(con|prn|aux|nul|com\d|lpt\d)(\..*)?$"#

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func u16(_ b: [UInt8], _ at: Int) -> Int { Int(b[at]) | (Int(b[at + 1]) << 8) }
    private static func u32(_ b: [UInt8], _ at: Int) -> Int64 { Int64(u16(b, at)) | (Int64(u16(b, at + 2)) << 16) }

    private static func exactly(_ source: any ByteSource, _ from: Int64, _ count: Int) throws -> Data {
        guard from >= 0, from + Int64(count) <= source.size else { throw Eh3dProblem.damaged }
        let out = try source.read(from: from, count: count)
        guard out.count == count else { throw Eh3dProblem.damaged }
        return out
    }

    /// False for a name that is not a plain relative path: absolute, with a drive, with a backslash or with a `..`.
    public static func plainPath(_ name: String) -> Bool {
        let s = Array(name.unicodeScalars)
        if s.first == "/" || s.contains("\\") || (s.count > 1 && s[1] == ":") { return false }
        return !s.split(separator: "/", omittingEmptySubsequences: false).contains { Array($0) == [".", "."] }
    }

    /// The entries of the central directory of a ZIP.
    public static func entries(of source: any ByteSource) throws -> [String: ZipEntryInfo] {
        let tailStart = max(0, source.size - 65557)
        let tail = [UInt8](try exactly(source, tailStart, Int(source.size - tailStart)))
        var end = -1
        var i = tail.count - 22
        while i >= 0 {
            if u32(tail, i) == 0x06054b50 { end = i; break }
            i -= 1
        }
        if end < 0 { throw Eh3dProblem.notProject }
        let count = u16(tail, end + 10)
        let length = u32(tail, end + 12)
        let start = u32(tail, end + 16)
        if count == 0xffff || start == 0xffff_ffff || count > mostEntries || length > mostDirectory { throw Eh3dProblem.unsupported }
        let dir = [UInt8](try exactly(source, start, Int(length)))
        var out: [String: ZipEntryInfo] = [:]
        var at = 0
        for _ in 0..<count {
            guard at + 46 <= dir.count, u32(dir, at) == 0x02014b50 else { throw Eh3dProblem.damaged }
            let nameLength = u16(dir, at + 28)
            guard at + 46 + nameLength <= dir.count else { throw Eh3dProblem.damaged }
            let name = String(decoding: dir[(at + 46)..<(at + 46 + nameLength)], as: UTF8.self)
            guard plainPath(name) else { throw Eh3dProblem.damaged }
            out[name] = ZipEntryInfo(method: u16(dir, at + 10), packed: u32(dir, at + 20), size: u32(dir, at + 24), offset: u32(dir, at + 42))
            at += 46 + nameLength + u16(dir, at + 30) + u16(dir, at + 32)
        }
        return out
    }

    /// The content of an entry, never more than it says it has (a file that unpacks to more is refused).
    public static func readEntry(_ source: any ByteSource, _ entry: ZipEntryInfo, most: Int64) throws -> Data {
        if entry.size > most || entry.packed > most + most / 8 + 1024 { throw Eh3dProblem.tooLarge }
        let head = [UInt8](try exactly(source, entry.offset, 30))
        guard u32(head, 0) == 0x04034b50 else { throw Eh3dProblem.damaged }
        let from = entry.offset + 30 + Int64(u16(head, 26) + u16(head, 28))
        let packed = try exactly(source, from, Int(entry.packed))
        switch entry.method {
        case 0:
            guard entry.packed == entry.size else { throw Eh3dProblem.damaged }
            return packed
        case 8:
            return try inflate(packed, size: Int(entry.size))
        default:
            throw Eh3dProblem.unsupported
        }
    }

    /// A raw deflate stream into exactly `size` bytes: one byte of room more shows a content that is longer.
    private static func inflate(_ packed: Data, size: Int) throws -> Data {
        if packed.isEmpty { throw Eh3dProblem.damaged }
        if size == 0 { return Data() }
        var out = [UInt8](repeating: 0, count: size + 1)
        let room = out.count
        let written = packed.withUnsafeBytes { raw -> Int in
            guard let input = raw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_decode_buffer(&out, room, input, raw.count, nil, COMPRESSION_ZLIB)
        }
        guard written == size else { throw Eh3dProblem.damaged }
        return Data(out[0..<size])
    }

    /// A character that is not seen or that reorders the text around it.
    private static func hidden(_ c: Unicode.Scalar) -> Bool {
        switch c.value {
        case 0...0x1f, 0x7f...0x9f, 0x200b...0x200f, 0x2028...0x202e, 0x2060...0x2069, 0xfeff: return true
        default: return false
        }
    }

    private static func text(_ scalars: [Unicode.Scalar]) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    /// A name safe to save under: no folder, no control or text-reordering character, no leading dot or dash.
    public static func safeName(_ name: String) -> String {
        let forbidden: Set<Unicode.Scalar> = ["<", ">", ":", "\"", "/", "\\", "|", "?", "*"]
        var s: [Unicode.Scalar] = name.unicodeScalars.map { hidden($0) || forbidden.contains($0) ? "_" : $0 }
        func space(_ c: Unicode.Scalar) -> Bool { c.properties.isWhitespace }
        while let first = s.first, space(first) || first == "." || first == "-" { s.removeFirst() }
        while let last = s.last, space(last) || last == "." { s.removeLast() }
        let clean = text(Array(s.prefix(150)))
        return clean.isEmpty || matches(clean, reserved) ? "attachment" : clean
    }

    /// A text of the file as it is written out: nothing hidden that could reorder it, and not endless.
    public static func shownText(_ value: String) -> String {
        text(Array(value.unicodeScalars.prefix(mostShown).map { hidden($0) ? "_" : $0 }))
    }

    private static func components(_ list: Any?) -> [String] {
        guard let list = list as? [Any] else { return [] }
        return list.compactMap { item -> String? in
            guard let c = item as? [String: Any] else { return nil }
            let words = ["reference", "value", "manufacturer", "part_number"].compactMap { c[$0] as? String }.joined(separator: " ")
            return words.isEmpty ? nil : shownText(words)
        }
    }

    /// The records of `attachments/index.json`; a record without a proper hash is left out, and a hash is listed once.
    public static func readIndex(_ data: Data) throws -> [Attachment] {
        guard let index = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let list = index["attachments"] as? [Any] else { throw Eh3dProblem.damaged }
        guard (index["schema"] as? NSNumber)?.doubleValue == 1 else { throw Eh3dProblem.unsupported }
        var out: [Attachment] = []
        var seen = Set<String>()
        for item in list {
            guard let raw = item as? [String: Any], let sha = raw["sha256"] as? String, sha.utf8.count == 64, matches(sha, "^[0-9a-f]{64}$"), sha == sha.lowercased(), !seen.contains(sha) else { continue }
            seen.insert(sha)
            let name = safeName(raw["name"] as? String ?? "")
            let kind = (raw["kind"] as? String).flatMap { kinds.contains($0) ? $0 : nil } ?? "other"
            let url = raw["storage"] as? String == "link" ? (raw["url"] as? String).map(shownText) : nil
            let size = max(0, (raw["size"] as? NSNumber)?.int64Value ?? 0)
            let asks = kind == "other" || kind == "archive" || raw["danger"] is String || matches(name, runs)
            out.append(Attachment(sha256: sha, name: name, size: size, kind: kind, url: url, components: components(raw["components"]), asks: asks))
        }
        return out
    }

    public static func open(_ source: any ByteSource) throws -> Eh3dProject {
        let all = try entries(of: source)
        guard all["project.json"] != nil else { throw Eh3dProblem.notProject }
        var list: [Attachment] = []
        if let index = all["attachments/index.json"] { list = try readIndex(try readEntry(source, index, most: maxIndex)) }
        return Eh3dProject(source: source, entries: all, attachments: list)
    }

    /// Hands the bytes of an attachment that is inside the file to `write`, one part at a time, and checks them against its size and its SHA-256.
    /// What was handed over is good only when this returns: on a refusal the caller throws it away.
    public static func copy(_ project: Eh3dProject, _ attachment: Attachment, most: Int64, write: (Data) throws -> Void) throws {
        var parts: [ZipEntryInfo] = []
        while let part = project.entries["attachments/blobs/\(attachment.sha256)/\(String(format: "%05d", parts.count))"] { parts.append(part) }
        let size = parts.reduce(Int64(0)) { $0 + $1.size }
        guard !parts.isEmpty, size == attachment.size else { throw Eh3dProblem.damaged }
        if size > most { throw Eh3dProblem.tooLarge }
        var digest = SHA256()
        for part in parts {
            let bytes = try readEntry(project.source, part, most: min(most, maxPart))
            digest.update(data: bytes)
            try write(bytes)
        }
        let hex = digest.finalize().map { String(format: "%02x", $0) }.joined()
        guard hex == attachment.sha256 else { throw Eh3dProblem.damaged }
    }

    /// The bytes of an attachment that is inside the file, for what is shown.
    public static func read(_ project: Eh3dProject, _ attachment: Attachment, most: Int64) throws -> Data {
        var out = Data()
        try copy(project, attachment, most: most) { out.append($0) }
        return out
    }

    /// Writes a checked copy under the safe name of the attachment in a new folder inside `folder`; nothing is left when it is refused.
    public static func checkedCopy(_ project: Eh3dProject, _ attachment: Attachment, in folder: URL, most: Int64 = maxSave) throws -> URL {
        let own = folder.appendingPathComponent("attachment-copy-\(UUID().uuidString)", isDirectory: true)
        let target = own.appendingPathComponent(safeName(attachment.name), isDirectory: false)
        do {
            try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
            try Data().write(to: target)
            let handle = try FileHandle(forWritingTo: target)
            defer { try? handle.close() }
            try copy(project, attachment, most: most) { try handle.write(contentsOf: $0) }
        } catch {
            try? FileManager.default.removeItem(at: own)
            throw error
        }
        return target
    }

    /// The type of a picture that can be shown without running anything, told by its first bytes; nil for anything else (SVG among them).
    public static func pictureType(_ data: Data) -> String? {
        let b = [UInt8](data.prefix(12))
        func starts(_ x: [UInt8]) -> Bool { b.starts(with: x) }
        if starts([0x89, 0x50, 0x4e, 0x47]) { return "image/png" }
        if starts([0xff, 0xd8, 0xff]) { return "image/jpeg" }
        if starts([0x47, 0x49, 0x46, 0x38]) { return "image/gif" }
        if starts([0x42, 0x4d]) { return "image/bmp" }
        if starts([0x52, 0x49, 0x46, 0x46]), b.count >= 12, Array(b[8..<12]) == Array("WEBP".utf8) { return "image/webp" }
        return nil
    }

    public static func view(of a: Attachment) -> AttachmentView {
        if a.url != nil { return .nothing }
        if a.kind == "image" && !matches(a.name, #"\.svgz?$"#) { return .image }
        if a.kind == "text" || a.kind == "markdown" || a.kind == "report" { return .text }
        return .nothing
    }

    /// A long text cut in pieces of whole lines where it can, so that the screen draws only what is in view.
    public static func textBlocks(_ value: String, most: Int = 2000) -> [String] {
        let s = Array(value.unicodeScalars)
        var out: [String] = []
        var from = 0
        while from < s.count {
            var end = min(from + most, s.count)
            if end < s.count, let line = s[from..<end].lastIndex(of: "\n") { end = line + 1 }
            var block = Array(s[from..<end])
            if block.last == "\n" { block.removeLast() }
            out.append(text(block))
            from = end
        }
        return out
    }

    /// The size of a file in the units a person reads.
    public static func sizeText(_ bytes: Int64) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return String(format: "%.1f KiB", Double(bytes) / 1024) }
        return String(format: "%.1f MiB", Double(bytes) / (1024 * 1024))
    }
}
