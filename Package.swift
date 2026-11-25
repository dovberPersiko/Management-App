// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "DedicationsManagement",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "DedicationsDomain", targets: ["DedicationsDomain"]),
        .library(name: "DedicationsData", targets: ["DedicationsData"]),
        .library(name: "DedicationsKit", targets: ["DedicationsKit"]),
    ],
    targets: [
        .target(name: "DedicationsDomain"),
        .target(
            name: "DedicationsData",
            dependencies: ["DedicationsDomain"]
        ),
        .target(
            name: "DedicationsKit",
            dependencies: ["DedicationsDomain", "DedicationsData"]
        ),
        .testTarget(
            name: "DedicationsDomainTests",
            dependencies: ["DedicationsDomain"]
        ),
        .testTarget(
            name: "DedicationsDataTests",
            dependencies: ["DedicationsData"]
        ),
        .testTarget(
            name: "DedicationsKitTests",
            dependencies: ["DedicationsKit"]
        ),
    ]
)
