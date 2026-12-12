// swift-tools-version: 6.2
//
//  Package.swift
//  WerkDesign
//
//  Zweck: Paketbeschreibung des gemeinsamen Erscheinungsbilds der
//  „…werk“-Apps (Farben, Abstände, Rundungen, Bewegungen, Bausteine).
//  Das Paket enthält keine Texte und keine App-Logik.
//

import PackageDescription

let package = Package(
    name: "WerkDesign",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "WerkDesign", targets: ["WerkDesign"]),
    ],
    targets: [
        .target(name: "WerkDesign"),
        .testTarget(name: "WerkDesignTests", dependencies: ["WerkDesign"]),
    ]
)
