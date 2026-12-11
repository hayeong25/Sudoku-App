import Foundation

final class IOSGameStore {
  enum ReadError: Error {
    case invalidUTF8
  }

  private let directory: URL?

  init(
    directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
      .first?.appendingPathComponent("SudokuSave", isDirectory: true)
  ) {
    self.directory = directory
  }

  func readSnapshot() throws -> String? { try read("snapshot") }

  func readProfile() throws -> String? { try read("profile") }

  private func read(_ name: String) throws -> String? {
    guard let directory else { throw CocoaError(.fileNoSuchFile) }

    let data: Data
    do {
      data = try Data(contentsOf: directory.appendingPathComponent(name))
    } catch let error as CocoaError
      where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
      if (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == false {
        throw CocoaError(.fileReadUnknown)
      }
      return nil
    }

    guard let snapshot = String(data: data, encoding: .utf8) else {
      throw ReadError.invalidUTF8
    }
    return snapshot
  }

  func writeSnapshot(_ snapshot: String) throws {
    _ = try readSnapshot()
    try write(snapshot, to: "snapshot")
  }

  func resetSnapshot(_ snapshot: String) throws {
    try write(snapshot, to: "snapshot")
  }

  func writeProfile(_ profile: String) throws {
    try write(profile, to: "profile")
  }

  private func write(_ content: String, to name: String) throws {
    guard var directory else { throw CocoaError(.fileNoSuchFile) }

    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try directory.setResourceValues(values)
    try Data(content.utf8).write(to: directory.appendingPathComponent(name), options: .atomic)
  }
}
