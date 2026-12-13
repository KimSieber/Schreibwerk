//
//  NoteWatcher.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.1)
//
//  Zweck: Beobachtet den Ordner einer geöffneten Notiz über die
//  Dateikoordination des Systems. Ändert ein anderes Gerät (über den
//  Cloud-Anbieter) oder eine andere App eine Datei der Notiz, meldet der
//  Beobachter das kurz gebündelt auf dem Hauptthread.
//
//  Der Beobachter sagt nur, dass sich etwas geändert haben könnte. Was
//  sich geändert hat, stellt das Modell der Notiz anhand der Dateien
//  selbst fest – auch eigene Schreibvorgänge lösen eine Meldung aus und
//  werden dort als unverändert erkannt.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Beobachter der Dateien einer Notiz.
nonisolated final class NoteWatcher: NSObject, NSFilePresenter, @unchecked Sendable {
    /// Zeit, in der mehrere Meldungen zu einer gebündelt werden.
    static let delay: TimeInterval = 0.3

    /// Beobachteter Ordner.
    let presentedItemURL: URL?
    /// Warteschlange, auf der das System Änderungen meldet.
    let presentedItemOperationQueue: OperationQueue
    /// Wird auf dem Hauptthread aufgerufen, wenn sich etwas geändert haben könnte.
    private let onChange: @MainActor @Sendable () -> Void
    /// Schützt den Zustand gegen gleichzeitigen Zugriff.
    private let lock = NSLock()
    /// `true`, solange eine gebündelte Meldung aussteht.
    private var isScheduled = false
    /// `true`, solange der Beobachter angemeldet ist.
    private var isWatching = false

    /// Legt den Beobachter an.
    ///
    /// - Parameters:
    ///   - directory: Ordner der Notiz.
    ///   - onChange: wird auf dem Hauptthread aufgerufen, wenn sich etwas geändert haben könnte.
    init(directory: URL, onChange: @escaping @MainActor @Sendable () -> Void) {
        presentedItemURL = directory
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .utility
        presentedItemOperationQueue = queue
        self.onChange = onChange
        super.init()
    }

    deinit {
        if isWatching {
            NSFileCoordinator.removeFilePresenter(self)
        }
    }

    /// Meldet den Beobachter beim System an.
    func start() {
        lock.lock()
        let wasWatching = isWatching
        isWatching = true
        lock.unlock()
        if !wasWatching {
            NSFileCoordinator.addFilePresenter(self)
        }
    }

    /// Meldet den Beobachter ab; ausstehende Meldungen verfallen.
    func stop() {
        lock.lock()
        let wasWatching = isWatching
        isWatching = false
        lock.unlock()
        if wasWatching {
            NSFileCoordinator.removeFilePresenter(self)
        }
    }

    /// Bündelt Meldungen: Die erste plant den Aufruf, weitere innerhalb der Wartezeit gehen darin auf.
    func signal() {
        lock.lock()
        let shouldSchedule = isWatching && !isScheduled
        if shouldSchedule {
            isScheduled = true
        }
        lock.unlock()
        guard shouldSchedule else {
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.delay) { [weak self] in
            self?.fire()
        }
    }

    /// Gibt die gebündelte Meldung weiter, sofern der Beobachter noch angemeldet ist.
    private func fire() {
        lock.lock()
        isScheduled = false
        let shouldReport = isWatching
        lock.unlock()
        if shouldReport {
            MainActor.assumeIsolated {
                onChange()
            }
        }
    }

    /// Der Ordner selbst hat sich geändert.
    func presentedItemDidChange() {
        signal()
    }

    /// Eine Datei im Ordner hat sich geändert.
    func presentedSubitemDidChange(at url: URL) {
        signal()
    }

    /// Eine Datei im Ordner ist hinzugekommen.
    func presentedSubitemDidAppear(at url: URL) {
        signal()
    }

    /// Eine Datei im Ordner wurde verschoben oder umbenannt.
    func presentedSubitem(at oldURL: URL, didMoveTo newURL: URL) {
        signal()
    }

    /// Der Ordner wurde verschoben oder umbenannt.
    func presentedItemDidMove(to newURL: URL) {
        signal()
    }

    /// Der Ordner wird gelöscht; der Beobachter stimmt zu und meldet die Änderung.
    func accommodatePresentedItemDeletion(completionHandler: @escaping @Sendable ((any Error)?) -> Void) {
        completionHandler(nil)
        signal()
    }

    /// Eine Datei im Ordner wird gelöscht; der Beobachter stimmt zu und meldet die Änderung.
    func accommodatePresentedSubitemDeletion(at url: URL, completionHandler: @escaping @Sendable ((any Error)?) -> Void) {
        completionHandler(nil)
        signal()
    }
}
