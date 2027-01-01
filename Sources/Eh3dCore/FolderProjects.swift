// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/FolderProjects.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the project files (.eh3d) that EH3D-SERVER lists from its own folder (GET /folder-projects and GET /folder-projects/{id}/branches, contract `eh3d.project-list/1`), read only: the
// phone asks with GET and writes nothing. The server gives no path of the disk and no content of a file; a file it could not read comes as a row with its error code, so one bad file never fails the list.
// The notes of a branch come as codes that the phone says in its own language; a code it does not know is shown as it is. The answer is read field by field, cut to its limits, and an answer that is not the
// contract (or whose `schema` is another) is refused. The Android app has the same rules (model/FolderProjects.kt) and both walk the same file of cases (Cases/folder_projects_cases.json). Simulator
// only: nothing here has talked to a real server.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

public let folderListSchema = "eh3d.project-list/1"

/// The notes of a branch that the server says as codes.
public let folderBranchCodes = ["unknown", "sealed", "encrypted", "signed", "out_of_date"]

/// The most projects, branches, notes and warnings that are read (the server lists at most 500 files), and the longest texts kept (in characters).
public let folderMaxProjects = 500
public let folderMaxBranches = 200
public let folderMaxNotes = 20
public let folderMaxWarnings = 50
private let maxFile = 255
private let maxFolderName = 200
private let maxWord = 80
private let maxHash = 128
private let maxNote = 60
private let maxErrorCode = 40
private let maxMessage = 300
public let folderNoCode = "EH3D-PKG-000"

public struct FolderBranch: Equatable, Sendable {
    public let id: String
    public let app: String
    public let format: String
    public let appVersion: String
    public let files: Int?
    public let hash: String
    public let codes: [String]
    public init(id: String, app: String, format: String, appVersion: String, files: Int?, hash: String, codes: [String]) {
        self.id = id; self.app = app; self.format = format; self.appVersion = appVersion; self.files = files; self.hash = hash; self.codes = codes
    }
}

/// A file of the folder: `errorCode` is not nil for a file the server could not read (then it has no branches).
public struct FolderProject: Equatable, Sendable {
    public let file: String
    public let name: String
    public let id: String
    public let branches: [FolderBranch]
    public let warnings: [String]
    public let errorCode: String?
    public let errorMessage: String
    public init(file: String, name: String, id: String, branches: [FolderBranch], warnings: [String], errorCode: String?, errorMessage: String) {
        self.file = file; self.name = name; self.id = id; self.branches = branches; self.warnings = warnings; self.errorCode = errorCode; self.errorMessage = errorMessage
    }
}

public struct FolderProjects: Equatable, Sendable {
    public let projects: [FolderProject]
    public let truncated: Bool
}

public struct FolderBranches: Equatable, Sendable {
    public let id: String
    public let name: String
    public let branches: [FolderBranch]
    public let warnings: [String]
}

/// What the page shows of the folder: nothing yet (it is read when the person asks), the list, that the server has no folder, or that it could not be read.
public enum FolderView: Equatable, Sendable { case idle, listed, off, failed }

/// `message` is the sentence of the refusal when the view is `.off` or `.failed`; `fresh` holds the branches that were read again, by the identifier of the project.
public struct FolderListing: Equatable, Sendable {
    public let view: FolderView
    public let projects: [FolderProject]
    public let truncated: Bool
    public let message: String
    public let fresh: [String: [FolderBranch]]
    public init(_ view: FolderView, projects: [FolderProject] = [], truncated: Bool = false, message: String = "", fresh: [String: [FolderBranch]] = [:]) {
        self.view = view; self.projects = projects; self.truncated = truncated; self.message = message; self.fresh = fresh
    }
    public static let idle = FolderListing(.idle)
    public func withFresh(_ id: String, _ branches: [FolderBranch]) -> FolderListing {
        var next = fresh
        next[id] = branches
        return FolderListing(view, projects: projects, truncated: truncated, message: message, fresh: next)
    }
}

/// What the page shows after the list could not be read: the plain fact that the server has no folder (409 `project_folder_off`), or a failure.
public func folderViewAfterFailure(code: String) -> FolderView { code == "project_folder_off" ? .off : .failed }

private typealias FolderJson = [String: Any]

private func folderWord(_ json: FolderJson, _ key: String, _ max: Int) -> String { (json[key] as? String).map { cleanAccessText($0, max: max) } ?? "" }

