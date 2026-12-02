import Foundation
import Observation

public enum BackupMessage: Equatable, Sendable {
    case saved, restored, undone
    case cannotSave, cannotRestore
    case refused(BackupRefusal)
}

/// Saving a backup, and putting one back once the person has seen what it holds.
@MainActor
@Observable
public final class BackupModel {
    /// A file that was read and waits for a yes.
    public private(set) var pending: Backup?
    /// What the waiting file would run that nothing here does.
    public private(set) var asking: [String] = []
    public private(set) var message: BackupMessage?
    public private(set) var canUndo = false

    private let backups: Backups
    /// Told after everything was replaced.
    private let changed: () -> Void

    public init(backups: Backups, changed: @escaping () -> Void = {}) {
        self.backups = backups
        self.changed = changed
        canUndo = backups.canUndo
    }

    public func save(to place: URL) {
        pending = nil
        message = backups.export(to: place) ? .saved : .cannotSave
    }

    public func choose(_ place: URL) {
        switch backups.read(place) {
        case .success(let backup):
            pending = backup
            asking = backups.asking(backup)
            message = nil
        case .failure(let refusal):
            pending = nil
            message = .refused(refusal)
        }
    }

    public func cancel() {
        pending = nil
    }

    public func confirm(allowing: Bool = false) {
        guard let backup = pending else { return }
        pending = nil
        finish(backups.restore(backup, allowing: allowing), .restored)
    }

    public func undo() {
        pending = nil
        finish(backups.undo(), .undone)
    }

    private func finish(_ done: Bool, _ success: BackupMessage) {
        message = done ? success : .cannotRestore
        canUndo = backups.canUndo
        // A restore that failed part way put things back, which is still a change to read.
        changed()
    }
}
