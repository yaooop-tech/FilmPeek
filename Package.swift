// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FilmPeek",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "FilmPeek", targets: ["FilmPeek"]), .executable(name: "FilmProbe", targets: ["FilmProbe"])],
    targets: [
        .systemLibrary(name: "CSQLite", pkgConfig: "sqlite3"),
        .target(name: "FilmCore", dependencies: ["CSQLite"]),
        .target(name: "FilmShortcut"),
        .executableTarget(name: "FilmPeek", dependencies: ["FilmCore", "FilmShortcut"]),
        .executableTarget(name: "FilmProbe", dependencies: ["FilmCore"]),
        .testTarget(name: "FilmCoreTests", dependencies: ["FilmCore", "FilmShortcut"])
    ]
)
