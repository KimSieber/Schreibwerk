// swift-tools-version: 6.2
//
//  Package.swift
//  SchreibwerkKern
//
//  Zweck: Paketbeschreibung des Kerns von Schreibwerk – Datenmodell,
//  Dateiformat, Ablage im Ordner und alle Regeln, die ohne Oberfläche
//  auskommen. Der Kern nutzt nur Foundation und CoreGraphics und ist
//  damit vollständig automatisch prüfbar. Das Datenschutz-Manifest des
//  Kerns (`PrivacyInfo.xcprivacy`) geht als Ressource mit.
//  `SchreibwerkKernTestSupport` enthält Hilfen, die nur Tests brauchen
//  (Nachbildung eines Dateianbieters); die App liefert es nicht mit.
//

import PackageDescription

let package = Package(
    name: "SchreibwerkKern",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SchreibwerkKern", targets: ["SchreibwerkKern"]),
    ],
    targets: [
        .target(name: "SchreibwerkKern", resources: [.copy("PrivacyInfo.xcprivacy")]),
        .target(name: "SchreibwerkKernTestSupport", dependencies: ["SchreibwerkKern"]),
        .testTarget(name: "SchreibwerkKernTests", dependencies: ["SchreibwerkKern", "SchreibwerkKernTestSupport"]),
    ]
)
