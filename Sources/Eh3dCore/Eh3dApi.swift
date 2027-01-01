// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Eh3dApi.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the client of the API of EH3D-SERVER (docs/API.md of that project): URLSession with async/await, one request at a time, JSON read by the parsers of Models.swift.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// Who is signed in: the token (a login's or a program's), the name and the role (`viewer`, `operator` or `admin`); the id of the login and the seconds it lasts, when the server says them.
public struct Login: Equatable, Sendable {
    public let token: String
    public let name: String
    public let role: String
    public let sessionId: String
    public let expiresS: Int
    public init(token: String, name: String, role: String, sessionId: String = "", expiresS: Int = 0) {
        self.token = token; self.name = name; self.role = role; self.sessionId = sessionId; self.expiresS = expiresS
    }
}

/// The application this app says it logs in for (`POST /auth/login`): the server keeps it with the login and in the audit.
public let loginApp = "ios"

/// The client of the API. It follows the client of the suite (docs/SERVER_CLIENT.md of EH3D-COMMON): every try has `settings.timeoutS` seconds; after a failure on the network it waits 200 ms, 400 ms... and tries
/// again up to `retries` more times, and a POST is never sent twice (only a connection that could not be made is tried again for any method); a login that is in the last quarter of its life is renewed by itself
/// before the next request; a 401 makes it forget the token. `pause` and `clockMs` are the waiting and the clock, so the tests do not wait.
public final class Eh3dApi: @unchecked Sendable {
    private let origin: String
    public var token: String
    /// The time-out, the retries and the search on the network; the app changes them while it runs.
    public var settings: ConnectionSettings
    /// Whether a request renews a login that is in the last quarter of its life; the tests turn it off.
    public var autoRefresh = true
    private let urlSession: URLSession
    private let version: String
    private let pause: @Sendable (Int) async -> Void
    private let clockMs: @Sendable () -> Int64

    // How long the login lasts and when it ends (milliseconds of `clockMs`); 0 while the app does not know. Always touched through `lock`.
    private let lock = NSLock()
    private var lifeTotalS = 0
    private var expiresAtMs: Int64 = 0
    private var renewing = false

    public init(origin: String, token: String = "", settings: ConnectionSettings = ConnectionSettings(), session: URLSession = .shared, version: String = "0.0.1",
                pause: @escaping @Sendable (Int) async -> Void = { ms in _ = try? await Task.sleep(nanoseconds: UInt64(max(ms, 0)) * 1_000_000) },
                clockMs: @escaping @Sendable () -> Int64 = { Int64(DispatchTime.now().uptimeNanoseconds / 1_000_000) }) {
        self.origin = origin.hasSuffix("/") ? String(origin.dropLast()) : origin
        self.token = token
        self.settings = settings
        self.urlSession = session
        self.version = version
        self.pause = pause
        self.clockMs = clockMs
    }

    /// Takes the life of a login the server has just told (`expires_s`), counted from now.
    private func adoptLife(_ expiresS: Int) {
        if expiresS <= 0 { return }
        let now = clockMs()
        lock.lock(); defer { lock.unlock() }
        if lifeTotalS <= 0 || expiresS > lifeTotalS { lifeTotalS = expiresS }
        expiresAtMs = now + Int64(expiresS) * 1000
    }

    private func forgetToken() {
        token = ""
        lock.lock(); defer { lock.unlock() }
        lifeTotalS = 0; expiresAtMs = 0
    }

    /// True when this call took the right to renew (a login in the last quarter of its life that nobody is renewing).
    private func beginRenewal() -> Bool {
        let now = clockMs()
        lock.lock(); defer { lock.unlock() }
        if renewing || !RefreshRule.due(totalS: lifeTotalS, leftS: Int((expiresAtMs - now) / 1000)) { return false }
        renewing = true
        return true
    }

    private func endRenewal() { lock.lock(); defer { lock.unlock() }; renewing = false }

