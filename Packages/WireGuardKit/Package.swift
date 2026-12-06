// swift-tools-version: 5.9
//
// WireGuardKit, vendored from wireguard-apple (https://git.zx2c4.com/wireguard-apple,
// tag 1.0.16-27, MIT). The upstream manifest declares tools-version 5.3 and
// needs an external Go build step at build time; this copy instead links a
// prebuilt wireguard-go bridge (WireGuardKitGo.xcframework), built by
// scripts/build-wireguard-go.sh at the repo root.
//
// Linked only into the Packet Tunnel extension.

import PackageDescription

let package = Package(
    name: "WireGuardKit",
    platforms: [
        .iOS("16.0"), .macOS("13.0"),
    ],
    products: [
        .library(name: "WireGuardKit", targets: ["WireGuardKit"]),
    ],
    targets: [
        .target(
            name: "WireGuardKit",
            dependencies: ["WireGuardKitGo", "WireGuardKitC"],
            exclude: ["COPYING"]
        ),
        .target(
            name: "WireGuardKitC",
            exclude: ["COPYING"],
            publicHeadersPath: "."
        ),
        // libwg-go.a + wireguard.h for iOS, iOS Simulator and macOS.
        .binaryTarget(
            name: "WireGuardKitGo",
            path: "Frameworks/WireGuardKitGo.xcframework"
        ),
    ]
)
