// swift-tools-version: 6.2

import PackageDescription

// This package has no external dependencies, so apps that add it for DedicationsKit download
// nothing else. Firebase belongs to Packages/DedicationsFirebase.
let package = Package(
    name: "DedicationsManagement",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "DedicationsDomain", targets: ["DedicationsDomain"]),
        .library(name: "DedicationsKit", targets: ["DedicationsKit"]),
        .library(
            name: "DedicationsAdminPresentation",
            targets: ["DedicationsAdminPresentation"]
        ),
        .library(name: "DedicationsTestSupport", targets: ["DedicationsTestSupport"]),
        // For test targets only: it imports Swift Testing.
        .library(
            name: "DedicationsRepositoryContracts",
            targets: ["DedicationsRepositoryContracts"]
        ),
    ],
    targets: [
        .target(name: "DedicationsDomain"),
        .target(
            name: "DedicationsKit",
            dependencies: ["DedicationsDomain"]
        ),
        .target(
            name: "DedicationsAdminPresentation",
            dependencies: ["DedicationsDomain"]
        ),
        .target(
            name: "DedicationsTestSupport",
            dependencies: ["DedicationsDomain"]
        ),
        .target(
            name: "DedicationsRepositoryContracts",
            dependencies: ["DedicationsDomain"]
        ),
        .testTarget(
            name: "DedicationsDomainTests",
            dependencies: [
                "DedicationsDomain",
                "DedicationsRepositoryContracts",
                "DedicationsTestSupport",
            ]
        ),
        .testTarget(
            name: "DedicationsKitTests",
            dependencies: ["DedicationsDomain", "DedicationsKit", "DedicationsTestSupport"]
        ),
        .testTarget(
            name: "DedicationsAdminPresentationTests",
            dependencies: [
                "DedicationsAdminPresentation",
                "DedicationsDomain",
                "DedicationsTestSupport",
            ]
        ),
    ]
)
