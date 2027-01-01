// =============================================================================
// EH3D-IOS-CONTROL - App/AppModel.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the state of the app: who is signed in, the fleet as the server reports it, the job and the head of the machine that is open, and what the buttons do (the same as the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation
import SwiftUI
import UIKit
import UserNotifications
import Eh3dCore

enum Page: Hashable {
    case home, jobs, more, help, about, languages, themes
    /// The notices of the server.
    case notices
    /// The attachments of an `.eh3d` file of the phone.
    case attachments
    /// Every setting and switch of the server, drawn from its contract.
    case serverSettings
    /// The results of the production lots, read only.
    case lotResults
    /// The revisions of the projects: withdraw and restore.
    case revisions
    /// The processes of the pick-and-place boards and the laser material tests, read only.
    case serverRecords
    /// The jobs scheduled for a time of day.
    case schedules
    case machine(String)
    case job(String)
    /// The page that prepares a job on a machine: what to do, the file, its tools and where to start.
    case prepare(String)
    /// The settings of single objects of a laser job: the objects of a vector job, the changes to each one and the check of the server.
    case laserObjects(String)
}

/// What the page of the lot results has read so far: each step is nil until the server answered it.
struct LotBrowse {
    var app = "studio"
    var projects: [StoreProject]?
    var project: StoreProject?
    var files: [String]?
    var file: String?
    var results: LotResults?
    var loading = false
    var error: String?
}

/// What the page of the revisions has read: the list of projects and the one that is open.
struct RevisionsUi {
    var projects: [SharedProject]?
    var open: SharedProject?
    var showWithdrawn = false
    var loading = false
    var error: String?
}

/// What the page of the records has read; a list is nil while it has not been read or when the server does not give it.
struct SchedulesUi {
    var list: ScheduleList?
    var loading = false
    var error: String?
}

/// The last state of a `bambu` machine that was asked for, and when it may be asked again.
struct BambuStateUi {
    var reading: BambuReading?
    var loading = false
    var error: String?
    var readyAtMs: Int64 = 0
}

struct RecordsUi {
    var processes: [BoardProcess]?
    var tests: [MaterialTest]?
    var loading = false
    var error: String?
}

/// The outputs of one head node as last read; the buttons that switch off do not depend on it.
struct HeadUi {
    var outputs: HeadOutputs?
    var loading = false
    var error: String?
    var check: HeadCheck?
}

/// The files of one printer as last listed.
struct PrinterFilesUi {
    var files: PrinterFiles?
    var loading = false
    var error: String?
}

/// A file of a printer that has arrived and waits for the person to choose where it goes.
struct PrinterDownload {
    let machine: String
    let url: URL
}

/// What the page that prepares a job holds: the work chosen, the file of each side with what the server planned from it, and the free G-code program.
struct PrepareUi {
    var work: Work = .drill
    var drill = SideState(), route = SideState()
    var gcodeName = "", gcode = "", skip = 0
    /// Start the spindle and the coolant again when a program goes on after a stop: off unless the person turns it on.
    var restoreOutputs = false
    var gcodeView: JobView?
    var gcodeError = ""
    var loading = false, busy = false
    func side(_ side: Side) -> SideState { side == .drill ? drill : route }
    mutating func set(_ side: Side, _ state: SideState) { if side == .drill { drill = state } else { route = state } }
}

/// What became of the last change of a setting: it was saved (or not) and the sentence to say it, in the language of the app.
struct SettingNote: Equatable {
    let ok: Bool
    let text: String
}

enum Phase { case booting, signedOut, firstSetup, signedIn }

/// An order that waits for the person to confirm it on a phone with no passcode.
struct PendingWithoutLock { let action: () -> Void }

@MainActor
final class AppModel: ObservableObject {
    @Published var phase: Phase = .booting
    @Published var busy = false
    @Published var origin: String
    @Published var login: Login?
    /// Whether the sign-in asks for the code of the second step. The code itself is never kept here or on the phone.
    @Published var codeAsked = false
    /// The card of two-step sign-in of the account: in memory only, with the secret and the recovery codes while they are shown.
    @Published var twoStep = TwoStepState()
    @Published var fleet: Fleet = .empty
    /// How the link to the server is: the failures in a row and when the last good answer came. What is on the screen is the last that was known.
    @Published var link = ServerLink()
    let linkPolicy = LinkPolicy()
    /// The clock of the screen, moved every second while the app is in sight: what is old is told as old also when nothing answers.
    @Published var nowMs: Int64 = 0
    private var ticker: Task<Void, Never>?
    var linkState: LinkState { link.state(linkPolicy, nowMs: nowMs) }
    @Published private var headAtMs: Int64 = 0
    @Published private var headFailed = false
    var headOld: Bool { readingIsOld(readAtMs: headAtMs, failed: headFailed, nowMs: nowMs) }
    var headAgeS: Int64 { max(nowMs - headAtMs, 0) / 1000 }
    /// The server did not give the lists of the machines of the plugins: the ones on screen are the last known.
    @Published var workStale = false
    private var lastWorkStates: [String: String] = [:]
    /// The server whose stop warnings are on screen.
    private var stopOrigin = ""
    /// True while the server does not answer (or answers as another service): what is on the screen is the last that was known.
    var offline: Bool { linkState == .offline || linkState == .wrongServer }
    /// The stops that were sent and what the fleet says of them since.
    @Published var stopNotes: [StopNote] = [] {
        didSet { for note in stopNotes where !oldValue.contains(where: { $0.machineId == note.machineId && $0.outcome == note.outcome }) { announce(stopNoteLine(note)) } }
    }
    /// The machines whose emergency stop did not reach their controller, with what to say of each: a red line that stays until the person closes it.
    @Published var stopLost: [String: String] = [:] {
        didSet { for (machine, line) in stopLost where oldValue[machine] != line { announce(line) } }
    }
    /// The machines whose last stop nothing has confirmed: their stop button stays, also while the server holds them latched.
    @Published var stopUnconfirmed: Set<String> = []
    /// The report of the last stop of every machine; it stays on screen until the person closes it.
    @Published var stopAll: StopAllReport? {
        didSet {
            guard let report = stopAll else { return }
            let lines = report.machines.map { machine -> String in "\(machine.name): \(stopWord(machine, { tr($0) }))" }
            announce(([tr("Resultado de la parada de todas")] + lines).joined(separator: ". "))
        }
    }
    /// A stop of every machine was sent and its report has not come yet.
    @Published var stopAllWaiting = false
    /// The server gave no report: the machines were asked one by one and nothing is confirmed.
    @Published var stopAllFailed = false
    /// Whether the stop of all that failed had machines to ask one by one.
    @Published var stopAllAskedEach = true
    private var pendingStops: [PendingStop] = []
    /// Whether the summary of a job is shown before it starts (on by default; the person can turn it off in the settings).
    @Published var confirmStart = true
    /// The steps and feed of a jog and the power and length of a test fire from this phone (settings of the app; the server keeps its own tops).
    @Published var holdSettings = HoldSettings()
    /// Whether the unlock of the iPhone (passcode, or Face ID / Touch ID when the person uses them) is asked before a release, a move by hand, a test fire, a change of safety and the orders to a Bambu printer (on by default).
    @Published var askPhoneLock = PhoneLock.askByDefault
    /// Whether a notice names the machine and what happened; off, which is the default, it only says that a machine needs attention.
    @Published var noticeDetails = false
    @Published var handUnlocked: Set<String> = []
    /// Whether the server has moving by hand and the test fire switched off (`hand_motion_enabled`, off by default there), as last read or as a refusal said.
    @Published var handMotionOff = false
    /// Whether the key of the certificate of the server is pinned (on by default); off, the system's authorities alone judge a secure connection.
    @Published var pinServerKey = true
    /// The machine whose hold-to-run button is held now, or nil.
    @Published var holding: String?
    private var holdTask: Task<Void, Never>?
    @Published var message: String?
    /// The restart of the server that waits for a person; only an administrator reads it.
    @Published var restartWaiting: RestartWaiting?
    private var restartReadAt: Int64?
    /// A new certificate of the server that waits for the person to accept it.
    @Published var renewedCertificate: RenewedCertificate?
    private var declinedCertificate: RenewedCertificate?
    /// The job the server did not go on with by itself, and its reason: the page of that job keeps it, a message that goes away is not enough.
    @Published var resumeRefused: (id: String, reason: String)?
    @Published var rememberMe = false
    @Published var jobs: [JobSummary] = []
    @Published var job: Job?
    @Published var head: HeadStatus?
    @Published var noHead = false
    @Published var measure: Measure?
    /// The last quality check of the machine on screen, and whether one is running now.
    @Published var quality: Quality?
    @Published var qualityBusy = false
    private var qualityLooked = false
    /// The spindle of the machine on screen (nil until the server has answered).
    @Published var spindle: SpindleInfo?
    private var spindleLooked = false
    /// Whether the machine on screen lets its G-code jobs carry the `$` lines of GRBL (nil until the server has answered).
    @Published var dollarAllowed: Bool?
    /// The job being prepared, and the text of the G-code programs started from here (to go on from the line where one stopped without choosing the file again).
    @Published var prepare = PrepareUi()
    /// The page of the settings of single objects of a laser job, and the count that tells one list of the server from another.
    @Published var laserObjects = LaserObjectsState()
    private var objectsLoads = 0
    /// The number format a person chose for the drilling files that declare none; empty while none is chosen. Kept on the phone.
    @Published private(set) var drillFormat = ""
    private var gcodeSources: [String: (name: String, text: String)] = [:]
    private var previewing: Task<Void, Never>?
    @Published var stack: [Page] = []
    @Published var language: String
    @Published var theme: ThemeId
    /// The time-out, the retries and the search on the local network (off unless the person turns it on), as the settings of the connection keep them.
    @Published var connection = ConnectionSettings()
    /// The servers found on the local network, for the person to choose one; nothing connects by itself.
    @Published var candidates: [Candidate] = []
    @Published var searching = false
    /// True once a search has ended (so "nothing found" is only said after one).
    @Published var searchEnded = false
    private var discovery: ServerDiscovery?
    private var searchTimer: Task<Void, Never>?
    /// The open logins of the person (this phone, Studio, the others) and the machines of the plugins of the server.
    @Published var sessionList: [AuthSession] = []
    /// The notices of the server; nothing is marked as read until the person says so.
    @Published var notices = NoticeList()
    @Published var workMachines: [WorkMachine] = []
    /// The last position read of each CNC machine, by id of the machine; read only and only when the person asks (nothing is polled).
    @Published var positions: [String: CncPosition] = [:]
    /// The feeder and head nodes of the pick-and-place machines, read only; empty while the server has none or has the nodes switched off.
    @Published var pnpNodes: [PnpNode] = []
    /// The heads whose confirmation of the parked nozzles is on its way, so that it is not sent twice.
    @Published var parkedSending: Set<String> = []
    /// The firmware versions of the nodes, read only; empty while the server does not read them or does not have the route.
    @Published var nodeVersions: [NodeVersion] = []
    /// The firmware updates of the drilling nodes, read only; nil while the page has nothing to show (not an administrator, or a server without them).
    @Published var nodeUpdates: NodeUpdateList?
    /// What each node said when it was last asked, and the ones being asked now or that did not answer, by id of the node.
    @Published var updateNodeInfos: [String: UpdateNodeInfo] = [:]
    @Published var updateNodeReading: Set<String> = []
    @Published var updateNodeErrors: [String: String] = [:]
    /// The update being prepared, of one node at a time: the two files, what the server said of them and what became of the confirmation.
    @Published var nodeFlash: NodeFlash?
    @Published var lots = LotBrowse()
    @Published var revisions = RevisionsUi()
    @Published var records = RecordsUi()
    @Published var schedules = SchedulesUi()
    @Published var bambuStates: [String: BambuStateUi] = [:]
    @Published var headOutputs: [String: HeadUi] = [:]
    @Published var printerFiles: [String: PrinterFilesUi] = [:]
    @Published var printerDownload: PrinterDownload?
    private var revisionsAsk = 0
    private var lotAsk = 0
    /// The 3D printers the server watches, read only; hidden while the server has the list switched off or does not have it.
    @Published var printers = PrinterListing.hidden
    /// What each printer of the list says in plain words and how its last prints went, by the key of the printer; empty while the server does not give them (an older server) or the list is hidden. Read only.
    @Published var printerWords: [String: PrinterWords] = [:]
    /// The project files (`.eh3d`) of the folder of the server, read only: nothing is asked until the person asks (the server reads its folder each time).
    @Published var folder = FolderListing.idle
    /// The jobs of the generic queue of the server (the ones of the machines of the plugins) and, for an administrator, the switches of security of the server that the app explains.
    @Published var workJobs: [WorkJob] = []
    /// The travel check and the loosened rules of the jobs on screen, by job id; the view of a job does not change, so it is asked once.
    @Published var workChecks: [String: WorkCheck] = [:]
    @Published var switches: [PolicySwitch] = []
    /// The page of the settings: the contract (the live one, or the copy of the app read-only), what became of each change and the key that is being saved.
    @Published var settingsView: LoadedContract?
    @Published var settingsNotes: [String: SettingNote] = [:]
    @Published var settingsBusy: String?
    /// The tag and the answer of the last light view of the settings (`GET /settings/values`), and the token they were read with: another login forgets them.
    private let lightCache = LightCache()
    private var lightOwner = ""

