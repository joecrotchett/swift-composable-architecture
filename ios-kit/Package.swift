// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "ios-kit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "AppFeature",
            targets: ["AppFeature"]
        ),
        .library(
            name: "MessageFeature",
            targets: ["MessageFeature"]
        ),
        .library(
            name: "ChatListFeature",
            targets: ["ChatListFeature"]
        ),
        .library(
            name: "ChatDetailFeature",
            targets: ["ChatDetailFeature"]
        ),
        .library(
            name: "ProfileFeature",
            targets: ["ProfileFeature"]
        ),
        .library(
            name: "ChatClient",
            targets: ["ChatClient"]
        ),
        .library(
            name: "UserClient",
            targets: ["UserClient"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture.git", from: "1.20.2"),
        .package(url: "https://github.com/pointfreeco/swift-tagged.git", from: "0.10.0"),
        .package(path: "../ios-models-kit")
    ],
    targets: [
        .target(
            name: "AppFeature",
            dependencies: [
                "MessageFeature",
                "ChatListFeature",
                "ChatDetailFeature",
                "ProfileFeature",
                // AppFeature calls userClient.currentUser() in its `.onAppear` to load the shared current user.
                "UserClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Tagged", package: "swift-tagged"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Sources/AppFeature"
        ),
        .target(
            name: "MessageFeature",
            dependencies: [
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Tagged", package: "swift-tagged"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Sources/MessageFeature"
        ),
        .target(
            name: "ChatListFeature",
            dependencies: [
                "ChatDetailFeature",
                "ChatClient",
                "UserClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Tagged", package: "swift-tagged"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Sources/ChatListFeature"
        ),
        .target(
            name: "ChatDetailFeature",
            dependencies: [
                "MessageFeature",
                "ChatClient",
                "UserClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Tagged", package: "swift-tagged"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Sources/ChatDetailFeature"
        ),
        .target(
            name: "ProfileFeature",
            dependencies: [
                "UserClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Tagged", package: "swift-tagged"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Sources/ProfileFeature"
        ),
        .target(
            name: "ChatClient",
            dependencies: [
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Tagged", package: "swift-tagged"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Sources/ChatClient"
        ),
        .target(
            name: "UserClient",
            dependencies: [
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "Tagged", package: "swift-tagged"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Sources/UserClient"
        ),
        .testTarget(
            name: "MessageFeatureTests",
            dependencies: ["MessageFeature"],
            path: "Tests/MessageFeatureTests"
        ),
        // ComposableArchitecture provides TestStore + dependency overrides; iOSModelsKit provides the User / Message types.
        .testTarget(
            name: "ProfileFeatureTests",
            dependencies: [
                "ProfileFeature",
                "UserClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Tests/ProfileFeatureTests"
        ),
        .testTarget(
            name: "ChatDetailFeatureTests",
            dependencies: [
                "ChatDetailFeature",
                "ChatClient",
                "UserClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Tests/ChatDetailFeatureTests"
        ),
        .testTarget(
            name: "AppFeatureTests",
            dependencies: [
                "AppFeature",
                "UserClient",
                "ChatClient",
                .product(name: "ComposableArchitecture", package: "swift-composable-architecture"),
                .product(name: "iOSModelsKit", package: "ios-models-kit")
            ],
            path: "Tests/AppFeatureTests"
        )
    ]
)
