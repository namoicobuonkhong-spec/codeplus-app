// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CodeplusCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "CodeplusCore", targets: ["CodeplusCore"]),
        .executable(name: "kiemtra", targets: ["KiemTra"]),
    ],
    targets: [
        // tạo bằng scripts/tai_ort.sh (ONNX Runtime static cho iOS + macOS)
        .binaryTarget(name: "onnxruntime", path: "Vendor/onnxruntime.xcframework"),
        .target(name: "COrt", dependencies: ["onnxruntime"]),
        .target(name: "CodeplusCore", dependencies: ["COrt"],
                linkerSettings: [.linkedLibrary("c++"), .linkedFramework("Foundation"), .linkedFramework("Network"), .linkedFramework("CoreML")]),
        .executableTarget(name: "KiemTra", dependencies: ["CodeplusCore"]),
    ]
)
