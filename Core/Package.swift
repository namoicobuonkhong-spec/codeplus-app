// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CodeplusCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "CodeplusCore", targets: ["CodeplusCore"]),
        .executable(name: "kiemtra", targets: ["KiemTra"]),
    ],
    dependencies: [
        .package(url: "https://github.com/microsoft/onnxruntime-swift-package-manager", from: "1.20.0"),
    ],
    targets: [
        .target(name: "CodeplusCore",
                dependencies: [.product(name: "onnxruntime", package: "onnxruntime-swift-package-manager")]),
        .executableTarget(name: "KiemTra", dependencies: ["CodeplusCore"]),
    ]
)
