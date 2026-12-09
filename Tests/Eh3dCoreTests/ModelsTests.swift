// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/ModelsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// What the server says (docs/API.md of EH3D-SERVER), read into the data the screens show: the same checks as the Android app.
final class ModelsTests: XCTestCase {
    func testTheAddressOfTheCameraCarriesATicketAndNeverTheToken() {
        let url = URL(string: "http://h:18200/api/v1/machines/m/head/stream")!
        XCTAssertEqual(Eh3dApi.ticketURL(url, ticket: "t_ab").absoluteString, "http://h:18200/api/v1/machines/m/head/stream?ticket=t_ab")
        XCTAssertFalse(Eh3dApi(origin: "http://h:18200", token: "secret").streamURL("m")!.absoluteString.contains("secret"))
    }

    private let fleetText = """
    {"stations":[{"id":"bench","machines":["bungard","spare"]}],
     "machines":[
      {"id":"bungard","name":"Bungard CCD","model":"ccd-mtc","station":"bench","connection":"node","state":"waiting","ready":2,
       "job":{"id":"j7","name":"board 1","kind":"drill","state":"waiting_operator","by":"ana","items_done":17,"items_total":34,"holes_done":8,"holes_total":16,"percent":50,
              "pause":{"kind":"tool_change","tool":2},"estimate_s":120.0}},
      {"id":"spare","name":"Spare","model":"","station":"bench","connection":"demo","state":"idle","ready":0,"job":null}],
     "summary":{"machines":2,"idle":1,"busy":0,"waiting":1,"stations":1}}
    """

    func testTheFleetIsReadWithItsJobsAndThePauseOfAJob() throws {
        let fleet = try parseFleet(fleetText)
        XCTAssertEqual(fleet.machines.count, 2)
        XCTAssertEqual([fleet.idle, fleet.busy, fleet.waiting], [1, 0, 1])
        let m = try XCTUnwrap(fleet.machine("bungard"))
        XCTAssertEqual(m.state, "waiting")
        XCTAssertEqual(m.ready, 2)
        let job = try XCTUnwrap(m.job)
        XCTAssertEqual(job.percent, 50)
        XCTAssertEqual(job.pause, Pause(kind: "tool_change", tool: 2))
        XCTAssertEqual(job.remainingS, 60, accuracy: 1e-9)
        XCTAssertNil(fleet.machine("spare")?.job)
        XCTAssertNil(fleet.machine("nobody"))
    }

