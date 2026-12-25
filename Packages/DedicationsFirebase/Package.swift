// swift-tools-version: 6.2

import PackageDescription

// The Firebase adapters live in their own package. The root package is what consumer apps
// add for DedicationsKit, and Swift Package Manager downloads every dependency a package
// declares, even for products an app does not use.
let package = Package(
    name: "DedicationsFirebase",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "DedicationsData", targets: ["DedicationsData"])
    ],
    dependencies: [
        .package(name: "DedicationsManagement", path: "../.."),
        .package(
            url: "https://github.com/firebase/firebase-ios-sdk.git",
            exact: "13.3.0"
        ),
    ],
    targets: [
        .target(
            name: "DedicationsData",
            dependencies: [
                .product(name: "DedicationsDomain", package: "DedicationsManagement"),
                .product(name: "FirebaseAuth", package: "firebase-ios-sdk"),
                .product(name: "FirebaseCore", package: "firebase-ios-sdk"),
                .product(name: "FirebaseFirestore", package: "firebase-ios-sdk"),
            ]
        ),
        .testTarget(
            name: "DedicationsDataTests",
            dependencies: [
                "DedicationsData",
                .product(name: "DedicationsDomain", package: "DedicationsManagement"),
                .product(name: "DedicationsKit", package: "DedicationsManagement"),
                .product(name: "DedicationsRepositoryContracts", package: "DedicationsManagement"),
                .product(name: "FirebaseAuth", package: "firebase-ios-sdk"),
                .product(name: "FirebaseCore", package: "firebase-ios-sdk"),
                .product(name: "FirebaseFirestore", package: "firebase-ios-sdk"),
            ]
        ),
    ]
)
