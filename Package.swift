// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Aho-Corasick",
    platforms: [
        .iOS(.v15),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "AhoCorasick",
            targets: ["AhoCorasick"]
        )
    ],
    targets: [
        .target(
            name: "AhoCorasick",
            path: "Source",
            exclude: [
                "Info.plist",
                "Aho-Corasick-Swift.h"
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "AhoCorasickTests",
            dependencies: ["AhoCorasick"],
            path: "Tests",
            exclude: [
                "Info.plist",
                "CheckCocoaPodsQualityIndexes.rb"
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
