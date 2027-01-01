// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/ServerErrorsContractTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// The table of refusal texts against the catalog of the server: every code of docs/error-codes.json of EH3D-SERVER has its text in the eight languages of the suite, and the table has no code that the server
/// no longer has. The checks that need the server repository next to this one are skipped when it is not there (a clone of this repository alone); the ones that do not need it look at the table and at the
/// codes that the server added after the copy of the catalog that the other tests keep. The same cases as the Android app (ServerErrorsContractTest).
final class ServerErrorsContractTests: XCTestCase {
    private let here = URL(fileURLWithPath: #filePath)
    private var repository: URL { here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }
    private var tableFile: URL { repository.appendingPathComponent("Sources/Eh3dCore/Resources/server-errors.json") }
    private var serverCatalog: URL { repository.deletingLastPathComponent().appendingPathComponent("EH3D-SERVER/docs/error-codes.json") }
    private var keptCatalog: URL { here.deletingLastPathComponent().appendingPathComponent("Catalog/error-codes.json") }

    /// The codes that the server added after the first copy of the catalog (the copy in Tests/Eh3dCoreTests/Catalog has them all now): the phone has to tell every one of them.
    private let addedLater: [String] = [
        "air_assist_off", "bad_axis", "bad_feed", "bad_gerber", "bad_heater", "bad_mesh", "bad_operation", "bad_placement_list", "bad_rules", "compat_off", "compat_write_off", "enclosure_open",
        "farm_no_free_printer", "focus_not_checked", "heater_timeout", "input_too_large", "jog_while_running", "laser_estop_latched", "laser_feed_limit", "laser_power_limit", "machine_alarm",
        "missing_layer", "out_of_travel", "pnp_feeder_short", "printer_disconnected", "printer_latched", "printer_untrusted", "program_over_limit", "sensor_fault", "slice_failed", "slice_limit",
        "slice_off", "temperature_over_limit", "test_fire_refused", "thermal_runaway", "unit_unknown",
        "authorization_required", "bad_bgcode", "bad_pnp_node", "bambu_lan_off", "bgcode_unsupported", "pnp_node_disabled", "pnp_node_exists", "pnp_node_not_ready", "pnp_nodes_full", "pnp_nodes_off",
        "stale_authorization", "unknown_pnp_node", "bambu_confirm_required", "bambu_heat_too_long", "bambu_network_pending", "bambu_off", "bambu_read_only", "bambu_source", "bambu_write_failed", "bambu_write_no_link", "bambu_write_off",
        "bad_printer", "printer_exists", "printer_is_machine", "printers_full", "printers_off", "unknown_printer",
        "cutter_does_not_fit", "paths_changed", "bad_setting", "setting_not_writable", "settings_file", "settings_write_off", "setting_not_stricter", "machine_limit_looser",
        "phone_file_off", "phone_file_refused", "phone_start_refused", "laser_adjust_limit", "laser_adjust_off", "voice_off", "voice_failed", "update_pending", "project_folder_off", "project_folder_unreadable",
        "totp_already_enabled", "totp_no_setup", "totp_not_enabled", "totp_required", "totp_invalid", "totp_used",
        "node_versions_off",
        "bad_schedule_time", "hand_motion_off", "schedule_off", "unknown_schedule",
        "bad_firmware_image", "bad_update_node", "firmware_not_newer", "firmware_unsigned", "firmware_wrong_node", "node_certificate_changed", "node_certificate_unconfirmed", "node_unreachable", "node_update_disabled", "node_update_off", "node_update_refused", "nothing_staged", "unknown_update_node", "update_node_exists", "bad_fabrication_file", "bad_fabrication_signature", "fabrication_file_exists", "fabrication_lot_conflict", "fabrication_off", "fabrication_other_project", "fabrication_refused", "production_by_import", "unknown_fabrication_branch", "unknown_fabrication_export",
        "revision_withdrawn", "unknown_revision",
        "pnp_head_check_missing", "printer_lan_off", "bad_keepout", "no_restart_waiting", "restart_changed",
        "course_unknown", "token_needed",
        "keepout_crossed", "keepout_unchecked", "laser_position_changed",
    ]

    override func setUpWithError() throws {
        try super.setUpWithError()
        try ServerErrors.install(String(contentsOf: tableFile, encoding: .utf8))
    }

    private func codes(of file: URL) throws -> [String] {
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [[String: Any]])
        return rows.compactMap { $0["code"] as? String }
    }

    func testEveryCodeOfTheServerHasATextInEachOfTheEightLanguages() throws {
        try XCTSkipUnless(FileManager.default.fileExists(atPath: serverCatalog.path), "the sibling folder EH3D-SERVER is not there")
        let without = try codes(of: serverCatalog).filter { code in ServerErrors.languages.contains { ServerErrors.text(code, language: $0) == nil } }
        XCTAssertEqual(without, [], "a code of the server without its eight texts: run py -3 -I tools/gen_server_errors.py")
    }

    func testTheTableHasNoCodeThatTheServerNoLongerHas() throws {
        try XCTSkipUnless(FileManager.default.fileExists(atPath: serverCatalog.path), "the sibling folder EH3D-SERVER is not there")
        let server = Set(try codes(of: serverCatalog))
        XCTAssertEqual(ServerErrors.codes().subtracting(server).sorted(), [])
    }

    func testTheCodesAddedAfterTheCopyOfTheCatalogHaveTheirEightTexts() {
        let without = addedLater.filter { code in ServerErrors.languages.contains { ServerErrors.text(code, language: $0) == nil } }
        XCTAssertEqual(without, [])
        XCTAssertEqual(addedLater.count, 128)
        XCTAssertEqual(addedLater.count, Set(addedLater).count)
    }

    func testTheTableHasARowForEveryCodeOfTheCatalogThatTheTestsKeepAndForTheOnesAddedLater() throws {
        let kept = try codes(of: keptCatalog)
        let table = ServerErrors.codes()
        XCTAssertTrue((kept + addedLater).allSatisfy { table.contains($0) })
        XCTAssertTrue(addedLater.allSatisfy { kept.contains($0) })
        XCTAssertEqual(table, Set(kept))
    }

    func testPathsChangedTellsInTheEightLanguagesThatTheWayTheToolsCutCounts() {
        let marks = [
            "en": "spindle speed", "es": "velocidad del husillo", "it": "velocità del mandrino", "de": "Spindeldrehzahl", "fr": "vitesse de la broche",
            "pt": "velocidade do fuso", "zh": "主轴转速", "ja": "スピンドル回転数",
        ]
        XCTAssertEqual(Set(ServerErrors.languages), Set(marks.keys))
        for (language, mark) in marks { XCTAssertTrue(ServerErrors.text("paths_changed", language: language)?.contains(mark) ?? false, "paths_changed in \(language)") }
    }

    func testTheNewCodesAreToldInEachLanguageAndNotInEnglishAlone() {
        for code in ["laser_estop_latched", "printer_latched", "thermal_runaway", "slice_off"] {
            let english = ServerErrors.text(code, language: "en")
            for language in ["es", "it", "de", "fr", "pt", "zh", "ja"] { XCTAssertNotEqual(ServerErrors.text(code, language: language), english, "\(code) in \(language)") }
        }
    }
}
