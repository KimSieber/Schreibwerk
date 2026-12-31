//
//  StorageCheck.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-83)
//
//  Zweck: Wann die App nach Änderungen anderer Geräte sieht. Geprüft wird
//  beim Öffnen und bei der Rückkehr in die App, nicht laufend:
//  - `StorageTiming`: Zeitwerte der Modelle, als Wert übergeben;
//  - `StorageCheck`: eine Prüfung mit begrenzter Nachschau. Ein Anbieter
//    liefert verzögert: Das Auffrischen stößt ihn an, das Neue liegt erst
//    Sekunden später da (Testabend vom 18.12.2026). Deshalb wird nach dem
//    Öffnen noch zweimal nachgesehen, danach nicht mehr;
//  - `RetryLater`: erneuter Versuch nach „noch nicht geladen“; er endet,
//    sobald geladen ist.
//
//  Abhängigkeiten: Foundation, TestArguments.
//

import Foundation

/// Zeitwerte des Abgleichs mit der Ablage und der Hinweise mit „Rückgängig“; Tests übergeben eigene.
nonisolated struct StorageTiming: Equatable, Sendable {
    /// Abstand, in dem nach „noch nicht geladen“ erneut versucht wird.
    var retry: Duration = .seconds(2)
    /// Wartezeiten vor den Nachschauen nach einer Prüfung, eine nach der anderen; leer = keine.
    var followUps: [Duration] = [.seconds(5), .seconds(10)]
    /// So lange muss etwas fehlen, bevor es als woanders gelöscht gilt: Ein Anbieter ersetzt eine Datei mitunter durch Löschen und Anlegen.
    var deletionGrace: Duration = .seconds(4)
    /// Abstand, in dem die Bibliothek erneut versucht wird, solange etwas in ihr noch nicht geladen ist.
    var libraryRetry: Duration = .seconds(10)
    /// Zeit, nach der ein Hinweis mit „Rückgängig“ von selbst verschwindet.
    var notice: Duration = .seconds(8)

    /// Zeitwerte der App. Ein Oberflächentest darf die Dauer der Hinweise verlängern (`-UITestNoticeSeconds <Sekunden>`):
    /// Im Simulator braucht er mitunter länger als acht Sekunden, bis er „Rückgängig“ erreicht.
    static let standard = StorageTiming(arguments: .current)

    /// Legt die Zeitwerte der App an.
    init() {}

    /// Legt die Zeitwerte der App mit den Vorgaben eines Oberflächentests an.
    ///
    /// - Parameter arguments: Startargumente, soweit sie wirken dürfen (`TestArguments`).
    init(arguments: TestArguments) {
        if let seconds = arguments.value(of: "-UITestNoticeSeconds").flatMap({ Double($0) }) {
            notice = .seconds(seconds)
        }
    }
}

/// Eine Prüfung der Ablage mit begrenzter Nachschau.
final class StorageCheck {
    /// Wartezeiten vor den Nachschauen.
    private let followUps: [Duration]
    /// Laufende Prüfung samt Nachschau.
    private var task: Task<Void, Never>?

    /// Legt die Prüfung an.
    ///
    /// - Parameter timing: Zeitwerte.
    init(timing: StorageTiming) {
        followUps = timing.followUps
    }

    deinit {
        task?.cancel()
    }

    /// `true`, solange geprüft oder auf eine Nachschau gewartet wird.
    var isRunning: Bool {
        task != nil
    }

    /// Prüft jetzt und danach noch so oft, wie die Zeitwerte es nennen; eine noch laufende Nachschau endet damit.
    ///
    /// - Parameter check: Prüfung.
    func start(_ check: @escaping () async -> Void) {
        task?.cancel()
        let followUps = followUps
        task = Task { [weak self] in
            await check()
            for wait in followUps {
                try? await Task.sleep(for: wait)
                guard !Task.isCancelled else {
                    return
                }
                await check()
            }
            if !Task.isCancelled {
                self?.task = nil
            }
        }
    }

    /// Beendet die Nachschau.
    func stop() {
        task?.cancel()
        task = nil
    }

    /// Wartet Prüfung und Nachschau ab (für Tests).
    func wait() async {
        await task?.value
    }
}

/// Ein erneuter Versuch, nachdem etwas noch nicht geladen war.
///
/// Geplant ist immer höchstens einer; bleibt auch er ohne Erfolg, plant der Aufrufer den nächsten.
final class RetryLater {
    /// Wartezeit.
    private let interval: Duration
    /// Geplanter Versuch.
    private var task: Task<Void, Never>?

    /// Legt den Versuch an.
    ///
    /// - Parameter interval: Wartezeit.
    init(after interval: Duration) {
        self.interval = interval
    }

    deinit {
        task?.cancel()
    }

    /// `true`, solange ein Versuch geplant ist oder läuft.
    var isScheduled: Bool {
        task != nil
    }

    /// Plant einen Versuch; ist schon einer geplant, geschieht nichts.
    ///
    /// - Parameter work: Versuch.
    func schedule(_ work: @escaping () async -> Void) {
        guard task == nil else {
            return
        }
        let interval = interval
        task = Task { [weak self] in
            try? await Task.sleep(for: interval)
            guard !Task.isCancelled else {
                return
            }
            self?.task = nil
            await work()
        }
    }

    /// Verwirft den geplanten Versuch.
    func cancel() {
        task?.cancel()
        task = nil
    }

    /// Wartet den geplanten Versuch ab (für Tests).
    func wait() async {
        await task?.value
    }
}
