// swift-tools-version: 5.10
import PackageDescription

#if TUIST
import ProjectDescription
import ProjectDescriptionHelpers

let packageSettings = PackageSettings(
    // Packages are static by default. A static package linked into more than one binary is copied into each,
    // along with its singletons, so `tuist generate` fails when that happens (see `warningsAsErrors` in Tuist.swift).
    // When it does, first check that the new link is needed. If it is, add the reported target here.
    productTypes: [
        "Dependencies": .framework,
        "Clocks": .framework,
        "ConcurrencyExtras": .framework,
        "SwiftUIIntrospect": .framework,
        "IssueReporting": .framework,
        "OpenAPIRuntime": .framework,
        "OpenAPIURLSession": .framework,
        "HTTPTypes": .framework,
        "SnapKit": .framework,
        "FacebookCore": .framework,
        "KakaoSDKCommon": .framework,
        "Alamofire": .framework,
        "DequeModule": .framework,
        "Tagged": .framework,
    ],
    baseSettings: .settings(configurations: [
        .debug(name: .dev),
        .release(name: .prod),
    ])
)
#endif

let package = Package(
    name: "SNUTT",
    dependencies: [
        // 1.10.0 adds a built-in `\.notificationCenter` that clashes with the one in DependenciesUtility.
        .package(url: "https://github.com/pointfreeco/swift-dependencies", "1.7.0"..<"1.10.0"),
        .package(url: "https://github.com/apple/swift-openapi-runtime", from: "1.4.0"),
        .package(url: "https://github.com/apple/swift-openapi-urlsession", from: "1.0.1"),
        // 1.4.0 adopts `Span` in DequeModule, which needs libswiftCompatibilitySpan.dylib below iOS 26,
        // and Xcode doesn't embed it for the dynamic DequeModule framework, crashing the app at launch on iOS 18
        .package(url: "https://github.com/apple/swift-collections", "1.0.0"..<"1.4.0"),
        .package(url: "https://github.com/apple/swift-http-types.git", from: "1.0.0"),
        .package(url: "https://github.com/SnapKit/SnapKit.git", .upToNextMajor(from: "5.7.1")),
        .package(url: "https://github.com/Matejkob/swift-spyable", .upToNextMajor(from: "0.8.0")),
        .package(url: "https://github.com/gohanlon/swift-memberwise-init-macro", from: "0.5.2"),
        .package(url: "https://github.com/siteline/swiftui-introspect", from: "26.0.0"),
        .package(url: "https://github.com/firebase/firebase-ios-sdk", .upToNextMajor(from: "11.9.0")),
        .package(url: "https://github.com/google/GoogleSignIn-iOS", from: "7.0.0"),
        .package(url: "https://github.com/facebook/facebook-ios-sdk", .upToNextMajor(from: "18.0.1")),
        .package(url: "https://github.com/kakao/kakao-ios-sdk", .upToNextMajor(from: "2.25.0")),
        .package(url: "https://github.com/pointfreeco/swift-tagged", from: "0.10.0"),
    ]
)
