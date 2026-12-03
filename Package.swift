// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "DownloadShelf",
    platforms: [.macOS(.v26)],
    targets: [.executableTarget(name: "DownloadShelf")]
)
