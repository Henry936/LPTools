// swift-tools-version:5.9
// Shared by the LP Tools app and its widgets: models, the API client, settings (Keychain), the cached summary, mock data.
import PackageDescription

let package = Package(
    name: "LPToolsKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "LPToolsKit", targets: ["LPToolsKit"]),
    ],
    targets: [
        .target(
            name: "LPToolsKit",
            resources: [.process("Resources")]
        ),
    ]
)
