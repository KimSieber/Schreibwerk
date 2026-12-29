//
//  DemoContent.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 21.12.2026 (SW-10)
//  Geändert: 28.12.2026 (v0.6.2: Form mit Füllung auf Blatt und Whiteboard,
//  Notizzettel mit Handschrift, PDF-Dokument)
//
//  Zweck: Vorführinhalte für die Bildschirmfotos von Webseite und App
//  Store: acht Notizbücher, lose Notizen, ein Whiteboard, eine Mindmap,
//  ein PDF-Dokument, Ordner, Aufträge und ein Übungsstand – alles
//  erfunden, in der Sprache der Oberfläche. Der Text der Handschrift wird
//  von der echten Texterkennung gelesen, bevor die Bibliothek erscheint.
//
//  Verwendung: Startargument `-UITestStorage demo`. Es füllt den leeren
//  Ordner der Oberflächentests; an die Ablage des Nutzers kommt es nicht
//  heran. Nur in Debug-Bauten enthalten.
//
//  Abgrenzung: Aufnehmen der Bilder → WebseitenbilderTests und
//  Werkzeuge/Bilder/bilder_erzeugen.sh.
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern, WerkDesign,
//  DemoHand, DemoPicture, DemoBooklet, LibraryService, SearchIndexer,
//  BoardModel, MindPainter, PDFSource, PDFFiles, ErrorText.
//

#if DEBUG
import PencilKit
import SchreibwerkKern
import UIKit
import WerkDesign

/// Füllt eine leere Ablage mit Vorführinhalten.
struct DemoContent {
    /// Wert des Startarguments `-UITestStorage`, der die Vorführinhalte anlegt.
    static let mode = "demo"

    /// Stifte der Vorführinhalte; dieselben liegen in der Stiftleiste.
    enum Pens {
        /// Füller, Blau.
        static let ink = PenPreset(kind: .fountainPen, colorHex: "#1F3F86", width: 0.1)
        /// Füller, Blau, kräftiger (Überschriften).
        static let title = PenPreset(kind: .fountainPen, colorHex: "#1F3F86", width: 0.24)
        /// Fineliner, Grün.
        static let green = PenPreset(kind: .fineliner, colorHex: "#1D7F5F", width: 0.2)
        /// Fineliner, Rot.
        static let coral = PenPreset(kind: .fineliner, colorHex: "#D85A30", width: 0.2)
        /// Fineliner, Gelb-Orange.
        static let amber = PenPreset(kind: .fineliner, colorHex: "#E0901C", width: 0.2)
        /// Fineliner, Violett.
        static let purple = PenPreset(kind: .fineliner, colorHex: "#7F77DD", width: 0.2)
        /// Textmarker, Gelb.
        static let marker = PenPreset(kind: .highlighter, colorHex: "#F5D90A", width: 0.6)
        /// Textmarker, Gelb, breiter (für große Schrift).
        static let broadMarker = PenPreset(kind: .highlighter, colorHex: "#F5D90A", width: 0.9)
        /// Textmarker, Grün.
        static let mint = PenPreset(kind: .highlighter, colorHex: "#7FD8B4", width: 0.6)
    }

    /// Ablage, die gefüllt wird.
    let service: LibraryService
    /// Einstellungen des Geräts.
    let defaults: UserDefaults
    /// `true` für deutsche Inhalte, sonst englische.
    let isGerman: Bool
    /// Breite des Bildschirms auf dem iPhone in Punkt; `nil` auf dem iPad. Danach richtet sich der Ausschnitt der Flächen.
    let phoneWidth: CGFloat?
    /// Zeitpunkt, auf den sich alle Angaben beziehen.
    let now: Date

    /// `true` für die Anordnung im Hochformat des iPhones.
    private var isPhone: Bool {
        phoneWidth != nil
    }

    /// Zoomstufe, mit der eine Fläche in die Breite des iPhones passt.
    private var phoneZoom: Double {
        0.6 * Double(phoneWidth ?? 440) / 440
    }

    /// Prüft, ob die Startargumente Vorführinhalte verlangen.
    ///
    /// - Parameter arguments: Startargumente, soweit sie wirken dürfen.
    /// - Returns: `true` bei `-UITestStorage demo`.
    static func isRequested(_ arguments: TestArguments) -> Bool {
        arguments.value(of: StorageLocationResolver.uiTestArgument) == mode
    }

