// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SwiftLauncher",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(
            name: "MinecraftBedrockLauncher",
            targets: ["MinecraftBedrockLauncher"]
        ),
        .executable(
            name: "mcpelauncher-ui-qt",
            targets: ["GoogleCredentialsHelper"]
        ),
        .executable(
            name: "mcpelauncher-webview",
            targets: ["MinecraftBedrockWebView"]
        ),
        .executable(
            name: "mcpelauncher-client-wrapper",
            targets: ["MinecraftBedrockClientWrapper"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-protobuf.git", from: "1.38.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.1")
    ],
    targets: [
        .target(
            name: "GooglePlayAPI",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf")
            ],
            linkerSettings: [
                .linkedLibrary("z")
            ]
        ),
        .target(
            name: "MinecraftBedrockLauncherCore",
            dependencies: ["GooglePlayAPI", "MinecraftBedrockClientWrapperSupport"]
        ),
        .executableTarget(
            name: "MinecraftBedrockLauncher",
            dependencies: [
                "MinecraftBedrockLauncherCore",
                .product(name: "Sparkle", package: "Sparkle")
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "GoogleCredentialsHelper",
            dependencies: ["MinecraftBedrockClientWrapperSupport"]
        ),
        .executableTarget(
            name: "MinecraftBedrockWebView"
        ),
        .executableTarget(
            name: "MinecraftBedrockClientWrapper",
            dependencies: ["MinecraftBedrockClientWrapperSupport"]
        ),
        .target(
            name: "MinecraftBedrockClientWrapperSupport"
        ),
        .testTarget(
            name: "GooglePlayAPITests",
            dependencies: ["GooglePlayAPI"]
        ),
        .testTarget(
            name: "MinecraftBedrockLauncherTests",
            dependencies: [
                "MinecraftBedrockLauncher",
                "MinecraftBedrockLauncherCore"
            ]
        ),
        .testTarget(
            name: "MinecraftBedrockLauncherCoreTests",
            dependencies: [
                "GooglePlayAPI",
                "MinecraftBedrockLauncherCore",
                "MinecraftBedrockClientWrapperSupport"
            ]
        )
    ]
)