private func folderWords(_ list: Any?, _ count: Int, _ max: Int) -> [String] {
    ((list as? [Any]) ?? []).prefix(count).compactMap { ($0 as? String).map { cleanAccessText($0, max: max) } }.filter { !$0.isEmpty }
}

private func folderObject(_ body: String) -> FolderJson? {
    guard let data = body.data(using: .utf8) else { return nil }
    return (try? JSONSerialization.jsonObject(with: data)) as? FolderJson
}

private func parseFolderBranchList(_ list: [Any]) -> [FolderBranch] {
    var out: [FolderBranch] = []
    for entry in list.prefix(folderMaxBranches) {
        guard let b = entry as? FolderJson else { continue }
        let id = folderWord(b, "id", maxFolderName)
        if id.isEmpty { continue }
        // a count is a number that is not a boolean, finite and not negative; a fraction is cut
        var files: Int?
        if let number = b["files"] as? NSNumber, String(cString: number.objCType) != "c", number.doubleValue.isFinite, number.doubleValue >= 0 { files = LaserObjects.whole(number.doubleValue.rounded(.down)) }
        out.append(FolderBranch(
            id: id, app: folderWord(b, "app", maxWord), format: folderWord(b, "format", maxWord), appVersion: folderWord(b, "app_version", maxWord), files: files,
            hash: folderWord(b, "hash", maxHash), codes: folderWords(b["codes"], folderMaxNotes, maxNote)))
    }
    return out
}

/// The list of an answer; nil when the answer is not the contract (another schema, or no list of projects). A row without a file name is left out.
public func parseFolderProjects(_ body: String) -> FolderProjects? {
    guard let root = folderObject(body), root["schema"] as? String == folderListSchema, let list = root["projects"] as? [Any] else { return nil }
    var out: [FolderProject] = []
    for entry in list.prefix(folderMaxProjects) {
        guard let p = entry as? FolderJson else { continue }
        let file = folderWord(p, "file", maxFile)
        if file.isEmpty { continue }
        let error = p["error"] as? FolderJson
        var errorCode: String?
        if let error = error {
            let code = folderWord(error, "code", maxErrorCode)
            errorCode = code.isEmpty ? folderNoCode : code
        }
        out.append(FolderProject(
            file: file, name: folderWord(p, "name", maxFolderName), id: folderWord(p, "id", maxFolderName), branches: parseFolderBranchList((p["branches"] as? [Any]) ?? []),
            warnings: folderWords(p["warnings"], folderMaxWarnings, maxNote), errorCode: errorCode, errorMessage: error.map { folderWord($0, "message", maxMessage) } ?? ""))
    }
    var truncated = false
    if let number = root["truncated"] as? NSNumber, String(cString: number.objCType) == "c" { truncated = number.boolValue }
    return FolderProjects(projects: out, truncated: truncated)
}

/// The branches of one project of an answer; nil when the answer is not the contract.
public func parseFolderBranches(_ body: String) -> FolderBranches? {
    guard let root = folderObject(body), root["schema"] as? String == folderListSchema, let list = root["branches"] as? [Any] else { return nil }
    return FolderBranches(id: folderWord(root, "id", maxFolderName), name: folderWord(root, "name", maxFolderName), branches: parseFolderBranchList(list), warnings: folderWords(root["warnings"], folderMaxWarnings, maxNote))
}

/// The word of a note of a branch; a code the app does not know is shown as it is.
public func folderCodeWord(_ code: String, _ tr: (String) -> String) -> String {
    switch code {
    case "unknown": return tr("Nota desconocida")
    case "sealed": return tr("Sellada")
    case "encrypted": return tr("Cifrada (sin abrir)")
    case "signed": return tr("Firmada")
    case "out_of_date": return tr("Desactualizada")
    default: return code
    }
}

/// One line of a branch: its name, the program that wrote it with its version, how many files it has and its notes.
public func folderBranchLine(_ b: FolderBranch, _ tr: (String) -> String) -> String {
    let program = (b.app.isEmpty || b.app == "-") ? "-" : (b.appVersion.isEmpty ? b.app : b.app + " " + b.appVersion)
    let line = Translator.fill(tr("Rama %s · programa %s · %s ficheros"), [b.id, program, b.files.map { String($0) } ?? "-"])
    return b.codes.isEmpty ? line : line + " · " + b.codes.map { folderCodeWord($0, tr) }.joined(separator: ", ")
}
