// swift-tools-version: 6.2
// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi

import PackageDescription

let package = Package(
    name: "spfk-testing",
    platforms: [.macOS(.v13), .iOS(.v16),],
    products: [
        .library(
            name: "SPFKTesting",
            targets: ["SPFKTesting",]
        ),
        .library(
            name: "SPFKBench",
            targets: ["SPFKBench",]
        ),
        .library(
            name: "SPFKTestWindows",
            targets: ["SPFKTestWindows",]
        ),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "SPFKTesting",
            dependencies: ["SPFKBench"],
            resources: [.process("Resources")],
        ),
        .target(
            name: "SPFKBench",
            dependencies: []
        ),
        .target(
            name: "SPFKTestWindows",
            dependencies: []
        ),
        .testTarget(
            name: "SPFKTestingTests",
            dependencies: [
                .targetItem(name: "SPFKTesting", condition: nil),
                .targetItem(name: "SPFKBench", condition: nil),
                .targetItem(name: "SPFKTestWindows", condition: nil),
            ]
        ),
    ]
)