    let translator: Translator
    private let prefs = PreferencesStore()
    private let vault: SessionVault
    private var api: Eh3dApi
    /// The certificate of an https server is judged by the system and by the pin kept the first time (or paired from Studio); plain http to the local network never gets here.
    private let trust: TrustDelegate
    private let pinnedSession: URLSession
    /// The session the picture of the camera is read with: the pinned one.
    var cameraSession: URLSession { pinnedSession }
    private var poller: Task<Void, Never>?
    private var listeners: [Task<Void, Never>] = []
    private var listening: Eh3dApi?
    private var streamsUp: Set<LiveKind> = []
    private var serverChanged = false
    private var listenRound = 0
    private var visible = true
    private var lastStates: [String: String] = [:]
    private var lastJobs: [String: String] = [:]

    var page: Page { stack.last ?? .home }
    var canOperate: Bool { Roles.canOperate(login?.role ?? "") }
    var canAdmin: Bool { Roles.canAdmin(login?.role ?? "") }
    /// Whether the buttons that set a machine going are on: an operator and a link that is answering now.
    var canOrder: Bool { mayOrder(operator: canOperate, link: linkState) }
    private var orders = OrderGate()
    func tr(_ s: String) -> String { _ = language; return translator.tr(s) }
    func trf(_ s: String, _ args: Any...) -> String { _ = language; return Translator.fill(translator.tr(s), args) }

    init() {
        let saved = prefs.get("language")
        let chosen = Translator.pick(saved: saved, phone: Translator.phoneCode(tag: Locale.preferredLanguages.first ?? "en"))
        translator = Translator(language: chosen)
        let look = ThemeId.pick(prefs.get("theme"))
        theme = look
        Forge.theme = look
        language = chosen
        origin = prefs.get("origin") ?? ""
        stopOrigin = prefs.get("origin") ?? ""
        confirmStart = prefs.get("confirm_start") != "0"
        noticeDetails = prefs.get("notice_details") == "1"
        let holdStore = prefs
        holdSettings = HoldSettings.read { holdStore.get($0) }
        askPhoneLock = prefs.get(PhoneLock.switchKey).map { $0 != "0" } ?? PhoneLock.askByDefault
        pinServerKey = prefs.get(TrustDelegate.pinSwitch) != "0"
        let store = prefs
        let loadedConnection = ConnectionSettings.read(int: { key, fallback in store.get(key).flatMap { Int($0) } ?? fallback }, bool: { key, fallback in store.get(key).map { $0 == "1" } ?? fallback })
        connection = loadedConnection
        ServerErrors.ensureBundled()
        ServerWarnings.ensureBundled()
        SettingsTexts.ensureBundled()
        LaserObjectsTexts.ensureBundled()
        EmbeddedContract.ensureBundled()
        vault = SessionVault(secrets: KeychainSecrets(), prefs: prefs)
        let delegate = TrustDelegate(pins: PinStore(prefs))
        delegate.pinning = prefs.get(TrustDelegate.pinSwitch) != "0"
        trust = delegate
        pinnedSession = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
        api = Eh3dApi(origin: prefs.get("origin") ?? "", settings: loadedConnection, session: pinnedSession)
        vault.forgetIfReinstalled(hasOtherSettings: prefs.get("origin") != nil)   // a reinstalled app does not inherit the session the Keychain kept
        vault.purgeLegacy()   // the user and the password that an earlier version kept are deleted at the first start
        rememberMe = vault.loadSession(origin: origin) != nil
        delegate.onRenewed = { [weak self] shown in
            Task { @MainActor [weak self] in
                guard let self, shown != self.declinedCertificate else { return }
                self.renewedCertificate = shown
            }
        }
        Task { await start() }
    }

    /// How many times the start-up is tried again while the server is out of reach and the kept session is waiting.
    private static let startRetries = 12

    private func start() async {
        if origin.isEmpty { phase = .signedOut; return }
        api = Eh3dApi(origin: origin, settings: connection, session: pinnedSession)
        if let kept = vault.loadSession(origin: origin) {
            let mine = api
            mine.token = kept.value
            var waitMs: UInt64 = 5_000
            for _ in 0..<Self.startRetries {
                do {
                    let me = try await mine.session()
                    login = me
                    _ = try? await mine.refresh()   // a session that is back from a start gets its life whole again, and the app learns how long it lasts
                    message = nil
                    phase = .signedIn; poll(); return
                } catch let e as ApiError where e.endsKeptSession {
                    // only a refusal of the server deletes the kept session
                    vault.dropSession(); mine.token = ""; break
                } catch {
                    // with no link it stays and the start is tried again
                    message = tr("Sin conexión con el servidor.")
                    phase = .signedOut
                    try? await Task.sleep(nanoseconds: waitMs * 1_000_000)
                    waitMs = min(waitMs * 2, 60_000)
                    if api !== mine || phase != .signedOut || mine.token != kept.value { return }   // the person signed in, signed out or chose another server in the meantime
                }
            }
        }
        phase = .signedOut
    }

    func connect(host: String, port: String) {
        declinedCertificate = nil   // the person asks again: a certificate they turned down is shown again
        guard let endpoint = ServerEndpoint.fromHostAndPort(host, port) else { message = tr("La dirección del servidor no es válida (use una dirección de la red local o https://)."); return }
        Task {
            busy = true; defer { busy = false }
            do {
                let probe = Eh3dApi(origin: endpoint.origin, settings: connection, session: pinnedSession)
                let needed = try await probe.setupNeeded()
                api = probe; origin = endpoint.origin; prefs.put("origin", origin)
                codeAsked = false
                phase = needed ? .firstSetup : .signedOut
                message = nil
            } catch let e as ApiError { message = text(e) } catch { message = error.localizedDescription }
        }
    }

    func firstSetup(code: String, name: String, password: String) {
        Task {
            busy = true; defer { busy = false }
            do { try await api.setup(code: code.trimmingCharacters(in: .whitespaces), name: name.trimmingCharacters(in: .whitespaces), password: password); _ = try await doSignIn(origin: origin, name: name, password: password, remember: false) }
            catch let e as ApiError { message = text(e) } catch { message = error.localizedDescription }
        }
    }

    func signIn(origin address: String, name: String, password: String, remember: Bool, code: String = "") {
        declinedCertificate = nil
        Task {
            busy = true; defer { busy = false }
            do { _ = try await doSignIn(origin: address, name: name, password: password, remember: remember, code: TwoStep.clean(code)) }
            catch let e as ApiError { codeAsked = TwoStep.asksCode(asking: codeAsked, status: e.status, code: e.code); message = text(e) }
            catch { message = error.localizedDescription }
        }
    }

    /// The name, the password or the address changed: the code that was asked belonged to the sign-in before.
    func forgetCodeAsked() { if codeAsked { codeAsked = false } }

    private func doSignIn(origin address: String, name: String, password: String, remember: Bool, code: String = "") async throws -> Login {
        // signing in happens only while signed out: another address is another server, also while a kept session of the old one still waits to be tried
        if origin != address { api = Eh3dApi(origin: address, settings: connection, session: pinnedSession); origin = address }
        let result = try await api.login(name: name.trimmingCharacters(in: .whitespaces), password: password, code: code)
        codeAsked = false
        api.token = result.token
        login = result
        var kept = true
        if remember { kept = vault.saveSession(SessionCookie(name: "token", value: result.token), origin: origin) } else { vault.dropSession() }   // only the token of the session is ever kept, and only when asked
        rememberMe = remember
        prefs.put("origin", origin)
        message = kept ? nil : tr("El llavero no ha guardado la sesión: al abrir la app habrá que entrar de nuevo.")
        stack = []
        if stopOrigin != origin { stopLost = [:]; stopNotes = []; stopUnconfirmed = []; stopAll = nil; stopAllFailed = false; stopOrigin = origin }
        phase = .signedIn
        let again = stopsToResend(pendingStops, nowMs: clock(), origin: origin)
        pendingStops = []
        for id in again { stopping(id) { try await self.api.stopMachine(id) } }
        poll()
        return result
    }

    func signOut(everywhere: Bool = false) {
        poller?.cancel()
        stopListening()
        stopSearch()
        // the call that ends the session goes with the token that is being closed, not with the empty one set just below; a sign-out waits for nothing, so it is not tried again
        let closing = Eh3dApi(origin: origin, token: api.token, settings: ConnectionSettings(timeoutS: connection.timeoutS, retries: 0), session: pinnedSession)
        Task {
            if everywhere { _ = try? await closing.logoutAll() } else { await closing.logout() }
        }
        vault.forgetAll()
        rememberMe = false
        api.token = ""
        codeAsked = false
        forgetServerData()
        stack = []
        phase = .signedOut
    }

    /// Everything that was read from the server, whichever way the session ends. The warnings of a stop stay: they are cleared when the person signs in to another server.
    private func forgetServerData() {
        login = nil; twoStep = TwoStepState(); fleet = .empty; job = nil; head = nil; jobs = []; measure = nil; quality = nil; spindle = nil
        notices = NoticeList(); sessionList = []; workMachines = []; pnpNodes = []; nodeVersions = []; workJobs = []; workChecks = [:]; switches = []; printers = .hidden; printerWords = [:]; folder = .idle
        restartWaiting = nil; restartReadAt = nil
        settingsView = nil; settingsNotes = [:]; lastStates = [:]; lastJobs = [:]; lastWorkStates = [:]; workStale = false; link = ServerLink()
        forgetNodeUpdates()
        forgetLots()
        forgetRecords()
        laserObjects = LaserObjectsState()
    }

    // ---- the settings of the connection
    private func saveConnection(_ value: ConnectionSettings) {
        connection = value
        api.settings = value
        prefs.put(ConnectionSettings.keyTimeout, String(value.timeoutS))
        prefs.put(ConnectionSettings.keyRetries, String(value.retries))
        prefs.put(ConnectionSettings.keyMdns, value.mdns ? "1" : "0")
    }

    func chooseTimeout(_ seconds: Int) { saveConnection(connection.withTimeout(seconds)) }
    func chooseRetries(_ count: Int) { saveConnection(connection.withRetries(count)) }

    /// The notices with the app closed are off until the person switches them on, and the switch is not even shown in a build without the push service (`Push.available`).
    var push: Bool { Push.available && prefs.get(PushNotice.switchKey) == "1" }

    /// Switches the notices: the server learns or forgets this phone. A server without them answers an error that changes nothing here.
    func choosePush(_ on: Bool) {
        guard Push.available else { return }
        prefs.put(PushNotice.switchKey, on ? "1" : "0")
        objectWillChange.send()
        let server = api
        if on { registerForPush() } else {
            Push.withToken { token in Task { _ = try? await server.forgetPhone(token: token); Push.stop() } }
        }
    }

    /// Tells the server this phone's token when the notices are on; called when the switch is turned on and after signing in.
    func registerForPush() {
        guard Push.available, push else { return }
        let server = api
        Push.withToken { token in
            if PushNotice.shouldRegister(available: Push.available, on: true, token: token) { Task { _ = try? await server.registerPhone(token: token) } }
        }
    }

    /// The search for the server on the local network is off by default; turning it off also stops a search that is running and forgets what it found.
    func chooseMdns(_ on: Bool) {
        saveConnection(connection.withMdns(on))
        if !on { stopSearch(); candidates = [] }
    }

