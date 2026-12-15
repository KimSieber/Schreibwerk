//
//  LockCover.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.2)
//  Geändert: 15.12.2026 (v0.2.1: Das Abdeckfenster gibt beim Ausblenden
//  die Rolle des Hauptfensters zurück)
//
//  Zweck: Deckt den Inhalt der App ab, solange sie gesperrt ist oder –
//  bei eingeschalteter Sperre – nicht im Vordergrund steht (App-Umschalter).
//
//  - `LockView`: die Abdeckung selbst; gesperrt mit „Entsperren“ bzw.
//    „Erneut versuchen“, im App-Umschalter nur mit dem Namen der App.
//  - `LockCoverController`: legt je Fenster-Szene ein eigenes Fenster über
//    alle anderen. Ein eigenes Fenster ist nötig, weil Blätter, Dialoge
//    und der Editor über der Startansicht liegen und von einer Ansicht
//    darin nicht verdeckt würden.
//  - `LockSceneAttacher`: meldet dem Controller die Szene, in der die
//    Startansicht liegt.
//
//  Die Abdeckung erscheint schon beim Inaktivwerden der Szene, also bevor
//  das System das Bild für den App-Umschalter aufnimmt.
//
//  Abhängigkeiten: SwiftUI, UIKit, WerkDesign, LockModel.
//

import SwiftUI
import UIKit
import WerkDesign

/// Abdeckung der gesperrten App.
struct LockView: View {
    /// Zustand der Sperre.
    let model: LockModel