    /// Füllt eine Ablage, wenn die Startargumente es verlangen – in der Sprache der Oberfläche und passend zum Gerät.
    ///
    /// - Parameters:
    ///   - arguments: Startargumente, soweit sie wirken dürfen.
    ///   - service: Ablage der Oberflächentests.
    ///   - defaults: Einstellungen des Geräts.
    /// - Returns: Meldung, wenn das Füllen fehlschlug, sonst `nil`.
    static func fillIfRequested(_ arguments: TestArguments, service: LibraryService, defaults: UserDefaults) async -> String? {
        guard isRequested(arguments) else {
            return nil
        }
        let screen = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen }.first
        let content = DemoContent(
            service: service, defaults: defaults, isGerman: SketchResources.languageCode == "de",
            phoneWidth: UIDevice.current.userInterfaceIdiom == .phone ? screen?.bounds.width ?? 440 : nil, now: Date()
        )
        do {
            try await content.fill()
            return nil
        } catch {
            return ErrorText.message(for: error)
        }
    }

    /// Wählt den Text in der Sprache der Inhalte.
    ///
    /// - Parameters:
    ///   - german: deutscher Text.
    ///   - english: englischer Text.
    /// - Returns: Text.
    nonisolated private func text(_ german: String, _ english: String) -> String {
        isGerman ? german : english
    }

    /// Zeitpunkt vor oder nach dem Bezugszeitpunkt.
    ///
    /// - Parameters:
    ///   - days: Tage; negativ für die Vergangenheit.
    ///   - minutes: zusätzliche Minuten.
    /// - Returns: Zeitpunkt.
    nonisolated private func date(_ days: Int, minutes: Int = 0) -> Date {
        now.addingTimeInterval(TimeInterval(days * 86_400 + minutes * 60))
    }

    /// Kalendertag vor oder nach dem Bezugszeitpunkt.
    ///
    /// - Parameter days: Tage.
    /// - Returns: Kalendertag.
    nonisolated private func day(_ days: Int) -> CalendarDay {
        CalendarDay(date(days), calendar: .current)
    }

    /// Legt alle Inhalte an und lässt die Texterkennung laufen.
    ///
    /// - Throws: Fehler des Dateisystems.
    func fill() async throws {
        _ = try await service.perform { try $0.prepare(now: now) }
        setUpTools()
        let folders = try await makeFolders()
        try await makeNotebooks(folders)
        try await makeLooseNotes(folders)
        try await makeDocument(folders[0])
        try await makeWhiteboard(folders[0])
        try await makeMindmap(folders[2])
        try await service.perform { store in
            for (id, count) in [("gluehbirne", 3), ("haus", 1), ("sonne", 2), ("baum", 2), ("herz", 1), ("lupe", 1)] {
                for index in 0 ..< count {
                    _ = try store.markPracticed(id, now: date(-index - 1))
                }
            }
        }
        for note in try await service.perform({ try $0.loadLibrary().notes }) {
            if note.kind.isBoard {
                await SearchIndexer.indexMissingTiles(of: note.id, service: service)
                await SearchIndexer.indexMissingNodes(of: note.id, service: service)
            } else if note.kind.hasPages {
                await SearchIndexer.indexMissingPages(of: note, service: service)
            }
        }
    }

    /// Legt die Stiftleiste fest und blendet auf dem iPhone die kleine Übersicht aus.
    private func setUpTools() {
        var tools = ToolboxState.standard()
        tools.pens = [Pens.title, Pens.green, Pens.coral, Pens.amber, Pens.marker]
        tools.selectedPenID = Pens.title.id
        tools.isFingerDrawingOn = false
        defaults.set(tools.encoded(), forKey: ToolboxStore.key)
        defaults.set(!isPhone, forKey: BoardEditorView.minimapKey)
    }

    // MARK: - Bibliothek

    /// Legt die drei Ordner an.
    ///
    /// - Returns: Kennungen in der Reihenfolge Haus und Garten, Schule, Unterwegs.
    /// - Throws: Fehler des Dateisystems.
    private func makeFolders() async throws -> [UUID] {
        let folders = [
            (text("Haus und Garten", "House and garden"), WerkSwatch.green), (text("Schule", "School"), .purple),
            (text("Unterwegs", "On the road"), .coral),
        ].map { LibraryFolder(name: $0.0, colorHex: $0.1.rawValue, createdAt: date(-90), modifiedAt: date(-90)) }
        try await service.perform { store in try folders.forEach(store.saveFolder) }
        return folders.map(\.id)
    }

    /// Legt die acht Notizbücher an, das erste mit beschriebenen Seiten und Aufträgen.
    ///
    /// - Parameter folders: Kennungen der Ordner.
    /// - Throws: Fehler des Dateisystems.
    private func makeNotebooks(_ folders: [UUID]) async throws {
        let books: [(name: String, color: WerkSwatch, pages: Int, folder: UUID?)] = [
            (text("Garten", "Garden"), .green, 12, folders[0]), (text("Reisen", "Trips"), .navy, 28, folders[2]),
            (text("Rezepte", "Recipes"), .coral, 24, folders[0]), (text("Physik", "Physics"), .purple, 36, folders[1]),
            (text("Lesen", "Reading"), .magenta, 19, folders[1]), (text("Ideen", "Ideas"), .amber, 14, nil),
            (text("Hausbau", "Building"), .teal, 23, folders[0]), (text("Skizzen", "Sketches"), .slate, 31, nil),
        ]
        for (index, book) in books.enumerated() {
            let changed = date(-index, minutes: -12)
            let paper = PaperSettings(style: index == 0 ? .squared : .lined, format: .a4Portrait)
            let pages = (0 ..< book.pages).map { _ in PageMetadata(paper: paper, createdAt: date(-30), modifiedAt: date(-30)) }
            let note = NoteMetadata(
                kind: .notebook, title: book.name, coverColorHex: book.color.rawValue, folderID: book.folder, createdAt: date(-60),
                modifiedAt: changed, pageIDs: pages.map(\.id), defaultPaper: paper
            )
            try await service.perform { store in
                try pages.forEach { try store.savePage($0, noteID: note.id) }
                try store.saveNote(note)
            }
            if index == 0 {
                try await writeGarden(note, changed: changed)
            } else if index == 1 {
                let cover = DemoPicture.mountains()
                try await service.perform { try $0.saveCoverImage(cover, noteID: note.id) }
            }
        }
    }

    /// Legt drei lose Notizen an.
    ///
    /// - Parameter folders: Kennungen der Ordner.
    /// - Throws: Fehler des Dateisystems.
    private func makeLooseNotes(_ folders: [UUID]) async throws {
        let notes: [(title: String, lines: [String], symbol: String, folder: UUID?)] = [
            (text("Einkauf", "Shopping"), isGerman ? ["Einkauf", "Brot und Käse", "Tomaten", "Kaffee", "Blumenerde"] : ["Shopping", "Bread and cheese", "Tomatoes", "Coffee", "Potting soil"], "tasse", nil),
            (text("Lernplan", "Study plan"), isGerman ? ["Lernplan", "Mo: Optik", "Mi: Aufgaben 1 bis 8", "Fr: Wiederholung"] : ["Study plan", "Mon: optics", "Wed: problems 1 to 8", "Fri: review"], "buch", folders[1]),
            (text("Packliste", "Packing list"), isGerman ? ["Packliste", "Karte und Kompass", "Regenjacke", "Trinkflasche"] : ["Packing list", "Map and compass", "Rain jacket", "Water bottle"], "ortsmarke", folders[2]),
        ]
        for (index, item) in notes.enumerated() {
            let changed = date(-10 - index)
            var hand = DemoHand(seed: UInt64(40 + index), start: changed)
            hand.line([CGPoint(x: 48, y: 78), CGPoint(x: 60 + DemoHand.width(of: item.lines[0], height: 34), y: 78)], pen: Pens.broadMarker)
            for (row, line) in item.lines.enumerated() {
                hand.write(line, at: CGPoint(x: 54, y: row == 0 ? 90 : 120 + CGFloat(row) * 58), height: row == 0 ? 34 : 24, pen: Pens.title)
            }
            hand.symbol(item.symbol, in: CGRect(x: 330, y: 400, width: 200, height: 200), pen: Pens.coral)
            let ink = hand.drawing.dataRepresentation()
            let note = try await service.perform { store -> NoteMetadata in
                let note = try store.createNote(
                    kind: .looseNote, title: item.title, coverColorHex: WerkSwatch.blue.rawValue, folderID: item.folder, now: changed
                )
                try store.saveDrawing(ink, noteID: note.id, pageID: note.pageIDs[0])
                return note
            }
            await PreviewRefresher.refresh(note, service: service, limit: 1)
        }
    }

    /// Legt das PDF-Dokument „Kräuterfibel“ an. Die App zeichnet die Datei selbst (`DemoBooklet`).
    ///
    /// - Parameter folder: Ordner.
    /// - Throws: Fehler des Dateisystems oder beim Lesen der eben gezeichneten Datei.
    private func makeDocument(_ folder: UUID) async throws {
        let changed = date(-1, minutes: -40)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
        try DemoBooklet.data(isGerman: isGerman).write(to: file, options: .atomic)
        defer {
            // Die Zwischendatei liegt im temporären Ordner; bleibt sie liegen, räumt das System sie weg.
            try? FileManager.default.removeItem(at: file)
        }
        let preview = try await PDFSource(url: file).preview(longestSide: PDFLibrary.previewSide)
        let title = DemoBooklet.title(isGerman: isGerman)
        _ = try await service.perform { store in
            try store.createPDF(from: file, preview: preview, title: title, coverColorHex: WerkSwatch.teal.rawValue, folderID: folder, now: changed)
        }
    }

    // MARK: - Notizbuch „Garten“

    /// Rahmen des gezeichneten Beets auf der Seite „Kräuterbeet“; dahinter liegt eine Form mit Füllung.
    private static let bedFrame = CGRect(x: 336, y: 132, width: 216, height: 116)

    /// Beschreibt die Seiten des Gartenbuchs, legt seine Aufträge an und merkt Seite 3 als zuletzt gezeigte.
    ///
    /// Auf Seite 3 liegen außerdem eine Form mit Füllung hinter dem gezeichneten Beet und ein Notizzettel mit Handschrift.
    ///
    /// - Parameters:
    ///   - note: Notizbuch.
    ///   - changed: Zeitpunkt der letzten Änderung.
    /// - Throws: Fehler des Dateisystems.
    private func writeGarden(_ note: NoteMetadata, changed: Date) async throws {
        let herbs = herbBed(changed).dataRepresentation()
        let boards = plainPage(
            text("Hochbeet", "Raised bed"), [text("Bretter zuschneiden lassen", "Have the boards cut"), text("Folie innen antackern", "Staple the liner inside")],
            symbol: "wuerfel", seed: 5, changed: changed
        ).dataRepresentation()
        let compost = plainPage(
            text("Kompost", "Compost"), [text("Im Januar umsetzen", "Turn it in January"), text("Laub untermischen", "Mix in some leaves")],
            symbol: "kreispfeil", seed: 7, changed: changed
        ).dataRepresentation()
        let picture = DemoPicture.herbs()
        let caption = text(
            "Kräutererde: 2 Teile Gartenerde, 1 Teil Sand, 1 Teil Kompost. Nach dem Einpflanzen gut angießen.",
            "Herb soil: 2 parts garden soil, 1 part sand, 1 part compost. Water well after planting."
        )
        let bed = Self.bedFrame
        let fill = PageElement.shape(
            frame: PageFrame(x: bed.minX, y: bed.minY, width: bed.width, height: bed.height),
            style: ShapeLook(outline: .rectangle, fillHex: Pens.mint.colorHex, fillOpacity: ShapeLook.opacities[1], lineHex: nil, createdAt: changed)
        )
        // Oben neben der Überschrift: Im Querformat zeigt das iPad nur die obere Hälfte des Blatts.
        let slip = StickyNote(frame: PageFrame(x: 318, y: 8, width: 142, height: 80), color: .yellow, createdAt: changed)
        let memo = slipInk(changed).dataRepresentation()
        try await service.perform { store in
            let ids = note.pageIDs
            try store.saveDrawing(herbs, noteID: note.id, pageID: ids[2])
            try store.saveDrawing(boards, noteID: note.id, pageID: ids[4])
            try store.saveDrawing(compost, noteID: note.id, pageID: ids[6])
            var page = try store.loadPage(noteID: note.id, pageID: ids[2])
            let name = try store.addAttachment(picture, fileExtension: "jpg", noteID: note.id)
            page.elements = [
                fill,
                .image(frame: PageFrame(x: 372, y: 430, width: 176, height: 176), attachment: name),
                .text(frame: PageFrame(x: 366, y: 618, width: 190, height: 110), text: caption, fontSize: 13),
            ]
            page.modifiedAt = changed
            try store.savePage(page, noteID: note.id)
            try store.saveSlip(slip, noteID: note.id, pageID: ids[2])
            // Der Zettel ist neu: Es gibt keinen abweichenden Stand, der zusammenzuführen wäre. Verlangt wird die Angabe trotzdem;
            // `Optional.some` reicht unverändert durch und braucht keine eigene Funktion, die nie liefe.
            try store.saveSlipInk(memo, replacing: nil, merge: Optional.some, id: slip.id, noteID: note.id, pageID: ids[2])
            for (index, assignment) in gardenAssignments().enumerated() {
                try store.saveAssignment(assignment, noteID: note.id, pageID: ids[index < 4 ? 2 : (index == 4 ? 6 : 4)])
            }
        }
        defaults.set(RememberedPage.page(id: note.pageIDs[2], index: 2).text, forKey: PageMemory.key(for: note.id))
    }

    /// Schreibt den Notizzettel der Seite „Kräuterbeet“, in Koordinaten des Zettels.
    ///
    /// - Parameter changed: Zeitpunkt des Schreibens.
    /// - Returns: Zeichnung.
    private func slipInk(_ changed: Date) -> PKDrawing {
        var hand = DemoHand(seed: 9, start: changed)
        hand.write(text("Nicht vergessen:", "Don't forget:"), at: CGPoint(x: 12, y: 42), height: 12, pen: Pens.coral)
        hand.write(text("Samstag gießen!", "water Saturday!"), at: CGPoint(x: 12, y: 68), height: 12, pen: Pens.ink)
        return hand.drawing
    }

    /// Aufträge des Gartenbuchs: vier auf Seite 3, danach je einer auf Seite 7 und 5.
    ///
    /// - Returns: Aufträge in dieser Reihenfolge.
    nonisolated private func gardenAssignments() -> [Assignment] {
        var soil = Assignment(
            kind: .delegation, y: 137, createdAt: date(-6), dueDay: day(-1), note: text("Erde und Kies liefern", "Deliver soil and gravel"),
            recipient: text("Gärtnerei", "Nursery")
        )
        soil.complete(note: "", now: date(-1))
        var frame = Assignment(
            kind: .own, y: 163, createdAt: date(-6), dueDay: day(-2), note: text("Rahmen zusägen (4 Bretter)", "Cut the frame (4 boards)")
        )
        frame.complete(note: "", now: date(-2))
        return [
            soil, frame,
            Assignment(kind: .own, y: 189, createdAt: date(-5), dueDay: day(1), note: text("Setzlinge abholen", "Pick up the seedlings")),
            Assignment(kind: .own, y: 280, createdAt: date(-4), dueDay: day(2), note: text("Tropfschlauch anschließen", "Connect the drip hose")),
            Assignment(kind: .own, y: 100, createdAt: date(-3), dueDay: day(18), note: text("Kompost umsetzen", "Turn the compost")),
            Assignment(
                kind: .delegation, y: 100, createdAt: date(-3), dueDay: day(14), note: text("Bretter für das Hochbeet zuschneiden", "Cut the boards for the raised bed"),
                recipient: text("Schreinerei", "Carpenter")
            ),
        ]
    }

    /// Schreibt eine schlichte Seite: Überschrift, Zeilen und eine Zeichnung.
    ///
    /// - Parameters:
    ///   - heading: Überschrift.
    ///   - lines: Zeilen.
    ///   - symbol: Kennung der Vorlage.
    ///   - seed: Beginn der Zufallsfolge.
    ///   - changed: Zeitpunkt des Schreibens.
    /// - Returns: Zeichnung.
    private func plainPage(_ heading: String, _ lines: [String], symbol: String, seed: UInt64, changed: Date) -> PKDrawing {
        var hand = DemoHand(seed: seed, start: changed)
        hand.write(heading, at: CGPoint(x: 54, y: 56), height: 20, pen: Pens.title)
        for (row, line) in lines.enumerated() {
            hand.write(line, at: CGPoint(x: 54, y: 104 + CGFloat(row) * 28), height: 12, pen: Pens.ink)
        }
        hand.symbol(symbol, in: CGRect(x: 380, y: 60, width: 130, height: 130), pen: Pens.green)
        return hand.drawing
    }

    /// Schreibt die Seite „Kräuterbeet“: Handschrift in mehreren Stiften, Textmarker, Formen und Symbole.
    ///
    /// - Parameter changed: Zeitpunkt des Schreibens.
    /// - Returns: Zeichnung.
    private func herbBed(_ changed: Date) -> PKDrawing {
        var hand = DemoHand(seed: 3, start: changed)
        let heading = text("Kräuterbeet im Hof", "Herb bed in the yard")
        let back = text("Rosmarin nach hinten!", "Rosemary at the back!")
        hand.line([CGPoint(x: 50, y: 46), CGPoint(x: 56 + DemoHand.width(of: heading, height: 20), y: 46)], pen: Pens.marker)
        hand.line([CGPoint(x: 50, y: 225), CGPoint(x: 56 + DemoHand.width(of: back, height: 12.5), y: 225)], pen: Pens.mint)
        hand.write(heading, at: CGPoint(x: 52, y: 54), height: 20, pen: Pens.title)
        hand.write(text("Fläche: 2,40 m × 1,20 m", "Area: 2.40 m × 1.20 m"), at: CGPoint(x: 52, y: 86), height: 12, pen: Pens.ink)
        hand.write(
            text("Sonne ab 10 Uhr, Wasser vom Regenfass", "Sun from 10 am, water from the rain barrel"), at: CGPoint(x: 52, y: 111), height: 12, pen: Pens.ink
        )
        hand.symbol("sonne", in: CGRect(x: 466, y: 18, width: 82, height: 82), pen: Pens.amber)
        let tasks = [
            text("Erde und Kies besorgen", "Get soil and gravel"), text("Rahmen zusägen (4 Bretter)", "Cut the frame (4 boards)"),
            text("Setzlinge abholen", "Pick up the seedlings"),
        ]
        for (row, task) in tasks.enumerated() {
            let y = 143 + CGFloat(row) * 26
            hand.rectangle(CGRect(x: 54, y: y - 11, width: 12, height: 12), pen: Pens.ink)
            if row < 2 {
                hand.symbol("haken", in: CGRect(x: 52, y: y - 17, width: 21, height: 21), pen: Pens.green)
            }
            hand.write(task, at: CGPoint(x: 78, y: y), height: 12, pen: Pens.ink)
        }
        hand.write(back, at: CGPoint(x: 54, y: 231), height: 12.5, pen: Pens.green)
        drawBed(&hand)
        hand.symbol("gluehbirne", in: CGRect(x: 46, y: 252, width: 56, height: 56), pen: Pens.amber)
        hand.write(text("Regenfass mit Tropfschlauch", "Connect the rain barrel to a"), at: CGPoint(x: 112, y: 280), height: 12, pen: Pens.ink)
        hand.write(text("verbinden, spart das Gießen", "drip hose, saves watering"), at: CGPoint(x: 112, y: 304), height: 12, pen: Pens.ink)
        writeCare(&hand)
        return hand.drawing
    }

    /// Zeichnet das Beet mit drei Feldern und seinem Maß.
    ///
    /// - Parameter hand: Blatt.
    private func drawBed(_ hand: inout DemoHand) {
        let bed = Self.bedFrame
        hand.rectangle(bed, pen: Pens.title)
        for (index, name) in [text("Thymian", "Thyme"), text("Salbei", "Sage"), text("Minze", "Mint")].enumerated() {
            let left = bed.minX + CGFloat(index) * 72
            if index > 0 {
                hand.line([CGPoint(x: left, y: bed.minY), CGPoint(x: left, y: bed.maxY)], pen: Pens.title)
            }
            let width = DemoHand.width(of: name, height: 10)
            hand.write(name, at: CGPoint(x: left + (72 - width) / 2, y: bed.minY + 24), height: 10, pen: Pens.ink)
            hand.symbol("baum", in: CGRect(x: left + 9, y: bed.minY + 40, width: 54, height: 66), pen: Pens.green)
        }
        let y = bed.maxY + 16
        hand.line([CGPoint(x: bed.minX, y: y), CGPoint(x: bed.maxX, y: y)], pen: Pens.coral)
        for x in [bed.minX, bed.maxX] {
            hand.line([CGPoint(x: x, y: y - 6), CGPoint(x: x, y: y + 6)], pen: Pens.coral)
        }
        hand.write(text("2,40 m", "2.40 m"), at: CGPoint(x: bed.midX - 20, y: y + 20), height: 11, pen: Pens.coral)
    }

    /// Schreibt die untere Hälfte der Seite: Pflege der Kräuter.
    ///
    /// - Parameter hand: Blatt.
    private func writeCare(_ hand: inout DemoHand) {
        let heading = text("Pflege im Frühling", "Care in spring")
        hand.line([CGPoint(x: 50, y: 402), CGPoint(x: 56 + DemoHand.width(of: heading, height: 16), y: 402)], pen: Pens.marker)
        hand.write(heading, at: CGPoint(x: 52, y: 410), height: 16, pen: Pens.title)
        let lines = isGerman
            ? ["März: Salbei schneiden", "April: Minze teilen", "Mai: Thymian düngen", "Alle zwei Wochen jäten"]
            : ["March: prune the sage", "April: divide the mint", "May: feed the thyme", "Weed every two weeks"]
        for (row, line) in lines.enumerated() {
            let y = 446 + CGFloat(row) * 28
            hand.symbol("pfeilrechts", in: CGRect(x: 50, y: y - 16, width: 24, height: 24), pen: Pens.coral)
            hand.write(line, at: CGPoint(x: 84, y: y), height: 12, pen: Pens.ink)
        }
        hand.symbol("tasse", in: CGRect(x: 60, y: 590, width: 96, height: 96), pen: Pens.coral)
        hand.write(text("Minze für Tee", "Mint for tea,"), at: CGPoint(x: 172, y: 636), height: 12, pen: Pens.green)
        hand.write(text("im Schatten trocknen", "dry it in the shade"), at: CGPoint(x: 172, y: 662), height: 12, pen: Pens.green)
        hand.symbol("wellenstrich", in: CGRect(x: 172, y: 640, width: 130, height: 60), pen: Pens.green)
    }

    // MARK: - Whiteboard und Mindmap

    /// Legt das Whiteboard „Werkstatt“ an; hinter der Einkaufsliste liegt eine Form mit Füllung.
    ///
    /// - Parameter folder: Ordner.
    /// - Throws: Fehler des Dateisystems.
    private func makeWhiteboard(_ folder: UUID) async throws {
        let changed = date(-8)
        var hand = DemoHand(seed: 11, start: changed)
        hand.offset = onPhone(x: 280, y: -80)
        hand.symbol("sprechblase", in: CGRect(x: -620, y: -400, width: 330, height: 330), pen: Pens.title)
        let question = text("Was fehlt uns?", "What's missing?")
        hand.write(question, at: CGPoint(x: -455 - DemoHand.width(of: question, height: 26) / 2, y: -258), height: 26, pen: Pens.title)
        hand.offset = onPhone(x: 280, y: -50)
        hand.symbol("winken", in: CGRect(x: -610, y: -40, width: 220, height: 220), pen: Pens.title)
        hand.offset = onPhone(x: 130, y: 130)
        hand.symbol("gruppe", in: CGRect(x: -400, y: -20, width: 220, height: 220), pen: Pens.title)
        hand.offset = onPhone(x: 70, y: 60)
        hand.symbol("pfeilrechts", in: CGRect(x: -230, y: -250, width: 150, height: 150), pen: Pens.coral)
        hand.offset = onPhone(x: 0, y: 240)
        hand.symbol("haftnotiz", in: CGRect(x: -58, y: -390, width: 400, height: 400), pen: Pens.title)
        let shelf = text("Regal für Holz", "Rack for wood")
        hand.line([CGPoint(x: 8, y: -299), CGPoint(x: 18 + DemoHand.width(of: shelf, height: 27), y: -299)], pen: Pens.broadMarker)
        hand.write(shelf, at: CGPoint(x: 12, y: -288), height: 27, pen: Pens.title)
        for (row, item) in [text("Licht", "Light"), text("Werkbank", "Workbench"), text("Haken", "Hooks")].enumerated() {
            let y = -232 + CGFloat(row) * 54
            hand.symbol("kaestchen", in: CGRect(x: 6, y: y - 32, width: 44, height: 44), pen: Pens.green)
            hand.write(item, at: CGPoint(x: 64, y: y), height: 24, pen: Pens.title)
        }
        hand.offset = onPhone(x: -280, y: -70)
        hand.symbol("gluehbirne", in: CGRect(x: 370, y: -400, width: 200, height: 200), pen: Pens.amber)
        hand.offset = onPhone(x: -690, y: 460)
        hand.symbol("uhr", in: CGRect(x: 390, y: -150, width: 160, height: 160), pen: Pens.purple)
        let deadline = text("bis Freitag", "by Friday")
        hand.write(deadline, at: CGPoint(x: 470 - DemoHand.width(of: deadline, height: 24) / 2, y: 50), height: 24, pen: Pens.purple)
        hand.offset = onPhone(x: 0, y: 250)
        hand.symbol("banner", in: CGRect(x: -58, y: 40, width: 330, height: 330), pen: Pens.green)
        let start = text("los geht's", "let's go")
        hand.write(start, at: CGPoint(x: 107 - DemoHand.width(of: start, height: 26) / 2, y: 194), height: 26, pen: Pens.green)
        let list = text("Einkaufsliste\n• 6 Bretter, 200 × 20 cm\n• 12 Winkel, 40 Schrauben\n• Leuchte für die Werkbank", "Shopping list\n• 6 boards, 200 × 20 cm\n• 12 brackets, 40 screws\n• Lamp for the workbench")
        let place = onPhone(x: 280, y: 335)
        let element = PageElement.text(frame: PageFrame(x: -600 + place.x, y: 220 + place.y, width: 330, height: 124), text: list, fontSize: 20)
        let card = PageElement.shape(
            frame: PageFrame(x: -616 + place.x, y: 206 + place.y, width: 362, height: 152),
            style: ShapeLook(
                outline: .rectangle, fillHex: Pens.marker.colorHex, fillOpacity: ShapeLook.opacities[0], lineHex: Pens.amber.colorHex,
                lineWidth: ShapeLook.lineWidths[0], createdAt: changed
            )
        )
        let tiles = tileData(hand.strokes)
        let board = try await service.perform { store -> NoteMetadata in
            let board = try store.createBoard(
                title: text("Werkstatt", "Garage"), coverColorHex: WerkSwatch.teal.rawValue, background: .dotted, folderID: folder, now: changed
            )
            try store.saveBoardElement(BoardElement(element: element, modifiedAt: changed), boardID: board.id)
            try store.saveBoardElement(BoardElement(element: card, modifiedAt: changed), boardID: board.id)
            try tiles.forEach { try store.saveTile($0.data, summary: $0.summary, boardID: board.id, tile: $0.tile) }
            return board
        }
        remember(isPhone ? BoardCamera(center: CGPoint(x: -5, y: 140), zoom: phoneZoom) : BoardCamera(center: CGPoint(x: -10, y: -58), zoom: 1), for: board.id)
        try await savePreview(board.id)
    }

    /// Verschiebung eines Teils des Whiteboards auf dem iPhone: Dort stehen die Teile untereinander.
    ///
    /// - Parameters:
    ///   - x: Verschiebung nach rechts.
    ///   - y: Verschiebung nach unten.
    /// - Returns: Verschiebung; auf dem iPad keine.
    private func onPhone(x: CGFloat, y: CGFloat) -> CGPoint {
        isPhone ? CGPoint(x: x, y: y) : .zero
    }

    /// Legt die Mindmap „Reiseplan“ an. Auf dem iPhone stehen alle Äste rechts untereinander, damit sie ins Hochformat passen.
    ///
    /// - Parameter folder: Ordner.
    /// - Throws: Fehler des Dateisystems.
    private func makeMindmap(_ folder: UUID) async throws {
        let changed = date(-9)
        let board = try await service.perform { store in
            try store.createMindmap(
                title: text("Wanderwoche", "Hiking week"), coverColorHex: WerkSwatch.navy.rawValue, background: .dotted, folderID: folder, now: changed
            )
        }
        let branches: [(name: String, color: WerkSwatch, children: [String])] = [
            (text("Strecke", "Route"), .coral, [text("5 Etappen", "5 stages"), text("Karte laden", "Get the map")]),
            (text("Unterkunft", "Lodging"), .teal, [text("Hütte am See", "Hut by the lake"), text("Zelt als Reserve", "Tent as backup")]),
            (text("Packliste", "Packing list"), .purple, [text("Regenjacke", "Rain jacket"), text("Erste Hilfe", "First aid")]),
            (text("Anreise", "Getting there"), .blue, [text("Zug ab 8:14 Uhr", "Train at 8:14"), text("Bus ins Tal", "Bus to the valley")]),
            (text("Kosten", "Costs"), .amber, [text("Hütten 240 €", "Huts 240 €"), text("Bahn 78 €", "Train 78 €")]),
        ]
        var nodes: [MindNode] = []
        for (index, branch) in branches.enumerated() {
            var parent = MindNode(parentID: board.id, order: Double(index), text: branch.name, colorHex: branch.color.rawValue, modifiedAt: changed)
            parent.position = isPhone ? MindVector(x: 230, y: [-370, -150, 70, 215, 360][index]) : nil
            nodes.append(parent)
            nodes += branch.children.enumerated().map { MindNode(parentID: parent.id, order: Double($0.offset), text: $0.element, modifiedAt: changed) }
        }
        // Der erste Unterpunkt der Strecke ist geschrieben statt getippt, der erste der Unterkunft trägt ein Bild.
        var hand = DemoHand(seed: 21, start: changed)
        hand.write(nodes[1].text, at: CGPoint(x: 10, y: 40), height: 24, pen: Pens.coral)
        nodes[1].text = ""
        nodes[1].inkSize = MindVector(MindPainter.inkDisplaySize(for: hand.drawing.bounds.size))
        let picture = DemoPicture.mountains()
        let tree = MindTree(rootID: board.id, title: board.title, nodes: nodes, now: changed)
        let sizes = MindPainter.sizes(of: tree, imageSizes: [nodes[4].id: MindPainter.imageDisplaySize(for: CGSize(width: 960, height: 640))])
        let area = MindLayout(tree: tree, sizes: sizes).bounds ?? .zero
        let tiles = tileData(mindInk(around: area, changed: changed))
        let ink = hand.drawing.dataRepresentation()
        let saved = nodes
        try await service.perform { store in
            try saved.forEach { try store.saveMindNode($0, boardID: board.id) }
            try store.saveMindInk(ink, nodeID: saved[1].id, boardID: board.id)
            try store.saveMindImage(picture, nodeID: saved[4].id, boardID: board.id)
            try tiles.forEach { try store.saveTile($0.data, summary: $0.summary, boardID: board.id, tile: $0.tile) }
            _ = try store.updateNote(board.id, now: changed) { $0.title = text("Reiseplan", "Trip plan") }
        }
        remember(isPhone ? BoardCamera(center: CGPoint(x: area.midX - 5, y: area.midY - 20), zoom: phoneZoom) : BoardCamera(center: CGPoint(x: area.midX, y: area.midY - 48), zoom: 1.15), for: board.id)
        try await savePreview(board.id)
    }

    /// Handschrift und Symbole neben den Knoten der Mindmap.
    ///
    /// - Parameters:
    ///   - area: von den Knoten belegter Bereich.
    ///   - changed: Zeitpunkt des Schreibens.
    /// - Returns: Striche.
    private func mindInk(around area: CGRect, changed: Date) -> [PKStroke] {
        var hand = DemoHand(seed: 22, start: changed)
        hand.symbol("ortsmarke", in: CGRect(x: -50, y: -190, width: 100, height: 100), pen: Pens.coral)
        let weather = text("Wetter prüfen!", "Check the weather!")
        // Rechts der Mitte: Eine Zeile über einer Kachelgrenze liest die Texterkennung in zwei Teilen.
        hand.write(weather, at: CGPoint(x: 12, y: area.minY - 66), height: 24, pen: Pens.title)
        hand.symbol("wolke", in: CGRect(x: -124, y: area.minY - 134, width: 116, height: 116), pen: Pens.title)
        hand.symbol("fahne", in: CGRect(x: -40, y: 50, width: 100, height: 100), pen: Pens.amber)
        return hand.strokes
    }

    /// Teilt Striche auf die Kacheln einer Fläche auf.
    ///
    /// - Parameter strokes: Striche in Koordinaten der Fläche.
    /// - Returns: je Kachel ihre Zeichnung und Angaben.
    private func tileData(_ strokes: [PKStroke]) -> [(tile: TileID, data: Data, summary: TileSummary)] {
        BoardInk.byTile(strokes).compactMap { tile, content in
            BoardInk.summary(of: content).map { (tile, PKDrawing(strokes: content).dataRepresentation(), $0) }
        }
    }

    /// Merkt den Ausschnitt, mit dem sich eine Fläche öffnet.
    ///
    /// - Parameters:
    ///   - camera: Ausschnitt.
    ///   - boardID: Kennung der Fläche.
    private func remember(_ camera: BoardCamera, for boardID: UUID) {
        defaults.set(camera.text, forKey: PageMemory.key(for: boardID))
    }

    /// Zeichnet das Vorschaubild einer Fläche für die Bibliothek.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    private func savePreview(_ boardID: UUID) async throws {
        let model = BoardModel(boardID: boardID, service: service, defaults: defaults)
        await model.open()
        let data = await model.renderInput().flatMap(BoardRenderer.previewData)
        model.stopWatching()
        if let data {
            try await service.perform { try $0.saveBoardPreview(data, boardID: boardID) }
        }
    }
}
#endif