    func testAnEmptyOrOddFleetDoesNotBreakTheScreens() throws {
        XCTAssertTrue(try parseFleet(#"{"machines":[]}"#).machines.isEmpty)
        let odd = try parseFleet(#"{"machines":[{"id":"a"}]}"#)
        XCTAssertEqual(odd.machines.first?.state, "idle")
        XCTAssertEqual(odd.idle, 1)
        XCTAssertThrowsError(try parseFleet("not json"))
    }

    func testTheJobWithItsViewIsRead() throws {
        let job = try parseJob("""
        {"id":"j7","machine":"bungard","name":"board 1","kind":"drill","state":"running","by":"ana","items_total":34,"items_done":14,"holes_total":3,"holes_done":1,"message":"","pause":null,"estimate_s":28.8,
         "view":{"kind":"drill","name":"board 1","tools":[{"number":1,"spindle_rpm":24000,"count":3,"feed_mm_min":1000,"depth_mm":null,"iterations":null}],
                 "holes":[{"tool":1,"x_mm":10.0,"y_mm":10.0},{"tool":1,"x_mm":20.0,"y_mm":10.0},{"tool":1,"x_mm":30.0,"y_mm":20.0}],"paths":[],
                 "bounds_mm":[10.0,10.0,30.0,20.0],"items":34,"hole_ends":[14,17,24],"estimate_s":28.8,"travel_mm":10.0}}
        """)
        XCTAssertEqual(job.summary.state, "running")
        XCTAssertEqual(job.summary.percent, 41)
        XCTAssertEqual(job.view.holes.count, 3)
        XCTAssertEqual(job.view.tools.first?.spindleRpm, 24000)
        XCTAssertNil(job.view.tools.first?.depthMm)
        XCTAssertEqual(job.view.holeEnds, [14, 17, 24])
        XCTAssertEqual(job.view.bounds?[2], 30.0)
        XCTAssertTrue(JobStates.active(job.summary.state))
        XCTAssertFalse(JobStates.finished(job.summary.state))
    }

    func testARoutingJobKeepsItsPathsInMillimetres() throws {
        let job = try parseJob(#"{"id":"r","machine":"m","name":"","kind":"route","state":"ready","by":"x","items_total":4,"items_done":0,"estimate_s":3,"view":{"kind":"route","name":"","tools":[],"holes":[],"paths":[{"pen":1,"points_mm":[[10,10],[40,10],[40,30]]}],"bounds_mm":[10,10,40,30],"items":4,"hole_ends":[],"estimate_s":3,"travel_mm":50}}"#)
        XCTAssertEqual(job.view.paths.first?.points, [Spot(x: 10, y: 10), Spot(x: 40, y: 10), Spot(x: 40, y: 30)])
        XCTAssertEqual(job.summary.state, "ready")
    }

    func testTheJobsOfTheListHaveNoView() throws {
        let list = try parseJobs(#"[{"id":"a","machine":"m","name":"n","kind":"drill","state":"done","by":"x","items_total":10,"items_done":10,"holes_total":5,"holes_done":5,"message":"","estimate_s":1.0}]"#)
        XCTAssertEqual(list.first?.percent, 100)
        XCTAssertTrue(JobStates.finished(list[0].state))
    }

    func testTheQualityCheckIsReadWithItsHolesAndFindings() throws {
        let good = try parseQuality(#"{"verdict":"ok","holes":[{"index":0,"ok":true},{"index":1,"ok":true}],"milling":{"width_mm":0.21,"samples":120,"ok":true},"findings":[]}"#)
        XCTAssertEqual(good.verdict, "ok")
        XCTAssertEqual(good.holesTotal, 2)
        XCTAssertEqual(good.holesOk, 2)
        XCTAssertEqual(good.channelMm ?? 0, 0.21, accuracy: 1e-9)
        let bad = try parseQuality(#"{"verdict":"not_ok","holes":[{"ok":true},{"ok":false},{"ok":false}],"milling":null,"findings":[{"code":"hole_missing","hole":1,"fails":true},{"code":"hole_out_of_view","hole":2,"fails":false},{"code":"mill_pinched","hole":null,"fails":true}]}"#)
        XCTAssertEqual(bad.holesOk, 1)
        XCTAssertNil(bad.channelMm)
        XCTAssertEqual(bad.findings.count, 3)
        XCTAssertEqual(bad.findings[0], Finding(code: "hole_missing", hole: 1, fails: true))
        XCTAssertFalse(bad.findings[1].fails)
        XCTAssertNil(bad.findings[2].hole)
        // the width of the channels counts only when channels were seen, and a verdict that is not one is unknown, not a pass
        XCTAssertNil(try parseQuality(#"{"verdict":"ok","milling":{"samples":0,"width_mm":0.5}}"#).channelMm)
        XCTAssertEqual(try parseQuality(#"{"holes":[]}"#).verdict, "unknown")
    }

    func testTheRingOfLedsIsReadAndAnOlderNodeWithoutOneIsNotBroken() throws {
        let ring = try parseRingLight(#"{"light":true,"on":true,"level":60,"max_level":80,"tone":"white"}"#)
        XCTAssertTrue(ring.on)
        XCTAssertEqual(ring.level, 60)
        XCTAssertEqual(ring.maxLevel, 80)
        let old = try parseHead(#"{"node":"head-1","camera":true,"camera_model":"ov5640","laser":false,"rpm_sensor":false,"rpm":0,"temp_c":null,"heat":"ok","protect_open":false,"uptime_s":5}"#)
        XCTAssertFalse(old.light)
        XCTAssertFalse(old.lightOn)
        XCTAssertEqual(old.lightLevel, 0)
        let withRing = try parseHead(#"{"node":"head-1","camera":true,"light":true,"light_on":true,"light_level":55,"protect_open":false}"#)
        XCTAssertTrue(withRing.light && withRing.lightOn)
        XCTAssertEqual(withRing.lightLevel, 55)
    }

    func testTheSensorsOfTheHeadAreReadAndAnOlderNodeLeavesThemEmpty() throws {
        let head = try parseHead(#"{"node":"aux","version":"0.0.5","camera":true,"laser":true,"rpm_sensor":true,"rpm":23890,"temp_c":41.5,"heat":"ok","protect_open":false,"uptime_s":99,"laser_last_mm":12.345,"laser_last_status":"signal_low","laser_age_ms":2500,"laser_cal_offset_mm":-1.5,"temp_roms":"28aa000000000001,28aa000000000002","temp_guess":true,"rpm_quality":"noisy","rpm_rejected":7}"#)
        XCTAssertEqual(head.version, "0.0.5")
        XCTAssertEqual(head.laserLastMm, 12.345)
        XCTAssertEqual(head.laserStatus, "signal_low")
        XCTAssertEqual(head.laserAgeMs, 2500)
        XCTAssertEqual(head.laserOffsetMm, -1.5)
        XCTAssertEqual(head.tempSensors, 2)
        XCTAssertTrue(head.tempGuess)
        XCTAssertEqual(head.rpmQuality, "noisy")
        XCTAssertEqual(head.rpmRejected, 7)
        XCTAssertEqual(laserStatusPhrase(head.laserStatus), "Láser: señal débil")
        XCTAssertEqual(rpmQualityPhrase(head.rpmQuality), "Señal de rpm con ruido")
        let old = try parseHead(#"{"node":"aux","camera":true,"laser":true,"rpm_sensor":true,"rpm":0,"temp_c":null,"heat":"ok","protect_open":false,"uptime_s":5}"#)
        XCTAssertEqual(old.version, "")
        XCTAssertEqual(old.laserStatus, "")
        XCTAssertEqual(old.laserAgeMs, -1)
        XCTAssertEqual(old.tempSensors, 0)
        XCTAssertEqual(laserStatusPhrase(old.laserStatus), "")
        XCTAssertEqual(rpmQualityPhrase(old.rpmQuality), "")
        XCTAssertEqual(laserStatusPhrase("other"), "Láser: lectura no válida")
        XCTAssertEqual(try parseHead(#"{"temp_roms":""}"#).tempSensors, 0)
    }

    func testTheHeadAndAMeasureAreRead() throws {
        let head = try parseHead(#"{"node":"aux","camera":true,"camera_model":"ov5640","laser":true,"rpm_sensor":true,"rpm":23890,"temp_c":41.5,"heat":"warn","protect_open":false,"uptime_s":99}"#)
        XCTAssertTrue(head.camera)
        XCTAssertEqual(head.cameraModel, "ov5640")
        XCTAssertEqual(head.tempC, 41.5)
        XCTAssertEqual(head.heat, "warn")
        XCTAssertNil(try parseHead(#"{"temp_c":null}"#).tempC)
        let m = try parseMeasure(#"{"ok":true,"why":"ok","distance_mm":12.345,"sigma_mm":0.02,"asked":7,"used":6,"rejected":1}"#)
        XCTAssertTrue(m.ok)
        XCTAssertEqual(m.used, 6)
    }

    func testOnlyAnOperatorOrAnAdministratorMayOperate() {
        XCTAssertTrue(Roles.canOperate("operator")); XCTAssertTrue(Roles.canOperate("admin"))
        XCTAssertFalse(Roles.canOperate("viewer")); XCTAssertFalse(Roles.canOperate(""))
    }

    func testTheErrorOfTheServerIsItsCodeAndItsDetail() {
        let a = describeError(status: 409, body: #"{"error":"machine_busy","detail":"one job at a time"}"#)
        XCTAssertEqual(a.code, "machine_busy"); XCTAssertEqual(a.detail, "one job at a time")
        let b = describeError(status: 502, body: "<html>bad gateway</html>")
        XCTAssertEqual(b.code, "http_502"); XCTAssertEqual(b.detail, "")
    }

    func testVersionsAreComparedNumberByNumber() {
        XCTAssertTrue(SemanticVersion.isNewer("0.0.4", than: "0.0.3"))
        XCTAssertTrue(SemanticVersion.isNewer("v0.1.0", than: "0.0.9"))
        XCTAssertTrue(SemanticVersion.isNewer("0.8.0.1", than: "0.8.0"))
        XCTAssertFalse(SemanticVersion.isNewer("0.0.3", than: "0.0.3"))
        XCTAssertFalse(SemanticVersion.isNewer("0.0.2", than: "0.0.3"))
        XCTAssertFalse(SemanticVersion.isNewer("0.0.4-rc1", than: "0.0.3"))
        XCTAssertFalse(SemanticVersion.isNewer("junk", than: "0.0.3"))
    }

    // ---- the spindle of a machine and what a job says about it (docs/API.md of EH3D-SERVER)

    func testTheSpindleIsReadWithItsLimitsTheSwitchAndTheTopSpeedOfTheNode() throws {
        let info = try parseSpindle("""
        {"spindle":"vfd","guard":"warn","limits":{"original":{"min_rpm":5000,"max_rpm":63000,"power_w":300,"max_xy_mm_min":3000,"max_z_mm_min":4000,"max_bit_mm":3.2},
         "vfd":{"min_rpm":6000,"max_rpm":24000,"power_w":800,"max_xy_mm_min":1500,"max_z_mm_min":1200,"max_bit_mm":6.0}},
         "active":{"min_rpm":6000,"max_rpm":24000,"power_w":800,"max_xy_mm_min":1500,"max_z_mm_min":1200,"max_bit_mm":6.0},"node_max_rpm":24000}
        """)
        XCTAssertEqual(info.spindle, "vfd")
        XCTAssertEqual(info.guardMode, "warn")
        XCTAssertEqual(info.original?.maxRpm, 63000)
        XCTAssertEqual(info.active?.maxRpm, 24000)
        XCTAssertEqual(try XCTUnwrap(info.vfd).maxBitMm, 6.0, accuracy: 1e-9)
        XCTAssertEqual(info.nodeMaxRpm, 24000)
    }

    func testAMachineWithNoSpindleHasNoActiveLimitsAndNoTopSpeed() throws {
        let info = try parseSpindle(#"{"spindle":"","guard":"reject","limits":{},"active":null,"node_max_rpm":null}"#)
        XCTAssertEqual(info.spindle, "")
        XCTAssertNil(info.active)
        XCTAssertNil(info.nodeMaxRpm)
        XCTAssertEqual(info.guardMode, "reject")
    }

    func testAJobViewCarriesTheToolsSwitchedOffTheSkippedWorkAndTheWarnings() throws {
        let job = try parseJob("""
        {"id":"j1","machine":"m1","name":"board","kind":"drill","state":"ready","view":{"kind":"drill","name":"board","tools":[],"holes":[],"paths":[],"bounds_mm":null,"items":0,"hole_ends":[],
         "skipped_tools":[2,3],"skipped":5,"spindle_warnings":[{"code":"rpm_above_max","tool":1,"value":30000,"limit":24000}]}}
        """)
        XCTAssertEqual(job.view.skippedTools, [2, 3])
        XCTAssertEqual(job.view.skipped, 5)
        XCTAssertEqual(job.view.spindleWarnings, [SpindleWarning(code: "rpm_above_max", tool: 1, value: 30000, limit: 24000)])
    }

    func testAServerThatSaysNothingOfThemLeavesThemEmpty() throws {
        let job = try parseJob(#"{"id":"j1","machine":"m1","state":"ready","view":{"kind":"route","tools":[],"holes":[],"paths":[],"items":0,"hole_ends":[]}}"#)
        XCTAssertTrue(job.view.skippedTools.isEmpty)
        XCTAssertEqual(job.view.skipped, 0)
        XCTAssertTrue(job.view.spindleWarnings.isEmpty)
    }

    func testOnlyAnAdministratorSetsTheSpindle() {
        XCTAssertTrue(Roles.canAdmin("admin"))
        XCTAssertFalse(Roles.canAdmin("operator"))
        XCTAssertFalse(Roles.canAdmin("viewer"))
    }

    func testANumberWithDecimalsIsFilledWithAPointWhateverThePhonesLanguage() {
        XCTAssertEqual(Translator.fill("%d a %d rpm · broca hasta %.1f mm", [6000, 24000, 6.0]), "6000 a 24000 rpm · broca hasta 6.0 mm")
        XCTAssertEqual(Translator.fill("%.3f mm (±%.3f)", [1.5, 0.02]), "1.500 mm (±0.020)")
    }

    func testAJobThatStoppedCanBeGoneOnFromAndSaysWhichJobItGoesOnFrom() throws {
        XCTAssertTrue(JobStates.canGoOn("failed"))
        XCTAssertTrue(JobStates.canGoOn("cancelled"))
        for state in ["ready", "connecting", "running", "waiting_operator", "done"] { XCTAssertFalse(JobStates.canGoOn(state), state) }
        let made = try parseJob("""
        {"id":"j2","machine":"m1","name":"board","kind":"drill","state":"ready","by":"ana","items_total":10,"items_done":0,"holes_total":2,"holes_done":0,
         "line":0,"resumed_from":"j1","message":"","pause":null,"estimate_s":5.0,"created":1,"finished":null,"view":{"kind":"drill","items":10,"skipped":1}}
        """)
        XCTAssertEqual(made.summary.resumedFrom, "j1")
        XCTAssertEqual(try parseJobs("""
        [{"id":"j3","machine":"m1","name":"a","kind":"gcode","state":"failed","by":"x"}]
        """).first?.resumedFrom, "")
    }

    func testTheSwitchOfTheDollarLinesIsReadAndIsOffWhenTheServerDoesNotSay() throws {
        XCTAssertTrue(try parseAllowDollar(#"{"id":"m1","allow_dollar":true}"#))
        XCTAssertFalse(try parseAllowDollar(#"{"id":"m1","allow_dollar":false}"#))
        XCTAssertFalse(try parseAllowDollar(#"{"id":"m1"}"#))
    }
}
