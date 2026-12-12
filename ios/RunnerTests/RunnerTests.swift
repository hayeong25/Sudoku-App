import Foundation
import XCTest

@testable import Runner

final class RunnerTests: XCTestCase {
  func testSnapshotReplacementKeepsBackupExcluded() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = IOSGameStore(directory: directory)

    XCTAssertNil(try store.readSnapshot())
    XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    try store.writeSnapshot("first")
    XCTAssertEqual(try store.readSnapshot(), "first")
    try store.writeSnapshot("second")
    XCTAssertEqual(try store.readSnapshot(), "second")
    let values = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
    XCTAssertEqual(values.isExcludedFromBackup, true)
  }

  func testSaveDirectoryObstructionIsAnError() throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    try Data([0x01]).write(to: file)

    let store = IOSGameStore(directory: file)
    XCTAssertThrowsError(try store.readSnapshot())
    XCTAssertThrowsError(try store.writeSnapshot("blocked"))
  }

  func testExistingInvalidUTF8IsReportedAndCanBeReset() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = IOSGameStore(directory: directory)
    try store.writeSnapshot("seed")
    let file = directory.appendingPathComponent("snapshot")
    let invalid = Data([0xFF])
    try invalid.write(to: file)

    XCTAssertThrowsError(try store.readSnapshot()) { error in
      XCTAssertTrue(error is IOSGameStore.ReadError)
    }
    XCTAssertEqual(try Data(contentsOf: file), invalid)
    XCTAssertThrowsError(try store.writeSnapshot("ordinary write")) { error in
      XCTAssertTrue(error is IOSGameStore.ReadError)
    }
    XCTAssertEqual(try Data(contentsOf: file), invalid)
    try store.resetSnapshot("reset")
    XCTAssertEqual(try store.readSnapshot(), "reset")
  }

  func testResettingUnreadableProfilePreservesClassicSnapshot() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = IOSGameStore(directory: directory)
    try store.writeSnapshot("classic")
    let profile = directory.appendingPathComponent("profile")
    let invalid = Data([0xFF])
    try invalid.write(to: profile)

    XCTAssertThrowsError(try store.readProfile()) { error in
      XCTAssertTrue(error is IOSGameStore.ReadError)
    }
    XCTAssertEqual(try Data(contentsOf: profile), invalid)
    try store.writeProfile("{}")
    let restarted = IOSGameStore(directory: directory)
    XCTAssertEqual(try restarted.readProfile(), "{}")
    XCTAssertEqual(try restarted.readSnapshot(), "classic")
  }
}
