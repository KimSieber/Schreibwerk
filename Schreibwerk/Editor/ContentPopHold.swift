//
//  ContentPopHold.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 24.12.2026 (v0.5.6)
//
//  Zweck: Hält die Zurück-Geste der Navigation über der Inhaltsfläche an,
//  solange eine Fläche zu sehen ist, auf der waagerecht gezogen wird –
//  Blatt, Whiteboard, Zeichenfeld beim Üben, PDF-Seite. Sonst gilt ein waagerechter
//  Zug als „Zurück“ und schließt, woran gearbeitet wird. Das Wischen vom
//  linken Bildschirmrand und der Zurück-Knopf bleiben erhalten.
//
//  Vermerkt wird je Geste, welche Flächen sie anhalten: Wechselt eine
//  Ansicht ihre Fläche aus, kommt die neue oft, bevor die alte geht; frei
//  wird die Geste erst mit der letzten.
//
//  Abhängigkeiten: UIKit, PageCanvasView (Zugriff auf die Geste).
//

import UIKit

/// Vermerk, welche Flächen die Zurück-Geste über der Inhaltsfläche anhalten.
enum ContentPopHold {
    /// Flächen je angehaltener Geste; beide werden nur schwach gehalten.
    private static let holders = NSMapTable<UIGestureRecognizer, NSHashTable<UIView>>.weakToStrongObjects()

    /// Hält die Zurück-Geste jeder Navigation an, in der die Fläche liegt.
    ///
    /// - Parameter view: Fläche.
    static func hold(for view: UIView) {
        var responder: UIResponder? = view
        while let current = responder {
            if let navigation = current as? UINavigationController, let gesture = PageCanvasView.contentPopGesture(of: navigation) {
                let views = holders.object(forKey: gesture) ?? .weakObjects()
                views.add(view)
                holders.setObject(views, forKey: gesture)
                gesture.isEnabled = false
            }
            responder = current.next
        }
    }

    /// Gibt frei, was die Fläche angehalten hat; hält eine andere Fläche dieselbe Geste an, ruht sie weiter.
    ///
    /// - Parameter view: Fläche.
    static func release(for view: UIView) {
        for case let gesture as UIGestureRecognizer in holders.keyEnumerator().allObjects {
            guard let views = holders.object(forKey: gesture), views.contains(view) else {
                continue
            }
            views.remove(view)
            if views.allObjects.isEmpty {
                holders.removeObject(forKey: gesture)
                gesture.isEnabled = true
            }
        }
    }
}

extension UIView {
    /// Schaltet die Zurück-Geste über der Inhaltsfläche der umgebenden Navigation für diese Fläche ein oder aus.
    ///
    /// - Parameter enabled: `true` = Geste erlaubt.
    func setContentPopGesture(enabled: Bool) {
        if enabled {
            ContentPopHold.release(for: self)
        } else {
            ContentPopHold.hold(for: self)
        }
    }
}
