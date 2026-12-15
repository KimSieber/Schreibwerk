//
//  IdleWait.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.4)
//  Geändert: 15.12.2026 (v0.2.1: Hänger des Wartens werden erkannt)
//
//  Zweck: Schaltet für einzelne Schritte das Warten von XCUITest auf
//  „App ruht“ ab. Gebraucht wird das am Kontextmenü einer ziehbaren
//  Miniatur: Solange das Menü offen ist, hält das System die Miniatur
//  zum Ziehen angehoben; XCUITest wertet das als laufende Bewegung und
//  wartet vor und nach jedem Schritt 60 Sekunden, obwohl die App ruht.
//  Außerdem wird ein Hänger erkannt: Meldet die App im Simulator keine
//  Ruhe mehr (gelegentlich nach Texteingaben), tritt für den Rest des
//  Tests eine kurze feste Pause an die Stelle des Wartens.
//
//  Abgrenzung: Greift auf eine nicht veröffentlichte Methode von XCTest
//  zu, nur im Testziel. Fehlt die Methode in einer anderen Fassung von
//  XCTest, bleibt alles beim Alten – die Tests laufen dann richtig, nur
//  langsamer. Die App selbst enthält nichts davon.
//
//  Abhängigkeiten: XCTest, ObjectiveC.
//

import ObjectiveC
import XCTest

/// Zeitweises Abschalten des Wartens auf „App ruht“.
nonisolated enum IdleWait {
    /// `true`, solange XCUITest nicht auf „App ruht“ warten soll.
    nonisolated(unsafe) static var isSkipped = false
    /// `true`, sobald das Warten in diesem Test einmal hängen geblieben ist; danach tritt eine kurze feste Pause an seine Stelle.
    nonisolated(unsafe) static var isStalled = false
    /// Dauer in Sekunden, ab der ein Warten als hängen geblieben gilt (XCUITest gibt selbst erst nach 60 s auf).
    static let stallLimit: TimeInterval = 25
    /// Feste Pause in Sekunden, die nach einem Hänger an die Stelle des Wartens tritt.
    static let stallPause: TimeInterval = 0.7
    /// Anzahl der umgelenkten Methoden; 0, wenn XCTest sie unter diesem Namen nicht führt.
    nonisolated(unsafe) private(set) static var hookCount = 0
    /// `true`, sobald die Umlenkung versucht wurde.
    nonisolated(unsafe) private static var isInstalled = false

    /// Lenkt das Warten von XCUITest so um, dass es sich über `isSkipped` abschalten lässt.
    ///
    /// Mehrfache Aufrufe wirken nur einmal.
    static func install() {
        guard !isInstalled else {
            return
        }
        isInstalled = true
        guard let type = NSClassFromString("XCUIApplicationProcess") else {
            return
        }
        var count: UInt32 = 0
        guard let methods = class_copyMethodList(type, &count) else {
            return
        }
        defer { free(methods) }
        for index in 0 ..< Int(count) where hook(methods[index]) {
            hookCount += 1
        }
    }

    /// Lenkt eine Methode um, wenn sie das Warten auf „App ruht“ ist.
    ///
    /// - Parameter method: Methode von `XCUIApplicationProcess`.
    /// - Returns: `true`, wenn die Methode umgelenkt wurde.
    private static func hook(_ method: Method) -> Bool {
        let selector = method_getName(method)
        guard NSStringFromSelector(selector).hasPrefix("waitForQuiescenceIncludingAnimationsIdle:"),
              returnsNothing(method) else {
            return false
        }
        let original = method_getImplementation(method)
        switch method_getNumberOfArguments(method) {
        case 3 where takesFlags(method, count: 1):
            typealias Function = @convention(c) (AnyObject, Selector, Bool) -> Void
            let block: @convention(block) (AnyObject, Bool) -> Void = { object, animations in
                IdleWait.wait {
                    unsafeBitCast(original, to: Function.self)(object, selector, animations)
                }
            }
            method_setImplementation(method, imp_implementationWithBlock(block))
            return true
        case 4 where takesFlags(method, count: 2):
            typealias Function = @convention(c) (AnyObject, Selector, Bool, Bool) -> Void
            let block: @convention(block) (AnyObject, Bool, Bool) -> Void = { object, animations, isPreEvent in
                IdleWait.wait {
                    unsafeBitCast(original, to: Function.self)(object, selector, animations, isPreEvent)
                }
            }
            method_setImplementation(method, imp_implementationWithBlock(block))
            return true
        default:
            return false
        }
    }

    /// Wartet auf „App ruht“, solange das Warten nicht abgeschaltet und nicht hängen geblieben ist.
    ///
    /// Verarbeitung: Dauert ein Warten länger als `stallLimit`, meldet die App dem Testwerkzeug keine Ruhe mehr
    /// (im Simulator gelegentlich nach Texteingaben; XCUITest wartet dann vor und nach jedem Schritt 60 s). Für den
    /// Rest des Tests tritt eine kurze feste Pause an die Stelle des Wartens; die Tests warten ohnehin ausdrücklich
    /// auf jedes Element.
    ///
    /// - Parameter original: das Warten von XCUITest.
    private static func wait(_ original: () -> Void) {
        if isSkipped {
            return
        }
        if isStalled {
            Thread.sleep(forTimeInterval: stallPause)
            return
        }
        let start = Date()
        original()
        if Date().timeIntervalSince(start) > stallLimit {
            isStalled = true
            print("IdleWait: Die App meldet keine Ruhe; für den Rest des Tests gilt eine feste Pause.")
        }
    }

    /// Prüft, ob eine Methode nichts zurückgibt.
    ///
    /// - Parameter method: Methode.
    /// - Returns: `true` bei Rückgabetyp `void`.
    private static func returnsNothing(_ method: Method) -> Bool {
        let type = method_copyReturnType(method)
        defer { free(type) }
        return String(cString: type) == "v"
    }

    /// Prüft, ob die Argumente einer Methode nach Empfänger und Selektor Wahrheitswerte sind.
    ///
    /// - Parameters:
    ///   - method: Methode.
    ///   - count: erwartete Anzahl der Wahrheitswerte.
    /// - Returns: `true`, wenn alle `count` Argumente Wahrheitswerte sind.
    private static func takesFlags(_ method: Method, count: Int) -> Bool {
        (0 ..< count).allSatisfy { index in
            guard let type = method_copyArgumentType(method, UInt32(index + 2)) else {
                return false
            }
            defer { free(type) }
            return ["B", "c"].contains(String(cString: type))
        }
    }
}
