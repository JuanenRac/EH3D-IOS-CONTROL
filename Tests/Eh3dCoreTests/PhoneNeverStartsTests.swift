// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/PhoneNeverStartsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - a phone sends a job held, of a Bungard machine or of the general queue: no screen authorizes it, starts it, answers its question or resumes it, and stop, pause and cancel stay (the same as the Android app). GPL-3.0-or-later.
import XCTest

final class PhoneNeverStartsTests: XCTestCase {
    private let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("App")

    private func sources() throws -> [(String, String)] {
        let names = try FileManager.default.contentsOfDirectory(atPath: app.path).filter { $0.hasSuffix(".swift") }
        XCTAssertFalse(names.isEmpty)
        return try names.map { ($0, try String(contentsOf: app.appendingPathComponent($0), encoding: .utf8)) }
    }

    private func source(_ name: String) throws -> String { try String(contentsOf: app.appendingPathComponent(name), encoding: .utf8) }

    func testNoScreenCallsTheRoutesThatSetAMachineGoing() throws {
        for (name, text) in try sources() {
            for call in ["api.start(", "api.confirm(", "api.resume(", "model.start(", "model.startPrepared(", "model.confirm(", "model.resume(", "startWorkJob(", "authorizeWorkJob("] {
                XCTAssertFalse(text.contains(call), "\(name) calls \(call)")
            }
        }
    }

    func testThePreparedJobIsOnlyCreated() throws {
        let model = try source("AppModel.swift")
        let send = try XCTUnwrap(model.components(separatedBy: "func sendPrepared(").dropFirst().first?.components(separatedBy: "private func prepareError(").first)
        XCTAssertTrue(send.contains("api.createJob("))
        XCTAssertFalse(send.contains("api.start"))
        XCTAssertTrue(try source("PrepareView.swift").contains("model.sendPrepared(machineId)"))
    }

    func testTheGeneralQueueIsNeitherStartedNorAuthorized() throws {
        let card = try source("PluginViews.swift")
        for label in ["Empezar", "Autorizar", "INICIAR", "AUTORIZAR"] {
            XCTAssertFalse(card.contains("tr(\"\(label)\")"), label)
        }
        XCTAssertTrue(card.contains("model.cancelWorkJob(job.id)"))
        XCTAssertTrue(card.contains("model.emergencyStopWork(w)"))
    }

    func testAHeldButtonIsLetGoAlsoWhenTheSystemTakesTheGestureAwayOrTheAppLeavesTheScreen() throws {
        let button = try XCTUnwrap(try source("HoldViews.swift").components(separatedBy: "struct HeldButton").dropFirst().first?.components(separatedBy: "struct HoldBlock").first)
        // the end of a gesture is not called when the system cancels it: the state of the gesture is what says that the finger is still there
        XCTAssertTrue(button.contains("@GestureState"))
        XCTAssertTrue(button.contains(".onChange(of: touching)"))
        XCTAssertFalse(button.contains(".onEnded"))
        XCTAssertTrue(try source("AppModel.swift").contains("if !value { holdUp() }"))
    }

    func testTheCameraIsReadWithThePinnedSession() throws {
        let screen = try source("MoreView.swift")
        let camera = try XCTUnwrap(screen.components(separatedBy: "struct MjpegView").dropFirst().first?.components(separatedBy: "struct MoreView").first)
        XCTAssertTrue(camera.contains("model.cameraSession.bytes("))
        XCTAssertFalse(camera.contains("URLSession.shared"))
    }

    func testNoStopIsKeptFromALoginThatMayOnlyView() throws {
        let lines = try source("HomeView.swift").components(separatedBy: "\n")
        for (index, line) in lines.enumerated() where line.contains("askStop = true") || line.contains("askAll = true") {
            let button = line.contains(".prominent") ? line : lines[index...min(index + 1, lines.count - 1)].joined(separator: " ")
            XCTAssertFalse(button.contains("canOperate"), line)
        }
    }

    func testStopPauseAndCancelStay() throws {
        let screens = try source("HomeView.swift")
        for order in ["model.emergencyStop(id)", "model.pause(a.id)", "model.pause(s.id)", "model.emergencyStop(machine)"] {
            XCTAssertTrue(screens.contains(order), order)
        }
    }
}