    /// Name der App; bei gesperrter App zusätzlich Hinweis und Knopf zum Entsperren.
    var body: some View {
        VStack(spacing: WerkSpacing.large) {
            Image(systemName: model.isLocked ? "lock.fill" : "pencil.and.scribble")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(WerkTheme.accent)
                .accessibilityHidden(true)
            Text(verbatim: "Schreibwerk")
                .font(.title2.weight(.semibold))
            if model.isLocked {
                Text(verbatim: model.hasFailed
                    ? String(localized: "Das Entsperren ist fehlgeschlagen oder wurde abgebrochen.")
                    : String(localized: "Schreibwerk ist gesperrt."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("lock.message")
                Button {
                    Task { await model.unlock() }
                } label: {
                    Label {
                        Text(verbatim: model.hasFailed ? String(localized: "Erneut versuchen") : String(localized: "Entsperren"))
                    } icon: {
                        Image(systemName: "lock.open")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.isAuthenticating)
                .accessibilityIdentifier("lock.unlock")
            }
        }
        .padding(WerkSpacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .werkBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lock.view")
    }
}

/// Verwaltet die Abdeckfenster der Szenen.
final class LockCoverController {
    /// Eine Szene mit ihrem Abdeckfenster.
    private struct Entry {
        /// Szene; schwach gehalten, damit geschlossene Szenen verschwinden.
        weak var scene: UIWindowScene?
        /// Abdeckfenster der Szene.
        let window: UIWindow
        /// `true`, solange die Szene im Vordergrund und bedienbar ist.
        var isActive: Bool
    }

    /// Zustand der Sperre.
    private(set) var model: LockModel?
    /// Szenen mit ihren Abdeckfenstern.
    private var entries: [Entry] = []
    /// Anmeldungen bei der Benachrichtigungszentrale.
    private var observers: [NSObjectProtocol] = []

    /// Legt den Controller an; er wird erst mit der ersten Szene tätig.
    init() {}

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Nimmt eine Szene auf und deckt sie sofort ab, wenn die App gesperrt ist.
    ///
    /// - Parameters:
    ///   - scene: Szene, in der die Startansicht liegt.
    ///   - model: Zustand der Sperre.
    func attach(_ scene: UIWindowScene, model: LockModel) {
        if self.model !== model {
            self.model = model
            observeModel()
        }
        if observers.isEmpty {
            observeSystem()
        }
        entries.removeAll { $0.scene == nil }
        guard !entries.contains(where: { $0.scene === scene }) else {
            return
        }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.rootViewController = UIHostingController(rootView: LockView(model: model))
        window.isHidden = true
        window.accessibilityViewIsModal = true
        entries.append(Entry(scene: scene, window: window, isActive: scene.activationState == .foregroundActive))
        update()
    }

    /// Abdeckfenster einer Szene.
    ///
    /// - Parameter scene: Szene.
    /// - Returns: Fenster oder `nil`, wenn die Szene nicht aufgenommen ist.
    func coverWindow(for scene: UIWindowScene) -> UIWindow? {
        entries.first { $0.scene === scene }?.window
    }

    /// Meldet sich für Wechsel der App und der Szenen an.
    private func observeSystem() {
        let center = NotificationCenter.default
        let add: (Notification.Name, @escaping @MainActor (Notification) -> Void) -> Void = { [weak self] name, handler in
            guard let self else {
                return
            }
            self.observers.append(center.addObserver(forName: name, object: nil, queue: .main) { notification in
                MainActor.assumeIsolated {
                    handler(notification)
                }
            })
        }
        add(UIScene.willDeactivateNotification) { [weak self] in self?.sceneChanged($0.object as? UIScene, isActive: false) }
        add(UIScene.didActivateNotification) { [weak self] in self?.sceneChanged($0.object as? UIScene, isActive: true) }
        add(UIApplication.didEnterBackgroundNotification) { [weak self] _ in self?.model?.didEnterBackground() }
        add(UIApplication.willEnterForegroundNotification) { [weak self] _ in
            self?.model?.willEnterForeground()
            self?.update()
        }
    }

    /// Beobachtet den Zustand der Sperre und passt die Fenster bei jeder Änderung an.
    private func observeModel() {
        guard let model else {
            return
        }
        withObservationTracking {
            _ = model.isLocked
            _ = model.isEnabled
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.update()
                self?.observeModel()
            }
        }
    }

    /// Vermerkt, dass eine Szene aktiv oder inaktiv geworden ist.
    ///
    /// - Parameters:
    ///   - scene: betroffene Szene.
    ///   - isActive: `true`, wenn sie jetzt im Vordergrund und bedienbar ist.
    func sceneChanged(_ scene: UIScene?, isActive: Bool) {
        guard let index = entries.firstIndex(where: { $0.scene === scene }) else {
            return
        }
        entries[index].isActive = isActive
        update()
        if isActive {
            model?.didActivate()
        }
    }

    /// Zeigt oder verbirgt die Abdeckfenster nach dem Zustand der Sperre.
    ///
    /// Verarbeitung: Bei gesperrter App wird das Abdeckfenster zum
    /// Hauptfenster, laufende Eingaben enden (die Tastatur verschwindet).
    /// Nach dem Entsperren bekommt das eigentliche Fenster die Eingabe zurück.
    func update() {
        guard let model else {
            return
        }
        entries.removeAll { $0.scene == nil }
        for entry in entries {
            let shouldCover = model.state.needsCover(isActive: entry.isActive)
            let window = entry.window
            if shouldCover {
                if model.isLocked, !window.isKeyWindow {
                    entry.scene?.windows.filter { $0 !== window }.forEach { $0.endEditing(true) }
                    window.makeKeyAndVisible()
                } else {
                    window.isHidden = false
                }
            } else if !window.isHidden {
                // Vor dem Ausblenden merken: Das System nimmt einem ausgeblendeten Fenster die Eingabe sofort.
                let wasKey = window.isKeyWindow
                window.isHidden = true
                if wasKey {
                    entry.scene?.windows.first { $0 !== window && !$0.isHidden }?.makeKey()
                }
            }
        }
    }
}

/// Meldet dem Controller die Szene der Ansicht, an der dieser Baustein hängt.
struct LockSceneAttacher: UIViewRepresentable {
    /// Verwaltung der Abdeckfenster.
    let controller: LockCoverController
    /// Zustand der Sperre.
    let model: LockModel

    /// Unsichtbare Ansicht, die ihre Szene meldet, sobald sie in einem Fenster liegt.
    final class ProbeView: UIView {
        /// Wird mit der Szene aufgerufen, sobald die Ansicht in einem Fenster liegt.
        var onScene: ((UIWindowScene) -> Void)?

        /// Meldet die Szene des Fensters.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let scene = window?.windowScene {
                onScene?(scene)
            }
        }
    }

    /// Legt die unsichtbare Ansicht an.
    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        let controller = controller
        let model = model
        view.onScene = { scene in
            controller.attach(scene, model: model)
        }
        return view
    }

    /// Nichts zu aktualisieren: Die Szene wird beim Einhängen gemeldet.
    func updateUIView(_ view: ProbeView, context: Context) {}
}
