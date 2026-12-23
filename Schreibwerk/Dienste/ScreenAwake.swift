//
//  ScreenAwake.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Einstellung „Bildschirm anlassen“ je Gerät. Eingeschaltet
//  verhindert sie die automatische Sperre, solange ein Dokument offen ist,
//  bis zur gewählten Zeit nach der letzten Eingabe; danach gilt wieder das
//  System. Beim Schließen des Dokuments und im Hintergrund wird die
//  Verhinderung immer aufgehoben. Ab Werk aus, weil es Akku kostet.
//
//  - `ScreenAwake`: Einstellung und Ablauf;
//  - `InputWatcher`: beobachtet alle Eingaben des Fensters, ohne sie zu
//    verbrauchen (Finger, Stift, Tastatur).
//
//  Abhängigkeiten: SwiftUI, UIKit, Observation, PageCanvasView
//  (TouchObserver).
//

import Observation
import SwiftUI
import UIKit

/// Wahl der Einstellung „Bildschirm anlassen“.
nonisolated enum ScreenAwakeOption: String, CaseIterable, Identifiable {
    /// Es gilt die automatische Sperre des Systems.
    case off
    /// Bis fünf Minuten nach der letzten Eingabe.
    case fiveMinutes
    /// Bis zehn Minuten nach der letzten Eingabe.
    case tenMinutes

    /// Kennung für Listen.
    var id: String {
        rawValue
    }

    /// Zeit nach der letzten Eingabe; `nil` bei „Aus“.
    var duration: Duration? {
        switch self {
        case .off: return nil
        case .fiveMinutes: return .seconds(300)
        case .tenMinutes: return .seconds(600)
        }
    }

    /// Text für die Auswahl.
    var displayName: String {
        switch self {
        case .off: return String(localized: "Aus")
        case .fiveMinutes: return String(localized: "5 Minuten")
        case .tenMinutes: return String(localized: "10 Minuten")
        }
    }
}

/// Hält den Bildschirm an, solange an einem Dokument gearbeitet wird.
@Observable
final class ScreenAwake {
    /// Schlüssel der Einstellung.
    nonisolated static let key = "screen.awake"

    /// Gewählte Einstellung; sie gilt sofort.
    var option: ScreenAwakeOption {
        didSet {
            defaults.set(option.rawValue, forKey: Self.key)
            noteInput()
        }
    }

    /// `true`, solange die automatische Sperre verhindert wird.
    private(set) var isHolding = false
    /// `true`, solange ein Dokument offen ist.
    @ObservationIgnored private var isDocumentOpen = false
    /// `true`, solange die App im Vordergrund ist.
    @ObservationIgnored private var isForeground = true
    /// Zeitpunkt der letzten Eingabe.
    @ObservationIgnored private var lastInput: ContinuousClock.Instant
    /// Wartet auf das Ende der gewählten Zeit.
    @ObservationIgnored private var waiting: Task<Void, Never>?
    /// Einstellungen des Geräts.
    @ObservationIgnored private let defaults: UserDefaults
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> ContinuousClock.Instant
    /// Verhindert die automatische Sperre oder hebt das auf.
    @ObservationIgnored private let setIdleTimerDisabled: (Bool) -> Void

    /// Liest die Einstellung des Geräts.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - now: liefert den aktuellen Zeitpunkt.
    ///   - setIdleTimerDisabled: verhindert die automatische Sperre (`true`) oder hebt das auf.
    init(
        defaults: UserDefaults = .standard, now: @escaping () -> ContinuousClock.Instant = { ContinuousClock.now },
        setIdleTimerDisabled: @escaping (Bool) -> Void = { UIApplication.shared.isIdleTimerDisabled = $0 }
    ) {
        self.defaults = defaults
        self.now = now
        self.setIdleTimerDisabled = setIdleTimerDisabled
        lastInput = now()
        option = defaults.string(forKey: Self.key).flatMap(ScreenAwakeOption.init(rawValue:)) ?? .off
    }

    /// Ein Dokument wurde geöffnet oder geschlossen.
    ///
    /// - Parameter isOpen: `true`, solange ein Dokument offen ist.
    func setDocumentOpen(_ isOpen: Bool) {
        isDocumentOpen = isOpen
        noteInput()
    }

    /// Die App kommt nach vorn oder geht in den Hintergrund.
    ///
    /// - Parameter isActive: `true` im Vordergrund.
    func setForeground(_ isActive: Bool) {
        isForeground = isActive
        noteInput()
    }

    /// Eine Eingabe: Die gewählte Zeit beginnt von vorn.
    func noteInput() {
        lastInput = now()
        update()
    }

    /// Verhindert die Sperre oder hebt das auf, je nach Einstellung, Dokument, Vordergrund und letzter Eingabe.
    func update() {
        guard let duration = option.duration, isDocumentOpen, isForeground, now() - lastInput < duration else {
            waiting?.cancel()
            waiting = nil
            hold(false)
            return
        }
        hold(true)
        guard waiting == nil else {
            // Der laufende Wecker prüft beim Aufwachen, ob inzwischen eine Eingabe kam.
            return
        }
        let left = duration - (now() - lastInput)
        waiting = Task { [weak self] in
            try? await Task.sleep(for: left)
            guard !Task.isCancelled else {
                return
            }
            self?.waiting = nil
            self?.update()
        }
    }

    /// Setzt die Verhinderung, wenn sie sich ändert.
    ///
    /// - Parameter holding: `true` verhindert die automatische Sperre.
    private func hold(_ holding: Bool) {
        guard holding != isHolding else {
            return
        }
        isHolding = holding
        setIdleTimerDisabled(holding)
    }
}

/// Meldet jede Eingabe des Fensters an `ScreenAwake`, ohne sie zu verbrauchen.
struct InputWatcher: UIViewRepresentable {
    /// Empfänger der Eingaben.
    let awake: ScreenAwake

    /// Unsichtbare Ansicht, die ihren Beobachter an das Fenster hängt, in dem sie liegt.
    final class WatcherView: UIView {
        /// Beobachter der Berührungen am Fenster.
        private let observer = TouchObserver(target: nil, action: nil)
        /// Fenster, an dem der Beobachter hängt.
        private weak var watched: UIWindow?
        /// Meldet eine Eingabe.
        var onInput: () -> Void = {}

        /// Bereitet den Beobachter vor und hört auf Eingaben über die Tastatur.
        ///
        /// - Parameter frame: Rahmen der Ansicht.
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            observer.cancelsTouchesInView = false
            observer.delaysTouchesBegan = false
            observer.delaysTouchesEnded = false
            observer.handler = { [weak self] _, _, _ in
                self?.onInput()
            }
            for name in [UITextView.textDidChangeNotification, UITextField.textDidChangeNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(typed), name: name, object: nil)
            }
        }

        /// Laden aus einem Archiv wird nicht unterstützt.
        ///
        /// - Parameter coder: Archiv.
        required init?(coder: NSCoder) {
            nil
        }

        /// Text wurde getippt.
        @objc private func typed() {
            onInput()
        }

        /// Hängt den Beobachter an das neue Fenster und nimmt ihn vom bisherigen.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            watched?.removeGestureRecognizer(observer)
            window?.addGestureRecognizer(observer)
            watched = window
        }
    }

    /// Baut die Ansicht auf.
    func makeUIView(context: Context) -> WatcherView {
        let view = WatcherView(frame: .zero)
        view.onInput = { [weak awake] in
            awake?.noteInput()
        }
        return view
    }

    /// Die Ansicht braucht keine Aktualisierung.
    func updateUIView(_ view: WatcherView, context: Context) {}
}
