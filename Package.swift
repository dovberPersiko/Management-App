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
        .library(
            name: "DedicationsAdminPresentation",
            targets: ["DedicationsAdminPresentation"]
        ),
        .library(name: "DedicationsTestSupport", targets: ["DedicationsTestSupport"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/firebase/firebase-ios-sdk.git",
            exact: "12.5.0"
        )
    ],
    targets: [
        .target(name: "DedicationsDomain"),
        .target(
            name: "DedicationsData",
            dependencies: [
                "DedicationsDomain",
                .product(name: "FirebaseAuth", package: "firebase-ios-sdk"),
                .product(name: "FirebaseCore", package: "firebase-ios-sdk"),
                .product(name: "FirebaseFirestore", package: "firebase-ios-sdk"),
            ]
        ),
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
        .testTarget(
            name: "DedicationsDomainTests",
            dependencies: ["DedicationsDomain", "DedicationsTestSupport"]
        ),
        .testTarget(
            name: "DedicationsDataTests",
            dependencies: [
                "DedicationsData",
                "DedicationsDomain",
                .product(name: "FirebaseAuth", package: "firebase-ios-sdk"),
                .product(name: "FirebaseCore", package: "firebase-ios-sdk"),
                .product(name: "FirebaseFirestore", package: "firebase-ios-sdk"),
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
