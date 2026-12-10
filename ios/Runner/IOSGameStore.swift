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

  func readSnapshot() throws -> String? {
    guard let directory else { throw CocoaError(.fileNoSuchFile) }

    let data: Data
    do {
      data = try Data(contentsOf: directory.appendingPathComponent("snapshot"))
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
    try replaceSnapshot(snapshot)
  }

  func resetSnapshot(_ snapshot: String) throws {
    try replaceSnapshot(snapshot)
  }

  private func replaceSnapshot(_ snapshot: String) throws {
    guard var directory else { throw CocoaError(.fileNoSuchFile) }

    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try directory.setResourceValues(values)
    try Data(snapshot.utf8).write(to: directory.appendingPathComponent("snapshot"), options: .atomic)
  }
}