    private func request(_ path: String, method: String, body: String?) throws -> URLRequest {
        guard let url = URL(string: origin + "/api/v1" + path) else { throw ApiError(status: 0, code: "bad_address", detail: path) }
        var r = URLRequest(url: url, timeoutInterval: TimeInterval(settings.timeoutS))
        r.httpMethod = method
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.setValue("EH3D-IOS-CONTROL/\(version)", forHTTPHeaderField: "User-Agent")
        if !token.isEmpty { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            r.httpBody = body.data(using: .utf8)
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return r
    }

    /// The failures of the system that say the connection was never made, so nothing of the request went out and any method may be tried again.
    static func neverSent(_ code: URLError.Code) -> Bool {
        switch code {
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .notConnectedToInternet: return true
        default: return false
        }
    }

    /// The longest answer of the server that is read: a server or a proxy on the network that sends more cannot fill the memory of the phone (the answer ends as `download_too_big`).
    public static let apiMaxBytes = 16 * 1024 * 1024

    /// One try.
    private func once(_ path: String, method: String, body: String?, timeoutS: Int? = nil) async throws -> String {
        let (bytes, response): (URLSession.AsyncBytes, URLResponse)
        var asked = try request(path, method: method, body: body)
        if let timeoutS { asked.timeoutInterval = TimeInterval(timeoutS) }
        do { (bytes, response) = try await urlSession.bytes(for: asked) }
        catch let error as ApiError { throw error }
        catch let error as URLError { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription, neverSent: Eh3dApi.neverSent(error.code)) }
        catch { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription) }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let limit = Eh3dApi.apiMaxBytes
        if response.expectedContentLength > Int64(limit) { throw ApiError(status: status, code: "download_too_big", detail: "the answer is longer than \(limit) bytes") }
        var data = Data()
        do {
            for try await byte in bytes {
                data.append(byte)
                if data.count > limit { throw ApiError(status: status, code: "download_too_big", detail: "the answer is longer than \(limit) bytes") }
            }
        }
        catch let error as ApiError { throw error }
        catch { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription) }
        let text = String(data: data, encoding: .utf8) ?? ""
        if !(200...299).contains(status) {
            let e = describeError(status: status, body: text)
            // the server refused the login: the token is forgotten here, and nothing else asks with it (the person signs in again)
            if status == 401 && !token.isEmpty && !path.hasSuffix("/login") { forgetToken() }
            throw ApiError(status: status, code: e.code, detail: e.detail.isEmpty ? e.code : e.detail)
        }
        // another web service (a router, a proxy page) answers 200 with something that is not JSON: that is an error to show, never an order that was taken
        if (try? JSONSerialization.jsonObject(with: data)) == nil { throw ApiError(status: status, code: "bad_json", detail: "the answer is not JSON") }
        return text
    }

    /// One try of the light view of the settings: `If-None-Match` carries the ETag of the last answer, a `304` is `.notModified`, and an answer longer than `lightMaxBytes` is never read to the end (it ends as
    /// the error `download_too_big`). The text is not checked here: the model reads it whole or refuses it. The cache of the system is not used: the tag is kept by the app.
    private func onceLight(etag: String?) async throws -> LightReply {
        var r = try request(lightPath, method: "GET", body: nil)
        r.cachePolicy = .reloadIgnoringLocalCacheData
        if let etag { r.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        let (bytes, response): (URLSession.AsyncBytes, URLResponse)
        do { (bytes, response) = try await urlSession.bytes(for: r) }
        catch let error as ApiError { throw error }
        catch let error as URLError { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription, neverSent: Eh3dApi.neverSent(error.code)) }
        catch { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription) }
        let http = response as? HTTPURLResponse
        let status = http?.statusCode ?? 0
        if status == 304 { return .notModified }
        if !(200...299).contains(status) {
            var body = Data()
            do { for try await byte in bytes { body.append(byte); if body.count >= 4096 { break } } } catch {}
            let e = describeError(status: status, body: String(data: body, encoding: .utf8) ?? "")
            if status == 401 && !token.isEmpty { forgetToken() }
            throw ApiError(status: status, code: e.code, detail: e.detail.isEmpty ? e.code : e.detail)
        }
        if response.expectedContentLength > Int64(lightMaxBytes) { throw ApiError(status: status, code: "download_too_big", detail: "the answer is longer than \(lightMaxBytes) bytes") }
        var data = Data()
        do {
            for try await byte in bytes {
                data.append(byte)
                if data.count > lightMaxBytes { throw ApiError(status: status, code: "download_too_big", detail: "the answer is longer than \(lightMaxBytes) bytes") }
            }
        }
        catch let error as ApiError { throw error }
        catch { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription) }
        return .fresh(text: String(data: data, encoding: .utf8) ?? "", etag: http?.value(forHTTPHeaderField: "ETag"))
    }

    /// Renews the login first when it is in the last quarter of its life; a failure here is left to the request itself to find out.
    private func renewIfDue(_ path: String) async {
        if !autoRefresh || token.isEmpty || path.hasPrefix("/auth/") || path.hasSuffix("/login") { return }
        if !beginRenewal() { return }
        _ = try? await refresh()
        endRenewal()
    }

    private func call(_ path: String, method: String = "GET", body: String? = nil) async throws -> String {
        await renewIfDue(path)
        var retry = 0
        while true {
            do { return try await once(path, method: method, body: body) }
            catch let error as ApiError {
                if Task.isCancelled || retry >= settings.retries || !RetryRules.mayRepeat(method: method, status: error.status, neverSent: error.neverSent) { throw error }
                await pause(RetryRules.delayMs(retry))
                retry += 1
            }
        }
    }

    private func json(_ pairs: [String: Any]) -> String {
        (try? JSONSerialization.data(withJSONObject: pairs)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    private func q(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=+#/?"))) ?? s }

    public func health() async throws -> String {
        let j = try JSONSerialization.jsonObject(with: Data(try await call("/health").utf8)) as? [String: Any]
        return (j?["version"] as? String) ?? ""
    }

    public func setupNeeded() async throws -> Bool {
        let j = try JSONSerialization.jsonObject(with: Data(try await call("/setup").utf8)) as? [String: Any]
        return (j?["needed"] as? Bool) ?? false
    }

    public func setup(code: String, name: String, password: String) async throws { _ = try await call("/setup", method: "POST", body: json(["code": code, "name": name, "password": password])) }

    public func login(name: String, password: String, code: String = "") async throws -> Login {
        // The single login of the server: the application it is for is kept with the login and in the audit. `code` is the second step, sent only when the person typed one.
        var fields = ["name": name, "password": password, "app": loginApp]
        if !code.isEmpty { fields["code"] = code }
        let j = try JSONSerialization.jsonObject(with: Data(try await call("/auth/login", method: "POST", body: json(fields)).utf8)) as? [String: Any]
        let expires = (j?["expires_s"] as? NSNumber)?.intValue ?? 0
        let result = Login(token: (j?["token"] as? String) ?? "", name: (j?["name"] as? String) ?? name, role: (j?["role"] as? String) ?? "viewer", sessionId: (j?["session_id"] as? String) ?? "", expiresS: expires)
        token = result.token
        adoptLife(expires)
        return result
    }

    // ---- two-step sign-in of the own account (`/auth/totp`)
    private func read<T>(_ value: T?) throws -> T {
        guard let value else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not what the route gives") }
        return value
    }

    public func totpStatus() async throws -> TwoStepStatus { try read(TwoStep.parseStatus(try await call("/auth/totp"))) }

    /// A secret for an authenticator app, after the password; nothing changes until a code of it is sent to `totpEnable`.
    public func totpSetup(password: String) async throws -> TwoStepSetup { try read(TwoStep.parseSetup(try await call("/auth/totp/setup", method: "POST", body: json(["password": password])))) }

    /// Turns the second step on with the first code of the app: the other logins of the person are closed; answers the recovery codes.
    public func totpEnable(code: String) async throws -> [String] { try read(TwoStep.parseRecovery(try await call("/auth/totp/enable", method: "POST", body: json(["code": code])))) }

    public func totpDisable(password: String, code: String) async throws { _ = try await call("/auth/totp/disable", method: "POST", body: json(["password": password, "code": code])) }

    /// New recovery codes; the earlier ones stop working.
    public func totpRecoveryCodes(password: String, code: String) async throws -> [String] {
        try read(TwoStep.parseRecovery(try await call("/auth/totp/recovery-codes", method: "POST", body: json(["password": password, "code": code]))))
    }

    /// Makes the login last again (`POST /auth/refresh`): the token stays the same; answers the seconds that are left.
    @discardableResult
    public func refresh() async throws -> Int {
        let j = try JSONSerialization.jsonObject(with: Data(try await call("/auth/refresh", method: "POST", body: "{}").utf8)) as? [String: Any]
        let left = (j?["expires_s"] as? NSNumber)?.intValue ?? 0
        adoptLife(left)
        return left
    }

    /// The open logins of the person who asks (`GET /auth/sessions`), the newest first.
    public func notifications() async throws -> [ServerNotice] { try read(parseNotices(try await call("/notifications?limit=100"))) }

    /// Marks as read the notices that are named, for this person only.
    public func markNotificationsRead(_ ids: [Int]) async throws { _ = try await call("/notifications/read", method: "POST", body: readNoticesBody(ids)) }

    public func sessions() async throws -> [AuthSession] { try parseSessions(try await call("/auth/sessions")) }

    /// Closes one login of the list (a phone that was lost): its token stops working at once.
    public func closeSession(_ id: String) async throws { _ = try await call("/auth/sessions/\(q(id))", method: "DELETE") }

    /// Ends every login of the person, this one too.
    public func logoutAll() async throws { _ = try await call("/auth/logout-all", method: "POST", body: "{}") }

    /// The machines of the plugins of the server (laser, pick-and-place, printer...) with what each says of itself in `detail`; the ones of the drilling and routing machines are in the fleet.
    public func workMachines() async throws -> [WorkMachine] { try parseWorkMachines(try await call("/work/machines")) }

    /// The objects of a vector job of a laser machine with the layers its operations give and the limits of the machine (`POST .../laser/objects`, scope `jobs:prepare`); `body` is the job (`LaserObjects.listBody`).
    /// Nothing is created. An answer that is not the contract is `bad_json`, never an empty list. The POST is never sent twice once the server has answered.
    public func laserObjects(_ machine: String, body: String) async throws -> ObjectList {
        guard let list = LaserObjects.parseList(try await call("/work/machines/\(q(machine))/laser/objects", method: "POST", body: body)) else {
            throw ApiError(status: 200, code: "bad_json", detail: "the answer is not a list of objects")
        }
        return list
    }

    /// Asks the server to check the changes of the objects against the job and the machine (`POST .../laser/objects/check`). A broken rule is `422 bad_objects` (see `LaserObjects.refusalOf`). Nothing is applied
    /// to a job and nothing is sent to a machine.
    public func checkLaserObjects(_ machine: String, body: String) async throws -> Checked {
        guard let checked = LaserObjects.parseChecked(try await call("/work/machines/\(q(machine))/laser/objects/check", method: "POST", body: body)) else {
            throw ApiError(status: 200, code: "bad_json", detail: "the answer is not a check of the changes")
        }
        return checked
    }

    /// The feeder and head nodes of the pick-and-place machines, with their health as the server last saw it (read only; a server where the nodes are switched off answers 501).
    public func pnpNodes() async throws -> [PnpNode] { try parsePnpNodes(try await call("/pnp/nodes")) }

    /// The firmware version of each node next to the one the server expects (read only; `501 node_versions_off` while the server does not read them).
    public func nodeVersions() async throws -> [NodeVersion] { try parseNodeVersions(try await call("/nodes/versions")) }

    /// The drilling nodes registered for firmware updates and whether the updates are on (read only, administrator; the phone has no order for them).
    public func nodeUpdates() async throws -> NodeUpdateList {
        guard let list = parseNodeUpdates(try await call("/node-updates")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of the nodes") }
        return list
    }

    /// What one node says now: the server asks it and nothing is written on it (read only).
    public func updateNodeInfo(_ id: String) async throws -> UpdateNodeInfo {
        guard let info = parseUpdateNodeInfo(try await call("/node-updates/\(q(id))/info")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer has no version") }
        return info
    }

    /// The fingerprint of the certificate a node reached over HTTPS shows now (`GET .../certificate`): only the handshake, nothing is sent to the node.
    public func nodeCertificate(_ id: String) async throws -> String {
        guard let shown = parseShownCertificate(try await call("/node-updates/\(q(id))/certificate")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer has no fingerprint") }
        return shown
    }

    /// Trusts that certificate, after the person compared it, with the password typed again (`POST .../certificate`). The server never replaces a confirmed one.
    public func confirmNodeCertificate(_ id: String, sha256: String, identity: Identity) async throws {
        _ = try await call("/node-updates/\(q(id))/certificate", method: "POST", body: certificateBody(sha256, identity: identity))
    }

    /// Has the server check an image and its signature for a node (`POST .../image`): nothing is written on the node.
    public func checkNodeImage(_ id: String, image: Data, signature: String) async throws -> CheckedImage {
        let path = "/node-updates/\(q(id))/image"
        await renewIfDue(path)
        // the image goes up with the check, and the server asks the node before it answers: longer than the other requests
        let answer = try await once(path, method: "POST", body: imageBody(image, signature: signature), timeoutS: max(settings.timeoutS, 60))
        guard let checked = parseCheckedImage(answer) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the check of an image") }
        return checked
    }

    /// Longer than the server takes to ask a node and send it an image (120 s for the upload alone).
    static let nodeSendWaitS = 150

    /// Confirms that very image with the password typed again (`POST .../send`): one request, sent once, and the node restarts. The upload to the node may take minutes.
    public func sendNodeImage(_ id: String, sha256: String, identity: Identity) async throws {
        let path = "/node-updates/\(q(id))/send"
        await renewIfDue(path)
        let answer = try await once(path, method: "POST", body: sendBody(sha256, identity: identity), timeoutS: max(settings.timeoutS, Eh3dApi.nodeSendWaitS))
        if !parseRestarting(answer) { throw ApiError(status: 200, code: "bad_json", detail: "the answer does not say the node is restarting") }
    }

    /// The scheduled jobs the person may see (`GET /work/schedules`).
    public func schedules() async throws -> ScheduleList {
        guard let list = parseSchedules(try await call("/work/schedules")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of scheduled jobs") }
        return list
    }

    /// Takes a scheduled job away. A job already in the queue stays there.
    public func removeSchedule(_ id: String) async throws {
        _ = try await call("/work/schedules/\(q(id))", method: "DELETE")
    }

    /// The state of a machine of the plugin `bambu`, read only.
    public func bambuState(_ machine: String) async throws -> BambuReading {
        guard let reading = parseBambuReading(try await call("/work/machines/\(q(machine))/state")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the state of the printer") }
        return reading
    }

    /// The projects the person sees (`GET /projects`), without their withdrawn revisions.
    public func sharedProjects() async throws -> [SharedProject] {
        guard let list = parseSharedProjects(try await call("/projects?limit=200")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of projects") }
        return list
    }

    /// One project with its revisions; the withdrawn ones only when `withdrawn` asks for them.
    public func sharedProject(_ id: String, withdrawn: Bool) async throws -> SharedProject {
        guard let project = parseSharedProject(try await call("/projects/\(q(id))" + (withdrawn ? "?withdrawn=true" : ""))) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not a project") }
        return project
    }

    /// The restart of the server that waits for a person, or nil (an administrator only; `GET /updates`).
    public func restartWaiting() async throws -> RestartWaiting? { parseRestartWaiting(try await call("/updates")) }

    /// Confirms the restart that was on the screen (`POST /updates/restart`), sent once.
    public func confirmRestart(_ shown: RestartWaiting) async throws { _ = try await call("/updates/restart", method: "POST", body: restartBody(shown)) }

    /// Withdraws one revision, or brings it back (the owner of the project or an administrator). No file is deleted.
    public func setRevisionWithdrawn(_ id: String, _ number: Int, withdraw: Bool) async throws {
        _ = try await call("/projects/\(q(id))/revisions/\(number)/" + (withdraw ? "withdraw" : "restore"), method: "POST", body: "{}")
    }

    /// The processes of the pick-and-place boards the server keeps (read only).
    public func boardProcesses() async throws -> [BoardProcess] {
        guard let list = parseProcesses(try await call("/pnp/processes")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of processes") }
        return list
    }

    /// The results of the material tests of a laser (read only).
    public func materialTests() async throws -> [MaterialTest] {
        guard let list = parseMaterialTests(try await call("/laser/material-tests")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of tests") }
        return list
    }

    /// The actuators and the dispenser of a head node, read now.
    public func headOutputs(_ node: String) async throws -> HeadOutputs {
        guard let outputs = parseHeadOutputs(try await call("/pnp/nodes/\(q(node))/outputs")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the outputs of a head") }
        return outputs
    }

    /// The server waits up to 90 s for the check of a head.
    static let headCheckWaitS = 120

    /// Switches something of a head on, or runs its check: the password typed now opens the order (`POST /auth/motion-unlock`), which is then sent once and never
    /// repeated. Returns the result of the check, or nil for the other orders. There is no other call of the app that switches an output on.
    public func headSwitchOn(_ node: String, password: String, order: HeadOn) async throws -> HeadCheck? {
        _ = try await call("/auth/motion-unlock", method: "POST", body: json(["password": password]))
        let check = order == .check
        let path = "/pnp/nodes/\(q(node))/\(order.route)"
        let answer = try await once(path, method: "POST", body: order.body, timeoutS: check ? max(settings.timeoutS, Eh3dApi.headCheckWaitS) : nil)
        if !check { return nil }
        guard let result = parseHeadCheck(answer) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the check of a head") }
        return result
    }

    /// Says that a person looked at the head and every nozzle is parked: the password typed now opens the order, which is then sent once and never repeated.
    /// The server does not switch anything on with it.
    public func confirmHeadParked(_ node: String, password: String) async throws {
        _ = try await call("/auth/motion-unlock", method: "POST", body: json(["password": password]))
        _ = try await once("/pnp/nodes/\(q(node))/parked", method: "POST", body: json(["confirm": true]))
    }

    /// Switches one actuator of a head off.
    public func headActuatorOff(_ node: String, _ actuator: Int) async throws {
        _ = try await call("/pnp/nodes/\(q(node))/actuator", method: "POST", body: HeadOff.actuator(actuator))
    }

    /// Stops the paste dispenser of a head.
    public func headDispenserStop(_ node: String) async throws {
        _ = try await call("/pnp/nodes/\(q(node))/dispenser", method: "POST", body: HeadOff.dispenser())
    }

    /// The server may take its own time limit to talk to the printer before it answers.
    static let printerFilesWaitS = 120

    /// The `.3mf` files of a Bambu Lab printer (`GET .../bambu/files`).
    public func printerFiles(_ machine: String) async throws -> PrinterFiles {
        let path = "/work/machines/\(q(machine))/bambu/files"
        await renewIfDue(path)
        let answer = try await once(path, method: "GET", body: nil, timeoutS: max(settings.timeoutS, Eh3dApi.printerFilesWaitS))
        guard let list = parsePrinterFiles(answer) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of files") }
        return list
    }

    /// Saves one file of the printer to `destination`, never more than `max` bytes, with the same login and the same pinned key as every request.
    public func downloadPrinterFile(_ machine: String, _ name: String, max limit: Int, to destination: URL) async throws {
        let path = "/work/machines/\(q(machine))/bambu/files/\(q(name))"
        await renewIfDue(path)
        var asked = try request(path, method: "GET", body: nil)
        asked.timeoutInterval = TimeInterval(Swift.max(settings.timeoutS, Eh3dApi.printerFilesWaitS))
        let (file, response): (URL, URLResponse)
        do { (file, response) = try await urlSession.download(for: asked) }
        catch let error as ApiError { throw error }
        // a copy that cannot be written (the storage of the phone is full) is not a server that does not answer
        catch let error as URLError where [URLError.Code.cannotCreateFile, .cannotOpenFile, .cannotWriteToFile, .cannotCloseFile, .cannotMoveFile].contains(error.code) {
            throw ApiError(status: 0, code: "local_write", detail: error.localizedDescription)
        }
        catch let error as URLError { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription, neverSent: Eh3dApi.neverSent(error.code)) }
        catch { throw ApiError(status: 0, code: "unreachable", detail: error.localizedDescription) }
        defer { try? FileManager.default.removeItem(at: file) }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let size = ((try? FileManager.default.attributesOfItem(atPath: file.path))?[.size] as? NSNumber)?.intValue ?? 0
        if !(200...299).contains(status) {
            let body = size > 4096 ? "" : (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            let e = describeError(status: status, body: body)
            if status == 401 && !token.isEmpty { forgetToken() }
            throw ApiError(status: status, code: e.code, detail: e.detail.isEmpty ? e.code : e.detail)
        }
        if size > limit { throw ApiError(status: status, code: "download_too_big", detail: "the file is longer than the server said") }
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: file, to: destination)
    }

    /// The projects one application keeps in the store of the server (read only).
    public func storeProjects(_ app: String) async throws -> [StoreProject] {
        guard let list = parseStoreProjects(try await call("/apps/\(q(app))/projects?limit=200")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of projects") }
        return list
    }

    /// The `.eh3d` files of one project of the store (read only).
    public func storeEh3dFiles(_ app: String, _ id: String) async throws -> [String] {
        guard let list = parseStoreEh3dFiles(try await call("/apps/\(q(app))/projects/\(q(id))/files")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of files") }
        return list
    }

    /// The production lots of one `.eh3d` file (read only; `409 fabrication_off` while the switch is off).
    public func lotResults(_ app: String, _ id: String, _ file: String) async throws -> LotResults {
        guard let results = parseLotResults(try await call("/apps/\(q(app))/projects/\(q(id))/fabrication/branches/production?file=\(q(file))")) else {
            throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the lots of the file")
        }
        return results
    }

    /// The 3D printers the server watches, read only: this GET is the only thing the phone asks about them (a server with the list switched off answers 501). An answer that is not the contract
    /// is `bad_json`, never an empty list.
    public func printers() async throws -> [Printer] {
        guard let list = parsePrinters(try await call("/printers")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of printers") }
        return list
    }

    /// What a printer says in plain words, in the language of the person (`GET /printers/{id}/access?lang=`, contract `eh3d.printers.access/1`). Read only. An answer that is not the contract is `bad_json`.
    public func printerAccess(_ id: String, lang: String) async throws -> PrinterAccess {
        guard let words = parsePrinterAccess(try await call("/printers/\(q(id))/access?lang=\(q(lang))")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the plain words of a printer") }
        return words
    }

    /// How the last prints of a printer went (`GET /printers/{id}/history?limit=`, contract `eh3d.printers.history/1`), the newest first. Read only.
    public func printerHistory(_ id: String) async throws -> PrinterHistory {
        guard let history = parsePrinterHistory(try await call("/printers/\(q(id))/history?limit=\(historyAsk)")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the history of a printer") }
        return history
    }

    /// The project files (`.eh3d`) in the folder of the server (`GET /folder-projects`, contract `eh3d.project-list/1`), read only. A server whose folder is not set answers 409 `project_folder_off`; a folder
    /// that cannot be read, 500 `project_folder_unreadable`. An answer that is not the contract is `bad_json`.
    public func folderProjects() async throws -> FolderProjects {
        guard let list = parseFolderProjects(try await call("/folder-projects")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the list of project files") }
        return list
    }

    /// The branches of one project file of the folder, by the identifier inside the file (`GET /folder-projects/{id}/branches`). Read only.
    public func folderBranches(_ id: String) async throws -> FolderBranches {
        guard let read = parseFolderBranches(try await call("/folder-projects/\(q(id))/branches")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not the branches of a project file") }
        return read
    }

    /// The jobs of the generic queue of the server (the newest first, at most 100): the ones that wait, run or are held are the ones the app shows.
    public func workJobs() async throws -> [WorkJob] { try parseWorkJobs(try await call("/work/jobs?limit=100")) }
    /// The travel check and the loosened rules of one job, from its view (`GET /work/jobs/{id}`).
    public func workCheck(_ id: String) async throws -> WorkCheck {
        guard let check = WorkChecks.parse(try await call("/work/jobs/\(q(id))")) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not a job") }
        return check
    }

    /// The route of the server that starts a job of the queue. No screen of the app calls it: a phone never sets a machine going. With `hash` the start names the hash that was
    /// shown, so a job that changed since is refused (`stale_authorization`) and nothing starts; without it the body is empty, as before.
    public func startWorkJob(_ id: String, hash: String = "") async throws {
        _ = try await call("/work/jobs/\(q(id))/start", method: "POST", body: hash.isEmpty ? "{}" : json(["toolpath_sha256": hash]))
    }

    /// The route that authorizes the hash of a job that waits (scope `jobs:authorize`). No screen of the app calls it: the authorization is given in Studio or on the panel of the machine.
    public func authorizeWorkJob(_ id: String, hash: String) async throws { _ = try await call("/work/jobs/\(q(id))/authorize", method: "POST", body: json(["toolpath_sha256": hash])) }

    /// Creates a print from a file of the phone: the server checks it and keeps it in the queue, held. Nothing is started.
    public func createHeldPrint(machine: String, name: String, text: String) async throws { _ = try await call("/work/jobs", method: "POST", body: heldPrintBody(machine: machine, name: name, text: text)) }

    /// Cancels a job of the queue that waits or is held.
    /// Sends a program file to a CNC or laser machine: the server checks it and keeps it held. Nothing is started, and no phone can start it.
    public func sendPhoneFile(machine: String, name: String, text: String) async throws { _ = try await call("/work/machines/\(q(machine))/phone-file", method: "POST", body: phoneFileBody(name: name, text: text)) }

    public func cancelWorkJob(_ id: String) async throws { _ = try await call("/work/jobs/\(q(id))/cancel", method: "POST", body: "{}") }

    /// The emergency stop of a machine of a plugin, at once and with no question: the route of its plugin when it has one (CNC and 3D printer: heaters off, motors released, machine latched; laser:
    /// the job ends, a real controller gets the feed hold and the soft reset, and the machine latches), else the cancel of the job that runs on it. A server from before the laser had that route
    /// (404 or 501) is asked to cancel the job instead. A machine with neither a route nor a job asks for nothing. A stop that got no answer is sent once more: the server takes a stop twice
    /// without harm, and one that never arrived is worse than one that arrives twice. Answers false when there was nothing to send.
    @discardableResult
    public func emergencyStopWork(_ machine: WorkMachine) async throws -> Bool {
        try await emergencyStopWorkReply(machine).sent
    }

    /// The same stop, with what the server says of it (the cancel of a job says nothing: sent).
    public func emergencyStopWorkReply(_ machine: WorkMachine) async throws -> StopReply {
        let cancel: String? = machine.job.isEmpty ? nil : "/work/jobs/\(q(machine.job))/cancel"
        let own: String? = MachineSafety.stopRoute(machine.plugin).map { "/work/machines/\(q(machine.id))/\($0)" }
        guard let path = own ?? cancel else { return StopReply(sent: false, answer: nil) }
        let answer: String
        do { answer = try await sendStop(path) }
        catch let error as ApiError {
            guard machine.plugin == "laser", own != nil, let cancel, error.status == 404 || error.status == 501 else { throw error }
            answer = try await sendStop(cancel)
        }
        return StopReply(sent: true, answer: parseStopAnswer(answer))
    }

    /// Longer than the server can wait for a machine (its setting goes up to 60 s, plus 12 s).
    static let stopAllWaitS = 75

    /// The stop of every machine the server drives (`POST /stop-all`): one request, sent once, and the report of how each machine ended. The answer may take as long as the server waits for the
    /// slowest machine, so it is given longer than the other requests.
    public func stopEverything() async throws -> StopAllReport {
        let answer = try await once("/stop-all", method: "POST", body: "{}", timeoutS: max(settings.timeoutS, Eh3dApi.stopAllWaitS))
        guard let report = parseStopAll(answer) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not a stop report") }
        return report
    }

    /// One stop, sent once more when it got no answer.
    private func sendStop(_ path: String) async throws -> String {
        do { return try await call(path, method: "POST", body: "{}") }
        catch let error as ApiError {
            if error.status != 0 { throw error }
            return try await call(path, method: "POST", body: "{}")
        }
    }

    /// Switches one heater of a 3D printer off (a target of 0). Like a stop, one with no answer is sent once more: twice does no harm.
    public func heaterOff(_ machine: String, heater: String) async throws {
        let path = "/work/machines/\(q(machine))/temperatures"
        let body = MachineSafety.heaterOffBody(heater)
        do { _ = try await call(path, method: "PUT", body: body) }
        catch let error as ApiError {
            if error.status != 0 { throw error }
            _ = try await call(path, method: "PUT", body: body)
        }
    }

    /// One order to a machine of the plugin `bambu` (`light`, `fan`, `temperature` or `print`); the bodies are those of `BambuOrders`. The POST is never sent twice once the server has answered.
    public func bambuOrder(_ machine: String, order: String, body: String) async throws {
        _ = try await call("/work/machines/\(q(machine))/bambu/\(order)", method: "POST", body: body)
    }

    /// Where a CNC machine is (`GET`, read only); the text of the answer is read by `CncPosition.parse`.
    public func cncPosition(_ machine: String) async throws -> String {
        try await call("/work/machines/\(q(machine))/position")
    }

    /// Tells the server this phone takes notices (`POST /push/devices`); only called when the notices are switched on and the build carries the push service (see `PushNotice`).
    public func registerPhone(token: String) async throws { _ = try await call("/push/devices", method: "POST", body: PushNotice.deviceBody(token: token)) }

    /// Takes this phone away from the notices (`DELETE /push/devices`).
    public func forgetPhone(token: String) async throws { _ = try await call("/push/devices", method: "DELETE", body: PushNotice.deviceBody(token: token)) }

    /// Adjusts the laser job that runs on a machine (`POST /work/machines/{id}/laser/adjust`, an operator): the body is the one `checkAdjust` made; the text of the answer is read by `LiveAdjust.parseAnswer`.
    public func laserAdjust(_ machine: String, body: String) async throws -> String {
        try await call("/work/machines/\(q(machine))/laser/adjust", method: "POST", body: body)
    }

    /// Makes the server forget the certificate it remembered for a Bambu printer (an administrator, after the person confirmed); the answer says `forgotten`. Sent once like any order.
    public func bambuForgetCertificate(_ machine: String) async throws -> String {
        try await call("/work/machines/\(q(machine))/bambu/forget-certificate", method: "POST", body: BambuCertificate.forgetBody())
    }

    /// Whether the server takes a jog or a test fire at all (`GET /auth/motion-unlock`, its field `enabled`: the switch `hand_motion_enabled`, off by default there).
    public func handMotionEnabled() async throws -> Bool { HoldToRun.parseEnabled(try await call("/auth/motion-unlock")) }

    /// Asks for a hold-to-run of a machine after the person confirmed apart: a phone jogs or test-fires only while it beats the hold.
    public func holdArm(_ machine: String) async throws -> HoldTicket {
        let text = try await call("/work/machines/\(q(machine))/hold", method: "POST", body: HoldToRun.askBody())
        guard let ticket = HoldToRun.parseTicket(text) else { throw ApiError(status: 200, code: "bad_json", detail: "the answer is not a hold") }
        return ticket
    }

    /// One beat of the hold while the finger is on the button.
    public func holdBeat(_ machine: String, hold: String) async throws { _ = try await call("/work/machines/\(q(machine))/hold/\(q(hold))/beat", method: "POST", body: "{}") }

    /// The finger left the button: the hold ends (and the server stops a move it allowed that may still be going). It goes out even when the task that held the button was
    /// cancelled by the finger leaving: a request made from a cancelled task is dropped before it is sent, so this one is made from a task of its own.
    public func holdRelease(_ machine: String, hold: String) async throws {
        let path = "/work/machines/\(q(machine))/hold/\(q(hold))"
        let release = Task { _ = try await self.call(path, method: "DELETE") }
        try await release.value
    }

    /// A jog or a test fire that names the hold. Never sent twice once the server has answered.
    public func heldOrder(_ machine: String, route: String, body: String) async throws { _ = try await call("/work/machines/\(q(machine))/\(route)", method: "POST", body: body) }

    /// Releases the latch of an emergency stop or of a fault (an administrator); a plugin that does not latch has no such route and nothing is asked. Answers false when there was nothing to send.
    @discardableResult
    public func releaseWork(_ machine: WorkMachine) async throws -> Bool {
        try await releaseWorkReply(machine) != nil
    }

    /// The same release with the text of the answer (it may say that the printer was not restarted); nil when there was nothing to send.
    public func releaseWorkReply(_ machine: WorkMachine) async throws -> String? {
        guard let route = MachineSafety.releaseRoute(machine.plugin) else { return nil }
        return try await call("/work/machines/\(q(machine.id))/\(route)", method: "POST", body: "{}")
    }

    /// The switches of security of the server that the app explains (administrators only; any other role is refused with 403).
    public func policySwitches() async throws -> [PolicySwitch] { try parsePolicySwitches(try await call("/auth/policy")) }

    /// The contract of the settings of the server with the values in force (`GET /settings/contract`): administrators only, any other role is refused with 403. Answers the text of the reply.
    public func settingsContract() async throws -> String { try await call("/settings/contract") }

    /// The values in force of the settings, light and read only (`GET /settings/values`): any login. `etag` is the tag of the last answer; the server answers `304` when nothing changed. The text of a new answer
    /// is read by the model (`parseLight`), which refuses what it does not trust.
    public func settingsValues(etag: String?) async throws -> LightReply {
        await renewIfDue(lightPath)
        var retry = 0
        while true {
            do { return try await onceLight(etag: etag) }
            catch let error as ApiError {
                if Task.isCancelled || retry >= settings.retries || !RetryRules.mayRepeat(method: "GET", status: error.status, neverSent: error.neverSent) { throw error }
                await pause(RetryRules.delayMs(retry))
                retry += 1
            }
        }
    }

    /// Writes one setting by the method and the route its entry of the contract names (path without `/api/v1`). Answers the text of the reply: the new policy and, in `changed`, what the server did.
    public func writeSetting(method: String, path: String, body: String) async throws -> String { try await call(path, method: method, body: body) }

    public func session() async throws -> Login {
        let j = try JSONSerialization.jsonObject(with: Data(try await call("/session").utf8)) as? [String: Any]
        return Login(token: token, name: (j?["name"] as? String) ?? "", role: (j?["role"] as? String) ?? "viewer")
    }

    public func logout() async { _ = try? await call("/auth/logout", method: "POST", body: "{}") }

    public func fleet() async throws -> Fleet { try parseFleet(try await call("/fleet")) }
    public func jobs(machine: String? = nil) async throws -> [JobSummary] { try parseJobs(try await call("/jobs" + (machine.map { "?machine=\(q($0))" } ?? ""))) }
    public func job(_ id: String) async throws -> Job { try parseJob(try await call("/jobs/\(q(id))")) }
    public func start(_ id: String) async throws { _ = try await call("/jobs/\(q(id))/start", method: "POST", body: "{}") }
    /// `question` is the one on the screen (`pause.question`): the server refuses the answer when the job asks something else by then. A server of an earlier version gives none.
    public func confirm(_ id: String, question: String? = nil) async throws { _ = try await call("/jobs/\(q(id))/confirm", method: "POST", body: answerBody(question)) }
    public func cancel(_ id: String) async throws { _ = try await call("/jobs/\(q(id))/cancel", method: "POST", body: "{}") }
    public func delete(_ id: String) async throws { _ = try await call("/jobs/\(q(id))", method: "DELETE") }
    /// Holds a running G-code job, and lets a held one (or one that goes on after a stop) go on.
    public func pause(_ id: String) async throws { _ = try await call("/jobs/\(q(id))/pause", method: "POST", body: "{}") }
    public func resume(_ id: String, question: String? = nil) async throws { _ = try await call("/jobs/\(q(id))/resume", method: "POST", body: answerBody(question)) }
    private func answerBody(_ question: String?) -> String {
        guard let question, let data = try? JSONSerialization.data(withJSONObject: ["question": question]) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Makes a new job, ready and not started, from the request the server kept for a cancelled or failed one, with the work already done left out: the file is not asked for again.
    public func resumeFrom(_ id: String) async throws -> Job { try parseJob(try await call("/jobs/\(q(id))/resume-from", method: "POST", body: "{}")) }

    /// The switch of the machine for the `$` lines of GRBL (read only here: an administrator changes it in Studio).
    public func allowDollar(_ machine: String) async throws -> Bool { try parseAllowDollar(try await call("/machines/\(q(machine))")) }

    /// Plans a job and answers its view, creating nothing: the tools of the file, the holes, the lines of a G-code program.
    public func preview(_ machine: String, body: String) async throws -> JobView { try parsePreview(try await call("/machines/\(q(machine))/preview", method: "POST", body: body)) }

    /// Plans a job and keeps it ready (it never starts by itself); the answer is the job.
    public func createJob(_ machine: String, body: String) async throws -> Job { try parseJob(try await call("/machines/\(q(machine))/jobs", method: "POST", body: body)) }
    /// The spindle of the machine, its limits and the switch that says what happens to a job that asks for more.
    public func spindle(_ machine: String) async throws -> SpindleInfo { try parseSpindle(try await call("/machines/\(q(machine))/spindle")) }

    /// Sets the spindle (`original`, `vfd` or empty for none) and/or the switch (`reject` or `warn`); what is nil stays as it was. Administrator only.
    public func setSpindle(_ machine: String, spindle: String?, guardMode: String?) async throws -> SpindleInfo {
        var body: [String: String] = [:]
        if let spindle { body["spindle"] = spindle }
        if let guardMode { body["guard"] = guardMode }
        return try parseSpindle(try await call("/machines/\(q(machine))/spindle", method: "PUT", body: json(body)))
    }

    public func head(_ machine: String) async throws -> HeadStatus { try parseHead(try await call("/machines/\(q(machine))/head/status")) }
    public func measure(_ machine: String, samples: Int = 7) async throws -> Measure { try parseMeasure(try await call("/machines/\(q(machine))/head/measure?samples=\(samples)", method: "POST", body: "{}")) }

    /// The ring of LEDs around the camera: off (level 0) or on in the white of the camera at a level; the node keeps its own ceiling.
    public func setLight(_ machine: String, level: Int) async throws -> RingLight {
        let path = "/machines/\(q(machine))/head/light"
        return try parseRingLight(try await call(level <= 0 ? "\(path)?on=0" : "\(path)?on=1&level=\(min(level, 100))&tone=white&sectors=all", method: "POST", body: "{}"))
    }

    /// A quality check: the ring is lit at `light` (0: left as it is), the picture is taken, the analyser of the shop judges it and the ring shows how it went. `holeMm` is the width of the hole of the job in the centre (0: none).
    public func inspect(_ machine: String, light: Int, holeMm: Double) async throws -> Quality {
        let holes = holeMm > 0 ? "[{\"x_mm\":0,\"y_mm\":0,\"dia_mm\":\(String(format: "%.3f", holeMm))}]" : "[]"
        let lit = light > 0 ? ",\"light\":\(min(light, 100)),\"restore_light\":true" : ""
        return try parseQuality(try await call("/machines/\(q(machine))/head/inspect", method: "POST", body: "{\"holes\":\(holes)\(lit)}"))
    }

    /// The last check of the machine (made from here or from another program), or nil when there has been none since the server started.
    public func lastInspection(_ machine: String) async throws -> Quality? {
        do { return try parseQuality(try await call("/machines/\(q(machine))/head/inspect")) }
        catch let e as ApiError where e.code == "no_inspection" { return nil }
    }

    /// Makes the profile of the analyser one of the presets: 0 standard, 1 fine pitch, 2 prototype.
    public func inspectPreset(_ machine: String, index: Int) async throws {
        let name = ["standard", "fine_pitch", "prototype"][min(max(index, 0), 2)]
        _ = try await call("/machines/\(q(machine))/head/inspect/profile", method: "PUT", body: "{\"preset\":\"\(name)\"}")
    }

    /// Sets the scale of the picture from the hole that was just measured.
    public func inspectCalibrate(_ machine: String) async throws { _ = try await call("/machines/\(q(machine))/head/inspect/calibrate", method: "POST", body: "{}") }

    /// The address of the camera of the head, as the server hands it on; the token is in the address because a picture cannot carry a header.
    /// The address of the camera without any credential: `withTicket` adds a one-use ticket just before it is opened.
    /// Listens to one stream of events until it ends; `onMessage` is called for every message. Cancelling the task closes it. The token goes in the header, never in the address, and a refusal never
    /// forgets it: the ordinary requests decide that.
    public func listen(_ kind: LiveKind, onMessage: @escaping () async -> Void) async throws {
        var asked = try request(kind.path, method: "GET", body: nil)
        asked.timeoutInterval = LiveRules.silenceS
        asked.cachePolicy = .reloadIgnoringLocalCacheData
        if kind == .feed { try await listenToFeed(asked, onMessage: onMessage) } else { try await listenToJobs(asked, onMessage: onMessage) }
    }

    private func listenToFeed(_ request: URLRequest, onMessage: @escaping () async -> Void) async throws {
        var asked = request
        asked.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        let (bytes, response) = try await urlSession.bytes(for: asked)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status != 200 { bytes.task.cancel(); throw ApiError(status: status, code: "http_\(status)", detail: "no stream") }
        defer { bytes.task.cancel() }
        var parser = SseParser()
        var line = Data()
        // not `bytes.lines`: it leaves out the blank lines, and a blank line is what closes an event
        for try await byte in bytes {
            if byte == 0x0a {
                let text = String(decoding: line, as: UTF8.self)
                line.removeAll(keepingCapacity: true)
                if parser.feed(text) != nil { await onMessage() }
            } else {
                if line.count >= 1024 * 1024 { throw ApiError(status: status, code: "download_too_big", detail: "a line that is too long") }
                line.append(byte)
            }
        }
    }

    private func listenToJobs(_ request: URLRequest, onMessage: @escaping () async -> Void) async throws {
        var asked = request
        if let url = asked.url, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            parts.scheme = parts.scheme?.lowercased() == "https" ? "wss" : "ws"
            asked.url = parts.url
        }
        let socket = urlSession.webSocketTask(with: asked)
        socket.maximumMessageSize = Eh3dApi.apiMaxBytes
        socket.resume()
        defer { socket.cancel(with: .goingAway, reason: nil) }
        do {
            try await withTaskCancellationHandler {
                while true {
                    _ = try await socket.receive()   // the system answers the pings of the server while this waits
                    await onMessage()
                }
            } onCancel: { socket.cancel(with: .goingAway, reason: nil) }
        } catch {
            let status = (socket.response as? HTTPURLResponse)?.statusCode ?? 0
            if status != 0 && status != 101 { throw ApiError(status: status, code: "http_\(status)", detail: "no stream") }
            throw error
        }
    }

    public func streamURL(_ machine: String) -> URL? { URL(string: origin + "/api/v1/machines/\(q(machine))/head/stream") }

    /// `url` with a new ticket in it (good for one use within half a minute): the token of the session never goes in an address.
    public func withTicket(_ url: URL) async throws -> URL {
        let j = try JSONSerialization.jsonObject(with: Data(try await call("/tickets", method: "POST", body: "{}").utf8)) as? [String: Any]
        let ticket = (j?["ticket"] as? String) ?? ""
        return Eh3dApi.ticketURL(url, ticket: ticket)
    }

    /// `url` with `ticket` as its query.
    public static func ticketURL(_ url: URL, ticket: String) -> URL {
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var items = parts?.queryItems ?? []
        items.append(URLQueryItem(name: "ticket", value: ticket))
        parts?.queryItems = items
        return parts?.url ?? url
    }

    /// The stop button of a machine: whatever job is active on it is ended at once (the server reaches the machine without waiting for the line it is sending).
    @discardableResult
    public func stopMachine(_ machine: String) async throws -> StopAnswer { parseStopAnswer(try await call("/machines/\(q(machine))/stop", method: "POST", body: "{}")) }
}