    /// Looks for `_eh3d._tcp` on the local network for a few seconds (only when the person turned the search on); what is found is shown, never used by itself.
    func searchNetwork() {
        if !connection.mdns || searching { return }
        candidates = []
        searchEnded = false
        searching = true
        let found = ServerDiscovery { [weak self] host, port, secure in
            Task { @MainActor in
                guard let self else { return }
                self.candidates = addCandidate(self.candidates, host: host, port: port, secure: secure)
            }
        }
        discovery = found
        found.start()
        searchTimer = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            if !Task.isCancelled { self?.stopSearch() }
        }
    }

    func stopSearch() {
        searchTimer?.cancel(); searchTimer = nil
        discovery?.stop(); discovery = nil
        if searching { searchEnded = true }
        searching = false
    }

    // ---- the project files of the folder of the server (read only)
    /// Reads the list of project files of the folder of the server. A server without a folder (409 `project_folder_off`) is said as a plain fact; any other refusal is told with its sentence.
    func readFolder() {
        Task {
            do {
                let read = try await api.folderProjects()
                folder = FolderListing(.listed, projects: read.projects, truncated: read.truncated)
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else { folder = FolderListing(folderViewAfterFailure(code: e.code), message: text(e)) }
            } catch { message = error.localizedDescription }
        }
    }

    /// Reads again the branches of one project file, by the identifier inside the file.
    func readFolderBranches(_ project: FolderProject) {
        if project.id.isEmpty { return }
        Task {
            do {
                let read = try await api.folderBranches(project.id)
                folder = folder.withFresh(project.id, read.branches)
            } catch let e as ApiError { if e.unauthorized { signOut() } else { message = text(e) } }
            catch { message = error.localizedDescription }
        }
    }

    // ---- two-step sign-in of the own account
    /// Reads whether the account has the second step. A server without it (404), or a login that may not ask (403), shows no card.
    func loadTwoStep() {
        Task {
            do {
                let status = try await api.totpStatus()
                if login != nil { twoStep.status = status }
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else if e.status == 403 || e.status == 404 { twoStep = TwoStepState() }
            } catch { message = error.localizedDescription }
        }
    }

    private func twoStepAsk(_ work: @escaping @MainActor () async throws -> Void) {
        if twoStep.busy { return }
        twoStep.busy = true
        twoStep.message = nil
        Task {
            defer { twoStep.busy = false }
            do { try await work() }
            catch let e as ApiError {
                if e.unauthorized { signOut(); return }
                twoStep.message = text(e)
                switch e.code {
                case "totp_no_setup": twoStep.setup = nil
                case "totp_already_enabled", "totp_not_enabled": twoStep.setup = nil; loadTwoStep()
                case "unreachable": loadTwoStep()   // the answer was lost: ask the server what it did
                default: break
                }
            } catch { twoStep.message = error.localizedDescription }
        }
    }

    func twoStepBegin(password: String) { twoStepAsk { self.twoStep.setup = try await self.api.totpSetup(password: password) } }

    func twoStepEnable(code: String) {
        twoStepAsk {
            let codes = try await self.api.totpEnable(code: TwoStep.clean(code))
            self.twoStep.status = TwoStepStatus(enabled: true, recoveryLeft: codes.count)
            self.twoStep.setup = nil
            self.twoStep.recovery = codes
            self.loadSessions()   // the server closed the other logins
        }
    }

    func twoStepDisable(password: String, code: String) {
        twoStepAsk {
            try await self.api.totpDisable(password: password, code: TwoStep.clean(code))
            self.twoStep.status = TwoStepStatus(enabled: false, recoveryLeft: 0)
            self.twoStep.recovery = []
        }
    }

    func twoStepNewCodes(password: String, code: String) {
        twoStepAsk {
            let codes = try await self.api.totpRecoveryCodes(password: password, code: TwoStep.clean(code))
            self.twoStep.status = TwoStepStatus(enabled: true, recoveryLeft: codes.count)
            self.twoStep.recovery = codes
        }
    }

    func twoStepCancel() { twoStep.setup = nil; twoStep.message = nil }

    /// The person says the recovery codes are kept: they are not shown again.
    func twoStepSaved() { twoStep.recovery = [] }

    // ---- the notices of the server
    /// The list, or "not offered" for a server without it (404) and a login that may not read it (403). Anything else is for the caller.
    private func readNotices() async throws -> NoticeList {
        do { return NoticeList(items: try await api.notifications(), loaded: true) }
        catch let e as ApiError where e.status == 403 || e.status == 404 { return NoticeList(loaded: true, absent: true) }
    }

    func loadNotices() {
        Task {
            do { notices = try await readNotices() }
            catch let e as ApiError { if e.unauthorized { signOut() } else if e.status != 0 { message = text(e) } }
            catch { message = error.localizedDescription }
        }
    }

    func markNotices(_ ids: [Int]) {
        if ids.isEmpty { return }
        Task {
            do { try await api.markNotificationsRead(ids); notices = notices.markedRead(ids) }
            catch let e as ApiError { if e.unauthorized { signOut() } else { message = text(e) } }
            catch { message = error.localizedDescription }
        }
    }

    // ---- the open logins
    func loadSessions() {
        Task {
            do { sessionList = try await api.sessions() }
            catch let e as ApiError { if e.unauthorized { signOut() } else if !e.forbidden { message = text(e) } }
            catch { message = error.localizedDescription }
        }
    }

    func closeSession(_ id: String) {
        Task {
            do { try await api.closeSession(id); sessionList = try await api.sessions() }
            catch let e as ApiError { if e.unauthorized { signOut() } else { message = text(e) } }
            catch { message = error.localizedDescription }
        }
    }

    // ---- the machines of the plugins and the switches of the server
    /// The emergency stop of a machine of a plugin: one touch, no question. It says only what the server says of it: stopped, sent and not confirmed, or not delivered.
    /// While a stop has no answer the screen says so after a few seconds; the returned task is cancelled when the answer or the failure is there, and takes its line back.
    private func watchSlowStop(_ machineId: String, _ machineName: String) -> Task<Void, Never> {
        let line = slowStopText(machineName, { tr($0) })
        return Task {
            try? await Task.sleep(nanoseconds: slowStopMs * 1_000_000)
            if !Task.isCancelled { stopLost[machineId] = line }
        }
    }

    private func endSlowStop(_ task: Task<Void, Never>, _ machineId: String, _ machineName: String) {
        task.cancel()
        if stopLost[machineId] == slowStopText(machineName, { tr($0) }) { stopLost[machineId] = nil }
    }

    func emergencyStopWork(_ machine: WorkMachine) {
        let slow = watchSlowStop(machine.id, machine.name)
        Task {
            do {
                let reply = try await api.emergencyStopWorkReply(machine)
                endSlowStop(slow, machine.id, machine.name)
                if let answer = reply.answer { tellStop(machine.id, machine.name, answer) }
            }
            catch let e as ApiError {
                endSlowStop(slow, machine.id, machine.name)
                stopNotes.removeAll { $0.machineId == machine.id }
                stopUnconfirmed.insert(machine.id)
                if let line = stopFailureLine(machine.name, status: e.status, unauthorized: e.unauthorized, code: e.code, { tr($0) }) { stopLost[machine.id] = line }
                message = (e.unauthorized || e.status == 0 || e.status >= 500 || e.code == "bad_json") ? tr("La orden de parada NO ha llegado al servidor. Use la parada física de la máquina.") : text(e)
                if e.unauthorized { signOut() }
            } catch {
                endSlowStop(slow, machine.id, machine.name)
                stopUnconfirmed.insert(machine.id)
                stopLost[machine.id] = stopFailureLine(machine.name, status: 0, unauthorized: false, code: "", { tr($0) })
                message = tr("La orden de parada NO ha llegado al servidor. Use la parada física de la máquina.")
            }
            refreshNow()
        }
    }

    /// What the server answered to a stop: a failure is a red line, anything else a note that says no more than the server said.
    private func tellStop(_ machineId: String, _ machineName: String, _ answer: StopAnswer) {
        stopNotes.removeAll { $0.machineId == machineId }
        if let lost = stopLostText(machineName, answer, { tr($0) }) {
            stopLost[machineId] = lost
            message = lost
        } else {
            stopLost[machineId] = nil
            stopNotes.append(noteOfStop(machineId, machineName, atMs: clock(), answer))
        }
        // `idle` confirms nothing and takes nothing back
        if answer.kind == .stopped { stopUnconfirmed.remove(machineId) } else if answer.kind != .idle { stopUnconfirmed.insert(machineId) }
    }

    /// Releases the latch of a machine of a plugin (an administrator; the screen has asked twice).
    func releaseWork(_ machine: WorkMachine) {
        withPhoneLock {
            self.order("release \(machine.id)") {
                guard let answer = try await self.api.releaseWorkReply(machine) else { return }
                if let why = printerNotReset(answer) { self.message = self.trf("El enclavamiento se ha soltado, pero la impresora NO se ha reiniciado: %s", why) }
                else { self.message = self.tr("Se ha soltado el enclavamiento.") }
            }
        }
    }

    /// Switches one heater of a printer off. An order with no answer is told as not confirmed: the printer is still to be looked at.
    func heaterOff(_ machine: WorkMachine, heater: String) {
        Task {
            do {
                try await api.heaterOff(machine.id, heater: heater)
                message = trf("Orden de apagar %s enviada. Mire la impresora.", heater)
            } catch let e as ApiError {
                let why = e.status == 0 || e.status >= 500 ? "" : " " + text(e)
                message = tr("La orden de apagar NO se ha podido confirmar: mire la impresora y, si sigue caliente, córtele la corriente.") + why
                if e.unauthorized { signOut() }
            } catch { message = tr("La orden de apagar NO se ha podido confirmar: mire la impresora y, si sigue caliente, córtele la corriente.") }
            refreshNow()
        }
    }

    /// One order to a Bambu printer, sent once; the screen has asked twice for the ones that heat, pause or stop.
    func bambuOrder(_ machine: WorkMachine, _ name: String, _ body: String) {
        let key = BambuOrders.gateKey(machine: machine.id, order: name, body: body)
        let stops = body == BambuOrders.printBody(action: "stop")
        let send = {
            self.order(key, onError: stops ? { (e: ApiError) -> String in
                e.status == 0 || e.status >= 500 ? self.tr("La orden de detener la impresión puede no haber llegado a la impresora. Mírela y deténgala en su pantalla si sigue imprimiendo.") : self.text(e)
            } : nil) { try await self.api.bambuOrder(machine.id, order: name, body: body); self.message = self.tr("Orden enviada.") }
        }
        // the stop of a print is never held back
        if stops { send() } else { withPhoneLock(send) }
    }

    /// Adjusts the laser job that runs on a machine, sent once: the screen checked the percents against the bounds of the server and the ceiling of the phone, and the server decides in the end; the
    /// unlock of the iPhone comes first when the switch asks for it.
    func laserAdjust(_ machine: WorkMachine, _ body: String) {
        withPhoneLock {
            self.order("laser \(machine.id) adjust") {
                let done = LiveAdjust.parseAnswer(try await self.api.laserAdjust(machine.id, body: body))
                self.message = done == nil ? self.tr("Orden enviada.")
                    : self.trf("Trabajo ajustado: potencia %s %%, velocidad %s %%.", done?.powerPct.map(String.init) ?? "-", done?.speedPct.map(String.init) ?? "-")
            }
        }
    }

    /// Makes the server forget the certificate it remembered for a Bambu printer: an administrator only, sent once, and the screen has asked twice; the unlock of the iPhone comes first when the switch asks for it.
    func bambuForgetCertificate(_ machine: WorkMachine) {
        if !canAdmin { return }
        withPhoneLock {
            self.order("bambu \(machine.id) forget-certificate") {
                let forgotten = BambuCertificate.wasForgotten(answer: try await self.api.bambuForgetCertificate(machine.id))
                self.message = forgotten ? self.tr("El certificado se ha olvidado.") : self.tr("El servidor no tenía ningún certificado que olvidar.")
            }
        }
    }

    /// Reads where a CNC machine is. An answer that is not a position says so; a login that ended signs out.
    func readPosition(_ machine: WorkMachine) {
        Task {
            do {
                let body = try await api.cncPosition(machine.id)
                if let read = CncPosition.parse(body) { positions[machine.id] = read } else { message = tr("El servidor no ha dado la posición de la máquina.") }
            }
            catch let e as ApiError { if e.unauthorized { signOut() } else { message = text(e) } }
            catch { message = error.localizedDescription }
        }
    }

    func cancelWorkJob(_ id: String) { act { try await self.api.cancelWorkJob(id) } }

    /// Opens the update of one node, or closes it with nil. Nothing is opened while an image is on its way.
    func chooseNodeUpdate(_ id: String?) {
        if !canAdmin || nodeFlash?.busy == true { return }
        nodeFlash = id.map { NodeFlash(node: $0) }
    }

    func pickNodeImage(_ url: URL) { pickNodeFile(url, limit: maxFirmwareBytes) { flash, name, data in flash.imageName = name; flash.image = data } }

    func pickNodeSignature(_ url: URL) { pickNodeFile(url, limit: maxSignatureBytes) { flash, name, data in flash.signatureName = name; flash.signature = String(decoding: data, as: UTF8.self) } }

    /// Reads a file of the phone into the update that is open; a new file drops the check of the old ones.
    private func pickNodeFile(_ url: URL, limit: Int, _ put: (inout NodeFlash, String, Data) -> Void) {
        guard var flash = nodeFlash, !flash.busy else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            if size > limit { flash.error = tr("El archivo es demasiado grande."); nodeFlash = flash; return }
            let data = try Data(contentsOf: url)
            if data.count > limit { flash.error = tr("El archivo es demasiado grande."); nodeFlash = flash; return }
            put(&flash, url.lastPathComponent, data)
            flash.checked = nil; flash.done = false; flash.error = nil
        } catch { flash.error = tr("No se pudo leer el archivo.") }
        nodeFlash = flash
    }

    /// Sends the two files to the server to be checked. Nothing is written on the node.
    func checkNodeImage() {
        guard canAdmin, var flash = nodeFlash, !flash.busy, let image = flash.image, !flash.signature.isEmpty else { return }
        flash.busy = true; flash.checked = nil; flash.done = false; flash.error = nil
        nodeFlash = flash
        Task {
            var after = flash
            after.busy = false
            do { after.checked = try await api.checkNodeImage(flash.node, image: image, signature: flash.signature) }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; after.error = text(e) }
            catch { after.error = error.localizedDescription }
            if login != nil && nodeFlash?.node == flash.node { nodeFlash = after }
        }
    }

    /// Asks the server which certificate the node shows, for the person to compare it with the one of the panel of the node.
    func readNodeCertificate() {
        guard canAdmin, var flash = nodeFlash, !flash.busy else { return }
        flash.busy = true; flash.certificate = nil; flash.error = nil
        nodeFlash = flash
        Task {
            var after = flash
            after.busy = false
            do { after.certificate = try await api.nodeCertificate(flash.node) }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; after.error = text(e) }
            catch { after.error = error.localizedDescription }
            if login != nil && nodeFlash?.node == flash.node { nodeFlash = after }
        }
    }

    /// Trusts the certificate that is on screen, with the password (and the code) typed for this one request. The list is read again afterwards.
    func confirmNodeCertificate(_ identity: Identity) {
        guard canAdmin, var flash = nodeFlash, !flash.busy, let shown = flash.certificate else { return }
        flash.busy = true; flash.error = nil
        nodeFlash = flash
        Task {
            var after = flash
            after.busy = false
            do {
                try await api.confirmNodeCertificate(flash.node, sha256: shown, identity: identity)
                after = NodeFlash(node: flash.node)
                loadNodeUpdates()
            } catch let e as ApiError {
                if e.unauthorized { signOut(); return }
                if !keepsCheckedImage(e.code) { after.certificate = nil }
                after.error = text(e)
                if e.code == "node_certificate_changed" { loadNodeUpdates() }
            } catch { after.certificate = nil; after.error = error.localizedDescription }
            if login != nil { nodeFlash = after }
        }
    }

    /// Confirms the checked image with the password (and the code) typed for this one request and dropped. Sent once: without an answer the screen says the node may be
    /// updating and asks to read its version, it never sends it again by itself.
    func sendNodeImage(_ identity: Identity) {
        guard canAdmin, var flash = nodeFlash, !flash.busy, let checked = flash.checked else { return }
        flash.busy = true; flash.error = nil
        nodeFlash = flash
        Task {
            var after = flash
            after.busy = false
            do {
                try await api.sendNodeImage(flash.node, sha256: checked.sha256, identity: identity)
                updateNodeInfos[flash.node] = nil
                after = NodeFlash(node: flash.node)
                after.done = true
            } catch let e as ApiError {
                if e.unauthorized { signOut(); return }
                if !keepsCheckedImage(e.code) { after.checked = nil }
                after.error = updateMayBeRunning(status: e.status, neverSent: e.neverSent) ? tr("No ha llegado respuesta: puede que el nodo se esté actualizando. Lea su versión antes de volver a enviar.") : text(e)
            } catch { after.checked = nil; after.error = error.localizedDescription }
            if login != nil { nodeFlash = after }
        }
    }

    private func forgetLots() { lotAsk += 1; lots = LotBrowse() }

    private func forgetNodeUpdates() { nodeUpdates = nil; updateNodeInfos = [:]; updateNodeReading = []; updateNodeErrors = [:]; nodeFlash = nil }

    /// Reads the nodes registered for firmware updates; only an administrator is allowed to, and a server without the route shows nothing.
    func loadNodeUpdates() {
        if !canAdmin { forgetNodeUpdates(); return }
        Task {
            do {
                let list = try await api.nodeUpdates()
                if login != nil { nodeUpdates = list; updateNodeInfos = [:]; updateNodeErrors = [:] }
            } catch let e as ApiError { if e.unauthorized { signOut() } else if e.status != 0 { forgetNodeUpdates() } }
            catch {}
        }
    }

    /// Asks one node, through the server, which version it runs. Nothing is written on the node.
    func readUpdateNode(_ id: String) {
        if !canAdmin || updateNodeReading.contains(id) { return }
        updateNodeReading.insert(id)
        updateNodeInfos[id] = nil
        updateNodeErrors[id] = nil
        Task {
            defer { updateNodeReading.remove(id) }
            do {
                let info = try await api.updateNodeInfo(id)
                if login != nil { updateNodeInfos[id] = info }
            } catch let e as ApiError { if e.unauthorized { signOut() } else if login != nil { updateNodeErrors[id] = text(e) } }
            catch { if login != nil { updateNodeErrors[id] = error.localizedDescription } }
        }
    }

    /// One step of the page of the lot results. An answer that arrives after another step was asked for is dropped.
    private func lotStep(_ next: LotBrowse, _ work: @escaping (LotBrowse) async throws -> LotBrowse) {
        lotAsk += 1
        let ask = lotAsk
        var waiting = next
        waiting.loading = true
        waiting.error = nil
        lots = waiting
        Task {
            var failed = next
            failed.loading = false
            do {
                var done = try await work(next)
                done.loading = false
                done.error = nil
                if ask == lotAsk && login != nil { lots = done }
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else if ask == lotAsk && login != nil { failed.error = text(e); lots = failed }
            } catch {
                if ask == lotAsk && login != nil { failed.error = error.localizedDescription; lots = failed }
            }
        }
    }

    func lotOpenApp(_ app: String) {
        var next = LotBrowse()
        next.app = app
        lotStep(next) { step in var out = step; out.projects = try await self.api.storeProjects(app); return out }
    }

    func lotOpenProject(_ project: StoreProject) {
        var next = lots
        next.project = project; next.files = nil; next.file = nil; next.results = nil
        lotStep(next) { step in var out = step; out.files = try await self.api.storeEh3dFiles(step.app, project.id); return out }
    }

    func lotOpenFile(_ file: String) {
        guard let project = lots.project else { return }
        var next = lots
        next.file = file; next.results = nil
        lotStep(next) { step in var out = step; out.results = try await self.api.lotResults(step.app, project.id, file); return out }
    }

    private func forgetRecords() {
        revisionsAsk += 1
        revisions = RevisionsUi(); records = RecordsUi(); headOutputs = [:]; printerFiles = [:]
        schedules = SchedulesUi(); bambuStates = [:]
        printerFileMoved(saved: false, tell: false)
    }

    /// One step of the page of the revisions. An answer that arrives after another step was asked for is dropped.
    private func revisionStep(_ next: RevisionsUi, _ work: @escaping (RevisionsUi) async throws -> RevisionsUi) {
        revisionsAsk += 1
        let ask = revisionsAsk
        var waiting = next
        waiting.loading = true
        waiting.error = nil
        revisions = waiting
        Task {
            var failed = next
            failed.loading = false
            do {
                var done = try await work(next)
                done.loading = false
                done.error = nil
                if ask == revisionsAsk && login != nil { revisions = done }
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else if ask == revisionsAsk && login != nil { failed.error = text(e); revisions = failed }
            } catch {
                if ask == revisionsAsk && login != nil { failed.error = error.localizedDescription; revisions = failed }
            }
        }
    }

    func revisionsList() {
        var next = RevisionsUi()
        next.showWithdrawn = revisions.showWithdrawn
        revisionStep(next) { step in var out = step; out.projects = try await self.api.sharedProjects(); return out }
    }

    func revisionsOpen(_ id: String) {
        var next = revisions
        next.open = nil
        revisionStep(next) { step in var out = step; out.open = try await self.api.sharedProject(id, withdrawn: step.showWithdrawn); return out }
    }

    func revisionsShowWithdrawn(_ show: Bool) {
        guard let open = revisions.open else { return }
        var next = revisions
        next.showWithdrawn = show
        revisionStep(next) { step in var out = step; out.open = try await self.api.sharedProject(open.id, withdrawn: show); return out }
    }

    /// Sent once, after the person said yes; the project is read again to show what the server holds now.
    func revisionChange(_ number: Int, withdraw: Bool) {
        guard let open = revisions.open else { return }
        if revisions.loading || !mayWithdraw(open, user: login?.name ?? "", operator: canOperate, admin: canAdmin) { return }
        revisionStep(revisions) { step in
            try await self.api.setRevisionWithdrawn(open.id, number, withdraw: withdraw)
            var out = step
            out.open = try await self.api.sharedProject(open.id, withdrawn: step.showWithdrawn)
            return out
        }
    }

    func recordsLoad() {
        records.loading = true
        records.error = nil
        Task {
            var out = RecordsUi()
            do { out.processes = try await api.boardProcesses() }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; out.error = text(e) }
            catch { out.error = error.localizedDescription }
            do { out.tests = try await api.materialTests() }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; out.error = text(e) }
            catch { out.error = error.localizedDescription }
            if login != nil { records = out }
        }
    }

    func schedulesLoad() { scheduleStep(nil) }

    func scheduleRemove(_ id: String) {
        guard let item = schedules.list?.items.first(where: { $0.id == id }), mayRemoveSchedule(operator: canOperate, item) else { return }
        scheduleStep(id)
    }

    private func scheduleStep(_ remove: String?) {
        if schedules.loading { return }
        schedules.loading = true
        schedules.error = nil
        Task {
            var out = schedules
            out.loading = false
            // the list is read again also when the server refused to take one away, so that the page shows what there is
            do { if let id = remove { try await api.removeSchedule(id) } }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; out.error = text(e) }
            catch { out.error = error.localizedDescription }
            do { out.list = try await api.schedules() }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; out.list = nil; out.error = out.error ?? text(e) }
            catch { out.list = nil; out.error = out.error ?? error.localizedDescription }
            if login != nil { schedules = out }
        }
    }

    /// One read of the state of a `bambu` machine, never sooner than the server says.
    func bambuStateRead(_ machine: String) {
        var waiting = bambuStates[machine] ?? BambuStateUi()
        if waiting.loading { return }
        if clock() < waiting.readyAtMs { message = tr("Espere unos segundos antes de volver a leer."); return }
        waiting.loading = true
        waiting.error = nil
        bambuStates[machine] = waiting
        Task {
            var out = waiting
            out.loading = false
            do {
                let reading = try await api.bambuState(machine)
                out.reading = reading
                out.readyAtMs = clock() + Int64(reading.waitS) * 1000
            } catch let e as ApiError {
                if e.unauthorized { signOut(); return }
                out.error = text(e)
                out.readyAtMs = clock() + Int64(bambuMinWaitS) * 1000
            } catch { out.error = error.localizedDescription }
            if login != nil { bambuStates[machine] = out }
        }
    }

    private func headStep(_ node: String, _ order: (() async throws -> Void)?) {
        var waiting = headOutputs[node] ?? HeadUi()
        waiting.loading = true
        waiting.error = nil
        headOutputs[node] = waiting
        Task {
            var out = HeadUi()
            do { try await order?() }
            catch let e as ApiError {
                if e.unauthorized { signOut(); return }
                out.error = e.code == "phone_start_refused" ? tr("El servidor no deja encender salidas del cabezal desde el teléfono (ajuste «pnp_head_phone_outputs», apagado de serie).") : text(e)
                message = out.error
            }
            catch { out.error = error.localizedDescription; message = out.error }
            do { out.outputs = try await api.headOutputs(node) }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; if out.error == nil { out.error = text(e) } }
            catch { if out.error == nil { out.error = error.localizedDescription } }
            out.check = headOutputs[node]?.check
            if login != nil { headOutputs[node] = out }
        }
    }

    func headRead(_ node: String) { headStep(node, nil) }

    /// Sent once, after the person confirmed and typed the password, which is not kept. The server decides whether a phone may.
    func headSwitchOn(_ node: String, password: String, order: HeadOn) {
        if !canOrder || password.isEmpty || headOutputs[node]?.loading == true { return }
        headOutputs[node]?.check = nil
        headStep(node) {
            if let result = try await self.api.headSwitchOn(node, password: password, order: order) { self.headOutputs[node]?.check = result }
        }
    }

    /// Sent once, after the person looked at the head, confirmed and typed the password, which is not kept.
    func headParked(_ node: String, password: String) {
        if !canOrder || password.isEmpty || parkedSending.contains(node) { return }
        parkedSending.insert(node)
        Task {
            defer { parkedSending.remove(node) }
            do {
                try await api.confirmHeadParked(node, password: password)
                if login != nil {
                    if let i = pnpNodes.firstIndex(where: { $0.id == node }) { pnpNodes[i].needsParked = false }
                    message = tr("El servidor ha anotado que las boquillas están aparcadas.")
                }
            }
            catch let e as ApiError {
                if e.unauthorized { signOut(); return }
                message = e.code == "phone_start_refused" ? tr("Este servidor no deja confirmar las boquillas desde el teléfono: actualícelo o confirme en el panel del cabezal.") : text(e)
            }
            catch { message = error.localizedDescription }
        }
    }

    /// Switching off and stopping are sent at once, with no question: a stop is never asked.
    func headActuatorOff(_ node: String, _ actuator: Int) { headStep(node) { try await self.api.headActuatorOff(node, actuator) } }

    func headDispenserStop(_ node: String) { headStep(node) { try await self.api.headDispenserStop(node) } }

    func printerFilesList(_ machine: String) {
        var waiting = PrinterFilesUi()
        waiting.loading = true
        printerFiles[machine] = waiting
        Task {
            var out = PrinterFilesUi()
            do { out.files = try await api.printerFiles(machine) }
            catch let e as ApiError { if e.unauthorized { signOut(); return }; out.error = text(e) }
            catch { out.error = error.localizedDescription }
            if login != nil { printerFiles[machine] = out }
        }
    }

    /// Downloads one file of the printer into a temporary folder; the person then chooses where it goes.
    func printerFileSave(_ machine: String, _ file: PrinterFile) {
        guard let shown = printerFiles[machine]?.files else { return }
        let limit = shown.maxBytes > 0 ? shown.maxBytes : printerFileFallbackMax
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let destination = folder.appendingPathComponent(safeFileName(file.name))
        printerFileMoved(saved: false, tell: false)   // a copy whose picker was cancelled is removed before the next one
        Task {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try await api.downloadPrinterFile(machine, file.name, max: limit, to: destination)
                if login != nil { printerDownload = PrinterDownload(machine: machine, url: destination) } else { try? FileManager.default.removeItem(at: folder) }
            } catch let e as ApiError {
                try? FileManager.default.removeItem(at: folder)
                if e.unauthorized { signOut() } else { message = e.code == "local_write" ? tr("No se pudo guardar el archivo.") : text(e) }
            } catch {
                try? FileManager.default.removeItem(at: folder)
                message = tr("No se pudo guardar el archivo.")
            }
        }
    }

    /// The person chose where the copy goes, or did not: the temporary folder is removed.
    func printerFileMoved(saved: Bool, tell: Bool = true) {
        if let url = printerDownload?.url { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        printerDownload = nil
        if saved && tell { message = tr("Archivo guardado.") }
    }

    /// Reads the switches of security of the server that the app explains; only an administrator is allowed to, and a server that does not have them shows none.
    func loadSwitches() {
        if !canAdmin { switches = []; return }
        Task {
            do { switches = try await api.policySwitches() }
            catch let e as ApiError { if e.unauthorized { signOut() } else if e.status != 0 { switches = [] } }
            catch {}
        }
    }

    /// Reads the settings of the server: the full contract for an administrator; for any other login (or an administrator whose token cannot read the contract) the values in force of the light view with the
    /// labels of the copy of the app, read-only, asking again with the ETag of the last answer; when neither can be read, the copy alone with the reason.
    func loadSettings() {
        Task {
            if lightOwner != api.token { lightCache.clear(); lightOwner = api.token }
            let read = await readSettings(
                role: login?.role,
                full: { () async throws -> String in
                    do { return try await self.api.settingsContract() }
                    catch let e as ApiError { if e.unauthorized { self.signOut() }; throw e }
                },
                light: { (tag: String?) async throws -> LightReply in
                    do { return try await self.api.settingsValues(etag: tag) }
                    catch let e as ApiError { if e.unauthorized { self.signOut() }; throw e }
                },
                embedded: EmbeddedContract.get(), cache: lightCache)
            settingsView = read.loaded
        }
    }

    /// Sends one change of a setting by the route its entry of the contract names (the screen has asked a second time when the risk is high). A value looser than recommended makes the server ask for
    /// `confirm_weak`: `onWeak` is called so the screen asks again, and nothing is sent twice by itself.
    func changeSetting(_ setting: Setting, value: SettingValue, confirmWeak: Bool, identity: Identity? = nil, onIdentity: @escaping () -> Void, onWeak: @escaping () -> Void) {
        withPhoneLock { self.sendSetting(setting, value: value, confirmWeak: confirmWeak, identity: identity, onIdentity: onIdentity, onWeak: onWeak) }
    }

    private func sendSetting(_ setting: Setting, value: SettingValue, confirmWeak: Bool, identity: Identity?, onIdentity: @escaping () -> Void, onWeak: @escaping () -> Void) {
        if settingsBusy != nil { return }
        settingsBusy = setting.key
        settingsNotes[setting.key] = nil
        Task {
            defer { settingsBusy = nil }
            do {
                let result = try await saveSetting(send: { method, path, body in try await self.api.writeSetting(method: method, path: path, body: body) }, setting, value: value, confirmWeak: confirmWeak, identity: identity)
                switch result {
                case .saved(let restart):
                    settingsNotes[setting.key] = SettingNote(ok: true, text: SettingsTexts.text(restart ? "ssc_saved_restart" : "ssc_saved", language: language))
                    loadSettings()
                case .needsWeakConfirm:
                    onWeak()
                case .needsIdentity:
                    onIdentity()
                case .refused(let error):
                    if error.unauthorized { signOut() } else {
                        let words = text(error)
                        settingsNotes[setting.key] = SettingNote(ok: false, text: words)
                        message = words
                        if mayHaveArrived(status: error.status, neverSent: error.neverSent) {
                            message = tr("El servidor no respondió: el cambio puede haber llegado. Los ajustes se vuelven a leer.")
                            loadSettings()
                        }
                    }
                }
            } catch { message = error.localizedDescription }
        }
    }

    private func announce(_ text: String) { UIAccessibility.post(notification: .announcement, argument: text) }

    func dismissMessage() { message = nil }
    /// Switching a protection off asks for the unlock; switching it on does not.
    private func loosen(_ on: Bool, _ apply: @escaping () -> Void) { if on { apply() } else { withPhoneLock(apply) } }
    func setConfirmStart(_ value: Bool) { loosen(value) { self.confirmStart = value; self.prefs.put("confirm_start", value ? "1" : "0") } }
    func setHoldSettings(_ value: HoldSettings, done: @escaping () -> Void) {
        guard value.valid() else { return }
        withPhoneLock {
            self.holdSettings = value
            for (key, text) in HoldSettings.pairs(value) { self.prefs.put(key, text) }
            done()
        }
    }
    func setNoticeDetails(_ value: Bool) { noticeDetails = value; prefs.put("notice_details", value ? "1" : "0") }
    func setAskPhoneLock(_ value: Bool) { loosen(value) { self.askPhoneLock = value; self.prefs.put(PhoneLock.switchKey, value ? "1" : "0") } }
    func setPinServerKey(_ value: Bool) { loosen(value) { self.pinServerKey = value; self.trust.pinning = value; self.prefs.put(TrustDelegate.pinSwitch, value ? "1" : "0") } }

    /// The host of the address of the server, or "" when there is none.
    var serverHost: String { URL(string: origin.trimmingCharacters(in: .whitespaces))?.host ?? "" }
    /// The keys kept for the server.
    func serverPins(for host: String) -> [String] { PinStore(prefs).pins(for: host) }
    /// Pairs the server with the key of a QR code of Studio (`eh3d-pin:...`); false when the text is not a pin or names another host.
    func pairServer(_ qrText: String, host: String) -> Bool {
        guard !host.isEmpty, let parsed = PinStore.parseQr(qrText) else { return false }
        if let named = parsed.host, named.lowercased() != host.lowercased() { return false }
        let store = PinStore(prefs)
        store.unmarkPublic(host)   // a key paired by hand is the only one accepted until it is seen in a chain the system trusts
        store.add(parsed.pin, for: host)
        objectWillChange.send()
        return store.pins(for: host).contains(parsed.pin)
    }
    func forgetPairing(host: String) { withPhoneLock { PinStore(self.prefs).clear(for: host); self.objectWillChange.send() } }

    /// Runs `action` after the unlock of the iPhone when the switch asks for it; a cancelled unlock does nothing and says so; a phone with no passcode is warned and asked to confirm.
    func withPhoneLock(_ action: @escaping () -> Void) {
        PhoneUnlock.ask(enabled: askPhoneLock, reason: tr("Confirme con el desbloqueo del móvil.")) { gate in
            switch gate {
            case .run: action()
            case .ask: self.message = self.tr("No se ha confirmado el desbloqueo: no se ha hecho nada.")
            case .confirm:
                // the dialog of the order that was just answered has to be gone before another one can show
                Task { try? await Task.sleep(nanoseconds: 500_000_000); self.withoutLock = PendingWithoutLock(action: action) }
            }
        }
    }

    /// The order that waits for a confirmation on a phone with no passcode, or nil.
    @Published var withoutLock: PendingWithoutLock?

    /// The machines whose move by hand or test fire was confirmed and unlocked; forgotten when the app goes to the background.
    func unlockHand(_ machineId: String) { withPhoneLock { self.handUnlocked.insert(machineId) } }
    func lockHand(_ machineId: String) { handUnlocked.remove(machineId) }
    func lockAllHands() { handUnlocked = []; withoutLock = nil }

    /// Asks the server whether it takes a jog or a test fire at all; when it cannot be asked, what is known stays and the server still refuses by itself.
    func readHandMotion() {
        Task {
            do { takeHandMotion(try await api.handMotionEnabled()) } catch let e as ApiError { if e.unauthorized { signOut() } } catch { }
        }
    }

    /// Switched off, no confirmation stays: the control has to be armed again.
    private func takeHandMotion(_ on: Bool) { handMotionOff = !on; if !on { handUnlocked = [] } }

    // ---- the hold-to-run button of a jog or a test fire: the person confirmed apart before the button is shown
    /// The finger is on the button: a hold is asked for, beaten twice in each window of the server while the finger stays (for the longest time the server allows at the most), and the order
    /// goes once with it. When the finger leaves, `holdUp` ends it and the hold is let go: the server stops a move it allowed that may still be going.
    func holdDown(_ machine: WorkMachine, route: String, body: @escaping (String) -> String) {
        if holdTask != nil || !canOrder { return }
        holding = machine.id
        holdTask = Task {
            var ticket: HoldTicket?
            do {
                let t = try await api.holdArm(machine.id)
                ticket = t
                let started = clock()
                let beats = Task {
                    while !Task.isCancelled && !HoldToRun.overdue(t, startedMs: started, nowMs: self.clock()) {
                        try? await Task.sleep(nanoseconds: UInt64(HoldToRun.beatEveryMs(t)) * 1_000_000)
                        if Task.isCancelled { break }
                        do { try await self.api.holdBeat(machine.id, hold: t.hold) } catch let e as ApiError {
                            if e.code == "hand_motion_off" { self.takeHandMotion(false) }
                            if !Task.isCancelled { self.message = self.text(e) }
                            break
                        } catch { break }
                    }
                    if HoldToRun.overdue(t, startedMs: started, nowMs: self.clock()) { self.message = self.tr("Se acabó el tiempo máximo del botón mantenido: suéltelo y vuelva a pulsarlo.") }
                }
                try await withTaskCancellationHandler {
                    // a refused order ends the beats too: nothing keeps a hold alive for an order that is not going
                    do { try await api.heldOrder(machine.id, route: route, body: body(t.hold)) } catch { beats.cancel(); throw error }
                    await beats.value
                } onCancel: { beats.cancel() }
            } catch let e as ApiError {
                // a request cut short because the finger left is not an order without an answer: the hold is let go just below
                if e.code == "hand_motion_off" { takeHandMotion(false) }
                if e.unauthorized { signOut() } else if !Task.isCancelled { message = orderText(e) }
            } catch { }
            if let t = ticket { try? await api.holdRelease(machine.id, hold: t.hold) }
            holding = nil
            holdTask = nil
        }
    }

    /// The finger left the hold-to-run button.
    func holdUp() { holdTask?.cancel() }
    /// Asks the server now instead of waiting for the next try (the waits grow while the server is away).
    func retryNow() { if phase == .signedIn { poll() } }
    func dismissStopNote(_ machineId: String) { stopNotes.removeAll { $0.machineId == machineId } }
    private func clock() -> Int64 { Int64(DispatchTime.now().uptimeNanoseconds / 1_000_000) }
    /// The app came to the screen or left it. A button that is held is let go the moment the app is not in front: the machine never goes on behind another screen.
    func setVisible(_ value: Bool) { visible = value; nowMs = clock(); if !value { holdUp() }; if !value { ticker?.cancel(); stopListening() }; if value && phase == .signedIn { poll() } }

    // ---- the pages
    func open(_ page: Page) {
        if page == self.page { return }
        stack.append(page)
        job = nil; head = nil; measure = nil; quality = nil; qualityLooked = false; spindle = nil; spindleLooked = false; dollarAllowed = nil; noHead = false
        refreshNow()
    }

    func tab(_ page: Page) { stack = page == .home ? [] : [page]; job = nil; head = nil; refreshNow() }

    func back() { if !stack.isEmpty { stack.removeLast(); job = nil; head = nil; measure = nil; quality = nil; qualityLooked = false; spindle = nil; spindleLooked = false; dollarAllowed = nil; noHead = false; refreshNow() } }

    // ---- the watch: the fleet every second and a half while the app is in sight
    private func poll() {
        poller?.cancel()
        ticker?.cancel()
        nowMs = clock()
        ticker = Task { [weak self] in
            while let self, self.phase == .signedIn, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self.nowMs = self.clock()
            }
        }
        if visible { listen() }
        poller = Task { [weak self] in
            while let self, self.phase == .signedIn, !Task.isCancelled {
                self.serverChanged = false
                if self.visible { await self.refresh() }
                let pace = self.visible ? LiveRules.paceMs(streamsUp: self.streamsUp.count, normalMs: self.linkPolicy.retryDelayMs(self.link.failures)) : 10_000
                var waited = 0
                repeat {
                    try? await Task.sleep(nanoseconds: UInt64(LiveRules.stepMs) * 1_000_000)
                    waited += LiveRules.stepMs
                } while !Task.isCancelled && !LiveRules.due(waitedMs: waited, paceMs: pace, changed: self.visible && self.serverChanged)
            }
        }
    }

    /// The live events of the server, only while the app is in sight: each one makes the next question come at once.
    private func listen() {
        let server = api
        if listening === server && !listeners.isEmpty { return }
        stopListening()
        listening = server
        let round = listenRound   // a stream that was stopped and ends late changes nothing of the next ones
        listeners = LiveKind.allCases.map { kind in
            Task { [weak self] in
                await keepListening({ onMessage in try await server.listen(kind, onMessage: onMessage) },
                                    tell: { signal in await self?.heard(signal, of: kind, round: round) },
                                    pause: { ms in _ = try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000) })
            }
        }
    }

    private func heard(_ signal: LiveSignal, of kind: LiveKind, round: Int) {
        if round != listenRound { return }
        switch signal {
        case .up: streamsUp.insert(kind)
        case .down: streamsUp.remove(kind)
        case .change: serverChanged = true
        }
    }

    private func stopListening() {
        listeners.forEach { $0.cancel() }
        listeners = []
        listening = nil
        streamsUp = []
        listenRound += 1
    }

    private func refreshNow() { if phase == .signedIn { Task { await refresh() } } }

    /// The plain words and the history of each printer of the list (at most 16), read only. A server that does not have the routes (an older one) gives nothing and is not asked again for the other printers;
    /// a server that did not answer keeps what was read before; any other refusal leaves that printer without words. A login that ended (401) is for the caller.
    private func readPrinterWords(_ list: [Printer]) async throws -> [String: PrinterWords] {
        var out: [String: PrinterWords] = [:]
        for p in list.prefix(16) {
            var absent = false
            let before = printerWords[p.key]
            var access: PrinterAccess?
            var history: PrinterHistory?
            do { access = try await api.printerAccess(p.id, lang: language) }
            catch let e as ApiError {
                if e.unauthorized { throw e }
                if accessMissing(status: e.status, code: e.code) { absent = true }
                if e.status == 0 { access = before?.access }
            }
            if !absent {
                do { history = try await api.printerHistory(p.id) }
                catch let e as ApiError {
                    if e.unauthorized { throw e }
                    if accessMissing(status: e.status, code: e.code) { absent = true }
                    if e.status == 0 { history = before?.history }
                }
            }
            if absent { return [:] }
            out[p.key] = PrinterWords(access: access, history: history)
        }
        return out
    }

    private func refresh() async {
        let asked = clock()
        do {
            let now = try await api.fleet()
            raise(now)
            fleet = now
            if !stopNotes.isEmpty { stopNotes = followStops(stopNotes, fleet: now, askedMs: asked, nowMs: clock()) }
            switch page {
            case .machine(let id):
                // every answer is kept only if the page is still this machine: a slow refresh of another one must not paint its data here
                let here = page
                if let active = now.machine(id)?.job { let j = try await api.job(active.id); if page == here { job = j } } else if job?.summary.machine != id { job = nil }
                if !noHead && !qualityLooked && !qualityBusy { let q = try? await api.lastInspection(id); if page == here { qualityLooked = true; quality = q } }
                if !spindleLooked {
                    var s: SpindleInfo? = nil
                    var d: Bool? = nil
                    do { s = try await api.spindle(id) } catch let e as ApiError where e.unauthorized { throw e } catch { s = nil }
                    do { d = try await api.allowDollar(id) } catch let e as ApiError where e.unauthorized { throw e } catch { d = nil }
                    if page == here { spindleLooked = true; spindle = s; dollarAllowed = d }
                }
                if !noHead {
                    do { let h = try await api.head(id); if page == here { head = h; headAtMs = clock(); headFailed = false } }
                    catch let e as ApiError {
                        if e.unauthorized { throw e }
                        if page == here { if e.code == "no_head" { noHead = true; head = nil } else { headFailed = true } }
                    } catch { if page == here { headFailed = true } }
                }
                let list = try await api.jobs(machine: id)
                if page == here { jobs = list }
            case .job(let id): job = try await api.job(id)
            case .jobs: jobs = try await api.jobs()
            case .notices: notices = try await readNotices()
            case .home:
                try await readRestart()
                // a server without plugins has none
                // only an answer that says there is nothing empties a list; after any other failure the known one stays, told as old
                var kept = false
                do { workMachines = try await api.workMachines() }
                catch let e as ApiError { if e.unauthorized { throw e } else if pluginListGone(status: e.status) { workMachines = [] } else { kept = true } }
                if workMachines.contains(where: { $0.plugin == "pnp" }) {
                    // a 501 means the nodes are switched off on the server
                    do { pnpNodes = try await api.pnpNodes() }
                    catch let e as ApiError { if e.unauthorized { throw e } else if pluginListGone(status: e.status) { pnpNodes = [] } else { kept = true } }
                } else { pnpNodes = [] }
                if !workMachines.isEmpty {
                    do { nodeVersions = try await api.nodeVersions() }
                    catch let e as ApiError { if e.unauthorized { throw e } else if pluginListGone(status: e.status) { nodeVersions = [] } else { kept = true } }
                } else { nodeVersions = [] }
                if !workMachines.isEmpty {
                    do { workJobs = try await api.workJobs() }
                    catch let e as ApiError { if e.unauthorized { throw e } else if pluginListGone(status: e.status) { workJobs = [] } else { kept = true } }
                }
                workStale = kept
                raiseWork()
                workChecks = try await readWorkChecks()
                do { printers = PrinterListing(.listed, printers: try await api.printers()) }
                catch let e as ApiError { if e.unauthorized { throw e } else { printers = printersAfterFailure(printers, status: e.status, code: e.code) } }
                printerWords = printers.view == .listed ? try await readPrinterWords(printers.printers) : [:]
            default: break
            }
            link = link.succeeded(nowMs: clock())
        } catch let e as ApiError {
            if e.unauthorized { vault.dropSession(); api.token = ""; forgetServerData(); phase = .signedOut; poller?.cancel(); stopListening() }
            else if let why = classifyFailure(status: e.status, code: e.code) { link = link.failed(why, nowMs: clock()) }
            else { link = link.succeeded(nowMs: clock()) }   // an answer of the server itself (a job that is gone) is a link that works
        } catch { link = link.failed(.unreachable, nowMs: clock()) }
    }

    /// Reads the restart that waits at most every half minute; with no answer the last known stays. A login that ended (401) is for the caller.
    private func readRestart() async throws {
        if !canAdmin { restartWaiting = nil; return }
        if let last = restartReadAt, clock() - last < 30_000 { return }
        restartReadAt = clock()
        do { restartWaiting = try await api.restartWaiting() }
        catch let e as ApiError { if e.unauthorized { throw e } else if e.status != 0 { restartWaiting = nil } }
    }

    /// Confirms the restart that was on the screen: sent once, never repeated by itself; what the server refuses is read again and shown again.
    func confirmRestart(_ shown: RestartWaiting) {
        if !canAdmin || !orders.take("updates restart", nowMs: clock()) { return }
        Task {
            var taken = false
            do {
                try await api.confirmRestart(shown)
                taken = true
                message = tr("Reinicio pedido. Compruebe en EH3D-STUDIO que se ha hecho: un trabajo en marcha lo impide.")
            } catch let e as ApiError {
                if e.unauthorized { signOut() }
                else { message = e.status == 0 && !e.neverSent ? tr("El servidor no respondió: el reinicio puede haberse pedido. Compruébelo en EH3D-STUDIO antes de repetirlo.") : text(e) }
            } catch { message = error.localizedDescription }
            orders.done("updates restart", taken: taken, nowMs: clock())
            restartReadAt = nil
            refreshNow()
        }
    }

    func acceptRenewedCertificate(_ shown: RenewedCertificate) {
        renewedCertificate = nil
        if trust.acceptRenewed(shown) { message = nil; refreshNow() }
    }

    func declineRenewedCertificate() { declinedCertificate = renewedCertificate; renewedCertificate = nil }

    /// Asks the view of the jobs not read yet; one that could not be read is asked again on the next look. A login that ended (401) is for the caller.
    private func readWorkChecks() async throws -> [String: WorkCheck] {
        var out: [String: WorkCheck] = [:]
        for job in workMachines.flatMap({ WorkChecks.wanted(workJobs, machineId: $0.id) }) {
            if let known = workChecks[job.id] { out[job.id] = known; continue }
            do { out[job.id] = try await api.workCheck(job.id) }
            catch let e as ApiError { if e.unauthorized { throw e } }
        }
        return out
    }

    /// A machine that stops, finishes or waits for the operator is told in a notice, once.
    private func raise(_ now: Fleet) {
        for n in fleetNotices(before: lastStates, now: now, beforeJobs: lastJobs) {
            notify(n.machineName, noticeBody(n.kind))
        }
        lastStates = fleetStates(now)
        lastJobs = fleetJobs(now)
    }

    /// The same for the jobs and the alarms of the machines of the plugins.
    private func raiseWork() {
        if workStale { return }
        for n in workNotices(before: lastWorkStates, jobs: workJobs, machines: workMachines) { notify(n.machineName, noticeBody(n.kind)) }
        lastWorkStates = workStates(jobs: workJobs, machines: workMachines)
    }

    private func noticeBody(_ kind: NoticeKind) -> String {
        switch kind {
        case .waiting: return tr("Espera al operario: confirme el paso en la máquina.")
        case .ended: return tr("El trabajo ha terminado o se ha detenido.")
        case .failed: return tr("El trabajo ha fallado.")
        case .alarm: return tr("La máquina está en alarma o en error: mírela.")
        }
    }

    private func notify(_ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = noticeDetails ? title : "EH3D"
        content.body = noticeDetails ? body : tr("Una máquina necesita atención.")
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    // ---- what the buttons do
    private func act(_ work: @escaping () async throws -> Void) {
        Task {
            do { try await work(); await refresh() }
            catch let e as ApiError { if e.unauthorized { signOut() } else { message = text(e) } } catch { message = error.localizedDescription }
        }
    }

    /// An order that sets a machine going: sent once, and one with no answer says that it may have arrived.
    private func order(_ key: String, onError: ((ApiError) -> String)? = nil, _ work: @escaping () async throws -> Void) {
        if !orders.take(key, nowMs: clock()) { return }
        Task {
            var taken = false
            do { try await work(); taken = true; await refresh() }
            catch let e as ApiError { if e.unauthorized { signOut() } else { message = onError?(e) ?? orderText(e); await refresh() } }
            catch { message = error.localizedDescription }
            orders.done(key, taken: taken, nowMs: clock())
        }
    }

    private func orderText(_ e: ApiError) -> String { mayHaveArrived(status: e.status, neverSent: e.neverSent) ? unanswered() : text(e) }

    private func unanswered() -> String { tr("El servidor no respondió: la orden puede haber llegado y la máquina puede estar moviéndose. Mire la máquina antes de repetirla.") }

    func delete(_ id: String) { act { try await self.api.delete(id); if case .job = self.page { self.back() } } }

    /// The emergency stop of one machine: its running job is cancelled, which stops the machine and switches the drivers off.
    /// The server ends whatever is active on the machine at once, without waiting for the line it is sending; a stop that did not get there shows its error.
    func emergencyStop(_ machineId: String) { stopping(machineId) { try await self.api.stopMachine(machineId) } }
    /// Stops every machine the server drives, working or not, with one request whose answer says how each one ended. With no answer (or a server from before that route) every machine
    /// the phone knows is asked one by one, and the screen says that nothing is confirmed.
    func emergencyStopAll() {
        let bench = fleet.machines.map { $0.id }
        let others = workMachines
        stopAll = nil
        stopAllFailed = false
        stopAllWaiting = true
        Task {
            do {
                let report = try await api.stopEverything()
                stopAll = report
                stopUnconfirmed.subtract(report.machines.filter { $0.outcome == "stopped" }.map { $0.id })
                stopUnconfirmed.formUnion(report.machines.filter { !$0.fine }.map { $0.id })
            }
            catch {
                for id in bench { emergencyStop(id) }
                for w in others { emergencyStopWork(w) }
                stopAllAskedEach = !bench.isEmpty || !others.isEmpty
                stopAllFailed = true
            }
            stopAllWaiting = false
            refreshNow()
        }
    }

    func dismissStopAll() { stopAll = nil; stopAllFailed = false }

    /// A stop: the note says what the server answered and follows the fleet; when it does not get there the person is told plainly that the machine was NOT stopped.
    private func stopping(_ machineId: String, _ work: @escaping () async throws -> StopAnswer) {
        let name = fleet.machine(machineId)?.name ?? machineId
        let slow = watchSlowStop(machineId, name)
        Task {
            do {
                var answer = StopAnswer(kind: .sent)
                try await withStopRetry { answer = try await work() }
                endSlowStop(slow, machineId, name)
                tellStop(machineId, name, answer)
                await refresh()
            } catch let e as ApiError {
                // A stop that did not get there is said plainly in every case, also when the session is the reason (the notice stays for the sign-in screen).
                // an answer that is not the server's (`bad_json`, another service on that address) did not stop anything either
                endSlowStop(slow, machineId, name)
                stopNotes.removeAll { $0.machineId == machineId }
                stopUnconfirmed.insert(machineId)
                if let line = stopFailureLine(name, status: e.status, unauthorized: e.unauthorized, code: e.code, { tr($0) }) { stopLost[machineId] = line }
                message = (e.unauthorized || e.status == 0 || e.status >= 500 || e.code == "bad_json") ? tr("La orden de parada NO ha llegado al servidor. Use la parada física de la máquina.") : text(e)
                if e.unauthorized {
                    // the session ended: the stop is kept for a short time and sent again after the next sign-in
                    pendingStops.removeAll { $0.machineId == machineId }
                    pendingStops.append(PendingStop(machineId: machineId, atMs: clock(), origin: origin))
                    signOut()
                }
            } catch {
                endSlowStop(slow, machineId, name)
                stopUnconfirmed.insert(machineId)
                stopLost[machineId] = stopFailureLine(name, status: 0, unauthorized: false, code: "", { tr($0) })
                message = tr("La orden de parada NO ha llegado al servidor. Use la parada física de la máquina.")
            }
        }
    }
    func pause(_ id: String) { order("pause \(id)") { try await self.api.pause(id) } }

    /// Goes on from a job that failed or was cancelled: the server made a new job from the request it kept (no file is asked for again), and it waits ready for a person to start it.
    func goOn(_ summary: JobSummary) {
        let key = "go-on \(summary.id)"
        if !orders.take(key, nowMs: clock()) { return }
        resumeRefused = nil
        Task {
            var taken = false
            defer { orders.done(key, taken: taken, nowMs: clock()) }
            do {
                let next = try await api.resumeFrom(summary.id)
                taken = true
                message = tr("Se creó un trabajo nuevo a partir de este. Queda retenido: inícielo en Studio o en el panel de la máquina.")
                await refresh()
                open(.job(next.summary.id))
            } catch let e as ApiError {
                if e.unauthorized {
                    signOut()
                } else if let reason = resumeRefusal(status: e.status, code: e.code, detail: e.detail) {
                    resumeRefused = (summary.id, reason)
                    message = trf("El servidor no continúa este trabajo por sí solo: %s. Deje la máquina en condiciones, prepare de nuevo el trabajo e indique por dónde empezar.", reason)
                } else {
                    message = orderText(e)
                }
            } catch { message = error.localizedDescription }
        }
    }

    // ---- preparing a job
    /// True when the text of the program that `id` ran is still known, so it can go on from its line without choosing the file again.
    func knowsProgram(_ id: String) -> Bool { gcodeSources[id] != nil }

    /// Opens the page that prepares a job on a machine, with the first work its connection takes.
    func openPrepare(_ machineId: String) {
        previewing?.cancel()
        open(.prepare(machineId))
        prepare = PrepareUi(work: Prepare.works(fleet.machine(machineId)?.connection ?? "").first ?? .drill)
        loadDrillFormat()
    }

    /// Goes on with a G-code job that failed or was stopped: the same program from the line it says (the text is asked for again when this session does not have it).
    func openResume(_ summary: JobSummary) {
        let source = gcodeSources[summary.id]
        let text = source?.text ?? ""
        previewing?.cancel()
        open(.prepare(summary.machine))
        prepare = PrepareUi(work: .gcode, gcodeName: source?.name ?? "", gcode: text, skip: Prepare.resumeSkip(line: summary.line, total: text.isEmpty ? summary.line : Prepare.lineCount(text)))
        if !text.isEmpty { previewGcode(summary.machine) }
    }

    // ---- the settings of single objects of a laser job (an operator; the server only checks the changes: nothing is applied to a job or sent to a machine)
    /// A text of the page of the objects in the language of the app, with its `{holes}` filled.
    func lo(_ key: String, _ vars: [String: Any] = [:]) -> String { LaserObjectsTexts.text(key, language: language, vars: vars) }

    /// The sentence of a rule of the contract of the objects in the language of the app.
    func loWhy(_ code: String) -> String { LaserObjectsTexts.codeText(code, language: language) }

    /// The line that says what the rules refuse: the sentence of the rule and the object.
    func loBad(_ refusal: Refusal) -> String { lo("lo_preview_bad", ["why": loWhy(refusal.code), "id": refusal.objectId]) }

    /// Opens the page of the objects of a laser machine with the example job and nothing chosen.
    func openLaserObjects(_ machineId: String) {
        if !canOperate { return }
        open(.laserObjects(machineId))
        laserObjects = LaserObjectsState(machine: machineId)
    }

    /// The job as the person types or pastes it: what was listed and checked before is not of this text any more.
    func setObjectsDrawing(_ text: String) {
        laserObjects.drawingText = text; laserObjects.loaded = nil; laserObjects.edits = [:]; laserObjects.checked = nil; laserObjects.problem = ""
    }

    func useObjectsExample() { setObjectsDrawing(LaserObjects.exampleDrawing) }

    /// Asks the server for the objects of the job that is typed. A text that is not a job is said at once and nothing is sent.
    func listLaserObjects() {
        let ui = laserObjects
        if ui.busy || !canOperate { return }
        let parsed = LaserObjects.parseDrawing(ui.drawingText)
        guard let drawing = parsed.value else {
            laserObjects.loaded = nil; laserObjects.checked = nil; laserObjects.problem = lo(parsed.reason == "syntax" ? "lo_bad_json" : "lo_bad_shape")
            return
        }
        laserObjects.busy = true; laserObjects.checked = nil; laserObjects.problem = ""
        let body = LaserObjects.listBody(drawing)
        Task {
            do {
                let list = try await api.laserObjects(ui.machine, body: body)
                // a list that comes back after the text was changed (or the page was left) is of another job: thrown away
                if laserObjects.drawingText == ui.drawingText && laserObjects.machine == ui.machine {
                    objectsLoads += 1
                    laserObjects.loaded = LoadedObjects(drawing: drawing, list: list, token: objectsLoads)
                    laserObjects.edits = [:]; laserObjects.excess = "reject"; laserObjects.maxText = ""
                    laserObjects.problem = list.objects.isEmpty ? lo("lo_no_objects") : ""
                }
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else { laserObjects.loaded = nil; laserObjects.problem = objectsProblem(e) }
            } catch { laserObjects.loaded = nil; laserObjects.problem = error.localizedDescription }
            laserObjects.busy = false
        }
    }

    /// What a person typed for one key of one object; the answer of an earlier check is not of this any more.
    func editObject(_ id: String, _ key: String, _ value: String) {
        var e = laserObjects.edits[id] ?? ObjectEdit()
        switch key {
        case "power": e.power = value
        case "speed": e.speed = value
        case "passes": e.passes = value
        case "mode": e.mode = value
        case "layer": e.layer = value
        default: return
        }
        laserObjects.edits[id] = e; laserObjects.checked = nil
    }

    func setObjectsExcess(_ word: String) { laserObjects.excess = word; laserObjects.checked = nil }
    func setObjectsMax(_ text: String) { laserObjects.maxText = String(text.filter { $0.isASCII && $0.isNumber }.prefix(5)); laserObjects.checked = nil }

    /// Sends the changes to the server to be checked, only when the rules here find nothing wrong. A POST that got an answer is never sent again.
    func checkLaserObjects() {
        let ui = laserObjects
        guard let loaded = ui.loaded, let preview = ui.preview, ui.canCheck, canOrder else { return }
        let onExcess = LaserObjects.allowedExcess(loaded.list.limits, ui.excess)
        let body = LaserObjects.checkBody(loaded.drawing, loaded.list, preview, onExcess, ui.maxText)
        laserObjects.busy = true; laserObjects.problem = ""
        Task {
            do {
                let checked = try await api.checkLaserObjects(ui.machine, body: body)
                // an answer for changes that were edited meanwhile is not shown
                let now = laserObjects
                if now.loaded?.token == loaded.token && now.edits == ui.edits && now.excess == ui.excess && now.maxText == ui.maxText { laserObjects.checked = checked }
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else { laserObjects.checked = nil; laserObjects.problem = objectsProblem(e) }
            } catch { laserObjects.checked = nil; laserObjects.problem = error.localizedDescription }
            laserObjects.busy = false
        }
    }

    /// The sentence of a refusal of the routes of the objects: the rule that failed and the object when the server says them, else the usual sentence of the error.
    private func objectsProblem(_ e: ApiError) -> String {
        if let refusal = LaserObjects.refusalOf(code: e.code, detail: e.detail) { return loBad(refusal) }
        return text(e)
    }

    func setWork(_ work: Work) { prepare.work = work }
    func setSkip(_ machineId: String, _ skip: Int) { prepare.skip = max(skip, 0); if !prepare.gcode.isEmpty { previewGcode(machineId) } }
    func setRestoreOutputs(_ value: Bool) { prepare.restoreOutputs = value }

    func toggleToolOff(_ machineId: String, _ side: Side, _ tool: Int) {
        var st = prepare.side(side)
        st.off = Prepare.toggleOff(st.off, tool: tool)
        if st.off.contains(tool) && st.startAt == tool { st.startAt = nil }
        st.trimmed = nil; st.error = ""
        prepare.set(side, st)
        trimPlan(machineId, side)
    }

    func toggleStartAt(_ machineId: String, _ side: Side, _ tool: Int) {
        var st = prepare.side(side)
        st.startAt = Prepare.toggleStartAt(current: st.startAt, tool: tool, off: st.off)
        st.trimmed = nil; st.error = ""
        prepare.set(side, st)
        trimPlan(machineId, side)
    }

    /// Asks the server for the plan without the tools left out, so that what is read before sending is what will be done.
    private func trimPlan(_ machineId: String, _ side: Side) {
        let st = prepare.side(side)
        guard let view = st.view else { return }
        let order = Prepare.toolOrder(view)
        let skipped = Prepare.skipTools(order: order, off: st.off, startAt: st.startAt)
        if skipped.isEmpty || Prepare.nothingLeft(order: order, skipped: skipped) { return }
        let format = drillFormat
        let body = Prepare.fileBody(side: side, name: Prepare.jobName(st.fileName), text: st.text, tableText: st.tableText, skipTools: skipped, drillFormat: format)
        Task {
            // an answer for a choice that has changed meanwhile is thrown away
            // a function declared inside the task does not take its actor by itself
            @MainActor func stillAsked() -> Bool {
                let now = prepare.side(side)
                return format == drillFormat && Prepare.samePlanInput(st, now) && Prepare.skipTools(order: order, off: now.off, startAt: now.startAt) == skipped
            }
            do {
                let planned = try await api.preview(machineId, body: body)
                if !stillAsked() { return }
                var now = prepare.side(side)
                now.trimmed = planned; now.error = ""; prepare.set(side, now)
            } catch let e as ApiError {
                if e.unauthorized { signOut() }
                if !stillAsked() { return }
                var now = prepare.side(side)
                now.trimmed = nil; now.error = prepareError(e); prepare.set(side, now)
            } catch {
                if !stillAsked() { return }
                var now = prepare.side(side)
                now.trimmed = nil; now.error = error.localizedDescription; prepare.set(side, now)
            }
        }
    }

    private func read(_ url: URL) throws -> (name: String, text: String) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        if data.count > Prepare.maxFileBytes { throw ApiError(status: 0, code: "too_big", detail: "too_big") }
        return (url.lastPathComponent, String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n"))
    }

    /// The file of drilling (`.NCD`) or routing (`.PLT`): it is read, sent to the server to plan (nothing is created) and the tools it uses come back with their count.
    func pickFile(_ machineId: String, _ side: Side, _ url: URL) {
        Task {
            prepare.loading = true; defer { prepare.loading = false }
            do {
                let picked = try read(url)
                let old = prepare.side(side)
                prepare.set(side, SideState(fileName: picked.name, text: picked.text, tableName: old.tableName, tableText: old.tableText))
                await planSide(machineId, side)
            } catch let e as ApiError { var st = prepare.side(side); st.error = prepareError(e); prepare.set(side, st) }
            catch { var st = prepare.side(side); st.error = tr("No se pudo leer el archivo."); prepare.set(side, st) }
        }
    }

    /// The tool table of a side (`.DTD` or `.RTD`), optional.
    func pickTable(_ machineId: String, _ side: Side, _ url: URL) {
        Task {
            prepare.loading = true; defer { prepare.loading = false }
            do {
                let picked = try read(url)
                var st = prepare.side(side)
                st.tableName = picked.name; st.tableText = picked.text
                prepare.set(side, st)
                if st.hasFile { await planSide(machineId, side) }
            } catch let e as ApiError { var st = prepare.side(side); st.error = prepareError(e); prepare.set(side, st) }
            catch { var st = prepare.side(side); st.error = tr("No se pudo leer el archivo."); prepare.set(side, st) }
        }
    }

    /// The kept format, read when the page of a job opens.
    private func loadDrillFormat() {
        let kept = prefs.get("drill_format") ?? ""
        drillFormat = Prepare.drillFormats.contains(kept) ? kept : ""
    }

    /// Chooses the format, remembers it and plans the drilling file again with it.
    func chooseDrillFormat(_ machineId: String, _ chosen: String) {
        let next = Prepare.drillFormats.contains(chosen) ? chosen : ""
        if next == drillFormat { return }
        drillFormat = next
        prefs.put("drill_format", next)
        var st = prepare.side(.drill)
        if !st.hasFile { return }
        // the plan on screen was read with another format: Start stays off until the new one arrives
        st.view = nil; st.error = ""; prepare.set(.drill, st)
        Task {
            prepare.loading = true; defer { prepare.loading = false }
            await planSide(machineId, .drill)
        }
    }

    private func planSide(_ machineId: String, _ side: Side) async {
        let st = prepare.side(side)
        let format = drillFormat
        do {
            let view = try await api.preview(machineId, body: Prepare.fileBody(side: side, name: Prepare.jobName(st.fileName), text: st.text, tableText: st.tableText, skipTools: [], drillFormat: format))
            var now = prepare.side(side)
            if format != drillFormat || !Prepare.samePlanInput(st, now) { return }
            now.view = view; now.trimmed = nil; now.error = ""; prepare.set(side, now)
            trimPlan(machineId, side)
        } catch let e as ApiError {
            if e.unauthorized { signOut() }
            var now = prepare.side(side)
            if format != drillFormat || !Prepare.samePlanInput(st, now) { return }
            now.view = nil; now.error = prepareError(e); prepare.set(side, now)
        } catch { var now = prepare.side(side); if !Prepare.samePlanInput(st, now) { return }; now.view = nil; now.error = error.localizedDescription; prepare.set(side, now) }
    }

    /// A program file of the phone for a CNC or laser machine: the server checks it and keeps it held. Nothing here or on any phone starts it.
    func sendMachineFile(_ machineId: String, _ url: URL) {
        Task {
            do {
                let picked = try read(url)
                if !isTextProgram(picked.text) { message = tr("El archivo no es un programa de texto (G-code)."); return }
                try await api.sendPhoneFile(machine: machineId, name: picked.name, text: picked.text)
                message = tr("El archivo está retenido en la cola. Solo se puede iniciar en Studio o en el panel de la máquina.")
                await refresh()
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else { message = sendError(e); await refresh() }
            } catch { message = tr("No se pudo leer el archivo.") }
        }
    }

    /// The G-code program: its text is read and planned from the line `prepare.skip`.
    func sendPrintFile(_ machineId: String, _ url: URL) {
        Task {
            do {
                let picked = try read(url)
                if !isTextProgram(picked.text) { message = tr("El archivo no es un programa de texto (G-code)."); return }
                try await api.createHeldPrint(machine: machineId, name: picked.name, text: picked.text)
                message = tr("El archivo está retenido en la cola. Solo se puede iniciar en Studio o en el panel de la máquina.")
                await refresh()
            } catch let e as ApiError {
                if e.unauthorized { signOut() } else { message = sendError(e); await refresh() }
            } catch { message = tr("No se pudo leer el archivo.") }
        }
    }

    func pickProgram(_ machineId: String, _ url: URL) {
        Task {
            prepare.loading = true; defer { prepare.loading = false }
            do {
                let picked = try read(url)
                prepare.skip = Prepare.lineAfterPick(before: prepare.gcode, line: prepare.skip)
                if !prepare.gcode.isEmpty { prepare.restoreOutputs = false }
                prepare.gcodeName = picked.name; prepare.gcode = picked.text; prepare.gcodeView = nil; prepare.gcodeError = ""
                previewGcode(machineId)
            } catch let e as ApiError { prepare.gcodeError = prepareError(e) }
            catch { prepare.gcodeError = tr("No se pudo leer el archivo.") }
        }
    }

    private func previewGcode(_ machineId: String) {
        previewing?.cancel()
        // the plan on screen is of what was there before: Start stays off until the new one arrives
        prepare.gcodeView = nil; prepare.gcodeError = ""
        let p = prepare
        previewing = Task {
            do {
                let view = try await api.preview(machineId, body: Prepare.gcodeBody(name: Prepare.jobName(p.gcodeName), gcode: p.gcode, skip: p.skip, restoreOutputs: p.restoreOutputs))
                if Task.isCancelled { return }
                prepare.gcodeView = view; prepare.gcodeError = ""
            } catch let e as ApiError {
                if Task.isCancelled { return }
                if e.unauthorized { signOut() }
                prepare.gcodeView = nil; prepare.gcodeError = prepareError(e)
            } catch {}
        }
    }

    /// Creates the job (or the two of a drilling and routing pair) with the tools switched off and the tool to start at, and leaves it held. A phone never starts a job, answers its question or resumes it (the server refuses it): that is done in Studio or on the panel of the machine.
    func sendPrepared(_ machineId: String) {
        let p = prepare
        if p.busy { return }
        prepare.busy = true
        Task {
            defer { prepare.busy = false }
            var made = 0
            do {
                if p.work == .gcode {
                    let job = try await api.createJob(machineId, body: Prepare.gcodeBody(name: Prepare.jobName(p.gcodeName), gcode: p.gcode, skip: p.skip, restoreOutputs: p.restoreOutputs))
                    gcodeSources[job.summary.id] = (p.gcodeName, p.gcode)
                    made += 1
                } else {
                    let sides: [Side] = p.work == .drill ? [.drill] : p.work == .route ? [.route] : [.drill, .route]
                    for side in sides {
                        let st = p.side(side)
                        let skipTools = Prepare.skipTools(order: st.view.map { Prepare.toolOrder($0) } ?? [], off: st.off, startAt: st.startAt)
                        _ = try await api.createJob(machineId, body: Prepare.fileBody(side: side, name: Prepare.jobName(st.fileName), text: st.text, tableText: st.tableText, skipTools: skipTools, drillFormat: drillFormat))
                        made += 1
                    }
                }
                message = made > 1 ? tr("Los dos trabajos están retenidos en la cola. Solo se pueden iniciar en Studio o en el panel de la máquina.") : tr("El trabajo está retenido en la cola. Solo se puede iniciar en Studio o en el panel de la máquina.")
                if case .prepare = page { back() }
                await refresh()
            } catch let e as ApiError {
                if e.unauthorized { signOut() }
                else { message = sendError(e) + (made > 0 ? " " + tr("Lo que ya se creó queda listo en la pestaña Trabajos.") : ""); await refresh() }
            } catch { message = error.localizedDescription }
        }
    }

    /// A request that makes a job and got no answer may have made it: said as that, so the queue is looked at before it is repeated.
    private func sendError(_ e: ApiError) -> String {
        mayHaveArrived(status: e.status, neverSent: e.neverSent) ? tr("El servidor no respondió: el trabajo puede haberse creado. Mire la lista de trabajos antes de repetirlo.") : prepareError(e)
    }

    private func prepareError(_ e: ApiError) -> String {
        switch e.code {
        case "too_big": return tr("El archivo es demasiado grande.")
        case "bad_ncd": return Prepare.needsDrillFormat(code: e.code, detail: e.detail) ? tr("El archivo de taladrado no declara cómo están escritos sus números, o el formato elegido no le sirve, y la escala no se adivina. Elija el formato: mils (milésimas de pulgada enteras), inch-2.4-tz, inch-2.4-lz, metric-3.3-tz o metric-3.3-lz (tz: se omiten los ceros de delante; lz: se omiten los ceros del final).") : tr("El archivo de taladrado no se entiende.")
        case "unknown_tool": return trf("Una herramienta del archivo no está en la tabla de herramientas de la máquina: %s", e.detail)
        case "bad_tool": return trf("Herramienta no válida: %s", e.detail)
        case "out_of_table": return tr("Un agujero o un punto queda fuera del recorrido de la máquina.")
        case "wrong_machine": return tr("Esta máquina no admite esa clase de trabajo.")
        default: return text(e)
        }
    }

    func measureTable(_ machineId: String) { let here = page; act { let found = try await self.api.measure(machineId); if self.page == here { self.measure = found } } }
    func streamURL(_ machineId: String) -> URL? { api.streamURL(machineId) }
    /// The camera address with a ticket in it, asked just before the stream is opened.
    func ticketURL(_ url: URL) async -> URL? { try? await api.withTicket(url) }

    /// The ring of LEDs around the camera of the drill head: off (0) or on at a level.
    func setLight(_ machineId: String, level: Int) { act { _ = try await self.api.setLight(machineId, level: level) } }

    /// The quality check of the work through the camera: the verdict comes back and stays on screen until the next one.
    func inspect(_ machineId: String, light: Int, holeMm: Double) {
        if qualityBusy { return }
        qualityBusy = true
        Task {
            let here = page
            do { let found = try await api.inspect(machineId, light: light, holeMm: holeMm); if page == here { quality = found }; await refresh() }
            catch let e as ApiError {
                // the verdict of an earlier check is not the one of what is in front of the camera now
                if page == here { quality = nil; qualityLooked = true }
                if e.unauthorized { signOut() } else { message = text(e) }
            } catch {
                if page == here { quality = nil; qualityLooked = true }
                message = error.localizedDescription
            }
            qualityBusy = false
        }
    }

    func inspectPreset(_ machineId: String, index: Int) { act { try await self.api.inspectPreset(machineId, index: index) } }
    func inspectCalibrate(_ machineId: String) { act { try await self.api.inspectCalibrate(machineId); self.quality = nil; self.qualityLooked = true } }

    /// Chooses the spindle of the machine (`original`, `vfd` or empty for none) and/or what the server does with a job that asks for more (`reject` or `warn`).
    func setSpindle(_ machineId: String, spindle: String?, guardMode: String?) {
        let here = page
        withPhoneLock { self.act { let found = try await self.api.setSpindle(machineId, spindle: spindle, guardMode: guardMode); if self.page == here { self.spindle = found } } }
    }

    func choose(language code: String) { translator.select(code); language = translator.language; prefs.put("language", code) }
    func choose(theme chosen: ThemeId) { Forge.theme = chosen; theme = chosen; prefs.put("theme", chosen.rawValue) }

    func requestNotices() {
        // without a delegate the iPhone shows nothing of the notices of an app that is on screen; a build with the push service has its own (Push.swift)
        #if !(canImport(FirebaseCore) && canImport(FirebaseMessaging) && canImport(UIKit))
        UNUserNotificationCenter.current().delegate = ForegroundNotices.shared
        #endif
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// A refusal of a change of the settings: the sentence of the code in the language of the app, then the detail of the server, which names the key.
    private func policyText(_ e: ApiError) -> String {
        let joined = [ServerErrors.text(e.code, language: language), e.detail == e.code ? nil : e.detail].compactMap { $0 }.joined(separator: " ")
        return joined.isEmpty ? e.code : joined
    }

    private func text(_ e: ApiError) -> String {
        if e.status == 0 && trust.takeUnpaired() { return tr("Empareje este servidor con el código QR de Studio: su certificado es de una autoridad propia y este teléfono aún no lo conoce.") }
        if e.status == 0 && trust.takeMismatch() { return tr("El certificado del servidor no es el que se guardó la primera vez: no se conecta.") }
        if e.status == 0 { return tr("No se alcanza el servidor. Compruebe la dirección y que el teléfono está en la misma red.") }
        if e.code == "totp_required" { return tr("Introduzca el código de su aplicación de autenticación.") }
        if e.code == "totp_invalid" { return tr("Ese código no es correcto.") }
        if e.code == "totp_used" { return tr("Ese código ya se usó: espere al siguiente.") }
        if e.code == "bad_credentials" || e.code == "invalid_credentials" || e.status == 401 { return tr("Usuario o contraseña incorrectos.") }
        if e.code == "bad_setup" { return tr("El código de alta no es correcto.") }
        if e.code == "weak_password" { return tr("La contraseña debe tener de 8 a 128 caracteres.") }
        if e.code == "bad_name" { return tr("El nombre no es válido: letras, dígitos, punto, guion bajo y guion, hasta 32 caracteres.") }
        if e.code == "bad_json" { return tr("El servidor no respondió con JSON: compruebe que la dirección es la de EH3D-SERVER.") }
        if e.code == "throttled" { return tr("Demasiados intentos: espere un momento.") }
        if e.code == "machine_busy" { return tr("La máquina ya está trabajando.") }
        if e.code == "no_head" { return tr("Esta máquina no tiene nodo de cabezal.") }
        if e.code == "no_light" { return tr("Este nodo no tiene aro de luz.") }
        if e.code == "no_inspection" { return tr("Verifica primero un agujero: la escala sale de su ancho.") }
        if e.code == "no_hole" { return tr("La última verificación no encontró ningún agujero con el que medir la escala.") }
        if e.code == "outside_course" { return tr("Los pasos exactos del plan sacan un eje de su recorrido. Mueva el trabajo en la mesa, o ponga dry_run = warn en el ajuste de la máquina si sabe lo que hace.") }
        if e.code == "spindle_limit" { return tr("El trabajo pide más de lo que da el husillo de la máquina.") }
        if e.code == "bad_spindle" { return tr("Husillo o límites no válidos.") }
        if e.code == "not_pausable" { return tr("Este trabajo no se puede pausar. Deténgalo con Cancelar.") }
        if e.code == "not_in_state" { return tr("El trabajo ya no está en un estado que permita eso.") }
        if e.code == "not_stopped" { return tr("Solo se puede seguir desde un trabajo cancelado o fallido.") }
        if e.code == "no_work" { return tr("No queda nada por hacer: todas las herramientas están desactivadas o el trabajo ya está hecho.") }
        if e.code == "head_unreachable" { return tr("El nodo del cabezal no responde.") }
        if e.code == "bad_policy" || e.code == "weak_confirm_required" || e.code == "forbidden_scope" { return policyText(e) }
        if let words = refusalText(e.code) { return keepsDetail(e.code) ? withDetail(words, code: e.code, detail: e.detail) : words }
        if let words = ServerErrors.text(e.code, language: language) { return keepsDetail(e.code) ? withDetail(words, code: e.code, detail: e.detail) : words }
        if e.status == 403 { return tr("Su usuario solo puede ver: no puede hacer esto.") }
        return trf("El servidor respondió: %s", e.detail.isEmpty ? e.code : e.detail)
    }
}
