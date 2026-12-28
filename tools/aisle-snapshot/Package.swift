// swift-tools-version:6.0
// Laid out by tools/aisle-snapshot.py, which copies the app files it needs into Sources/RecipeFinder. Not part of the app.
import PackageDescription

let package = Package(name: "RecipeFinder", targets: [
    .target(name: "os"),
    .target(name: "OSLog"),
    .target(name: "SwiftUI"),
    .target(name: "RecipeFinder", dependencies: ["os", "OSLog", "SwiftUI"]),
    .testTarget(name: "RecipeFinderTests", dependencies: ["RecipeFinder"], path: "RecipeFinderTests", exclude: ["Fixtures"]),
])
