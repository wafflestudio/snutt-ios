import ProjectDescription
import ProjectDescriptionHelpers

let project = Project.app(
    name: "SNUTT",
    destinations: [.iPhone, .iPad],
    swiftPackages: [],
    moduleDependencies: [
        // Feature
        .module(
            name: "Timetable",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "AppReviewPromptInterface"),
                .target(name: "TimetableUIComponents"),
                .target(name: "TimetableInterface"),
                .target(name: "ThemesInterface"),
                .target(name: "EvaluationsInterface"),
                .target(name: "NotificationsInterface"),
                .target(name: "VacancyInterface"),
                .target(name: "LectureDiaryInterface"),
                .target(name: "AuthInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "SwiftUIUtility"),
                .target(name: "SwiftUtility"),
                .target(name: "FoundationUtility"),
                .target(name: "UIKitUtility"),
                .target(name: "DependenciesUtility"),
                .target(name: "SharedUIComponents"),
                .target(name: "SharedUIMapKit"),
                .external(name: "Dependencies"),
                .external(name: "SnapKit"),
                .external(name: "DependenciesAdditions"),
                .external(name: "MemberwiseInit"),
                .external(name: "Spyable"),
                .external(name: "Tagged"),
            ]
        ),
        .module(
            name: "TimetableUIComponents",
            category: .feature,
            dependencies: [
                .target(name: "TimetableInterface"),
                .target(name: "ThemesInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "FoundationUtility"),
                .target(name: "SwiftUIUtility"),
                .external(name: "MemberwiseInit"),
                .external(name: "Dependencies"),
            ]
        ),
        .module(
            name: "Auth",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "AuthInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "SharedUIWebKit"),
                .target(name: "DependenciesUtility"),
                .target(name: "FoundationUtility"),
                .target(name: "SharedAppMetadata"),
                .external(name: "Dependencies"),
                .external(name: "DependenciesAdditions"),
                .external(name: "MemberwiseInit"),
                .external(name: "KakaoSDKCommon"),
                .external(name: "KakaoSDKAuth"),
                .external(name: "KakaoSDKUser"),
                .external(name: "FacebookCore"),
                .external(name: "FacebookLogin"),
                .external(name: "GoogleSignInSwift"),
                .external(name: "GoogleSignIn"),
            ]
        ),
        .module(
            name: "Analytics",
            category: .feature,
            previewable: false,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .external(name: "Dependencies"),
            ]
        ),
        .module(
            name: "AppReviewPrompt",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "AppReviewPromptInterface"),
                .target(name: "DependenciesUtility"),
                .external(name: "Dependencies"),
            ],
            testDependencies: [
                .external(name: "Clocks"),
                .external(name: "Dependencies"),
                .external(name: "DependenciesAdditions"),
            ]
        ),
        .module(
            name: "Popup",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "FoundationUtility"),
                .target(name: "SwiftUIUtility"),
                .target(name: "SharedUIComponents"),
                .target(name: "DependenciesUtility"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
                .external(name: "Spyable"),
                .external(name: "OpenAPIURLSession"),
            ]
        ),
        .module(
            name: "Notifications",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "AuthInterface"),
                .target(name: "NotificationsInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "FoundationUtility"),
                .target(name: "SwiftUIUtility"),
                .target(name: "DependenciesUtility"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
                .external(name: "Tagged"),
                .external(name: "Spyable"),
            ]
        ),
        .module(
            name: "Settings",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "AppReviewPromptInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "NotificationsInterface"),
                .target(name: "TimetableInterface"),
                .target(name: "ThemesInterface"),
                .target(name: "VacancyInterface"),
                .target(name: "AuthInterface"),
                .target(name: "SettingsInterface"),
                .target(name: "LectureDiaryInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "SharedUIWebKit"),
                .target(name: "SwiftUtility"),
                .target(name: "DependenciesUtility"),
                .target(name: "FoundationUtility"),
                .target(name: "SharedAppMetadata"),
                .external(name: "Dependencies"),
                .external(name: "Spyable"),
            ]
        ),
        .module(
            name: "Vacancy",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "VacancyInterface"),
                .target(name: "TimetableInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "ConfigsInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "FoundationUtility"),
                .target(name: "SwiftUIUtility"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
            ]
        ),
        .module(
            name: "Configs",
            category: .feature,
            previewable: false,
            dependencies: [
                .target(name: "ConfigsInterface"),
                .target(name: "APIClientInterface"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
            ]
        ),
        .module(
            name: "Themes",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "AppReviewPromptInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "TimetableInterface"),
                .target(name: "ThemesInterface"),
                .target(name: "AuthInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "SharedUIWebKit"),
                .target(name: "SwiftUIUtility"),
                .target(name: "SwiftUtility"),
                .target(name: "DependenciesUtility"),
                .target(name: "SharedAppMetadata"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
            ]
        ),
        .module(
            name: "APIClient",
            category: .feature,
            previewable: false,
            dependencies: [
                .target(name: "APIClientInterface"),
                .target(name: "SharedAppMetadata"),
                .external(name: "OpenAPIRuntime"),
                .external(name: "OpenAPIURLSession"),
            ],
        ),
        .module(
            name: "Evaluations",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "DependenciesUtility"),
                .target(name: "SharedUIWebKit"),
                .target(name: "SharedUIComponents"),
                .target(name: "SwiftUIUtility"),
                .target(name: "AuthInterface"),
                .target(name: "EvaluationsInterface"),
                .target(name: "SharedAppMetadata"),
                .target(name: "SwiftUtility"),
                .target(name: "TimetableInterface"),
                .external(name: "Dependencies"),
                .external(name: "DependenciesAdditions"),
                .external(name: "OpenAPIRuntime"),
                .external(name: "OpenAPIURLSession"),
                .external(name: "Tagged"),
            ],
            testDependencies: [
                .external(name: "ConcurrencyExtras"),
                .external(name: "Dependencies"),
                .external(name: "DependenciesAdditions"),
            ]
        ),
        .module(
            name: "Friends",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "AppReviewPromptInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "AuthInterface"),
                .target(name: "FriendsInterface"),
                .target(name: "TimetableInterface"),
                .target(name: "ThemesInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "FoundationUtility"),
                .target(name: "SwiftUIUtility"),
                .target(name: "SwiftUtility"),
                .target(name: "DependenciesUtility"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
                .external(name: "Tagged"),
                .external(name: "KakaoSDKCommon"),
                .external(name: "KakaoSDKShare"),
                .external(name: "KakaoSDKTemplate"),
                .external(name: "Spyable"),
            ]
        ),
        .module(
            name: "LectureDiary",
            category: .feature,
            dependencies: [
                .target(name: "AnalyticsInterface"),
                .target(name: "LectureDiaryInterface"),
                .target(name: "TimetableInterface"),
                .target(name: "APIClientInterface"),
                .target(name: "SettingsInterface"),
                .target(name: "SharedUIComponents"),
                .target(name: "SwiftUIUtility"),
                .target(name: "SwiftUtility"),
                .target(name: "FoundationUtility"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
                .external(name: "Spyable"),
            ]
        ),
        // FeatureInterface
        .module(
            name: "TimetableInterface",
            category: .featureInterface,
            dependencies: [
                .target(name: "APIClientInterface"),
                .target(name: "AuthInterface"),
                .target(name: "ThemesInterface"),
                .target(name: "FoundationUtility"),
                .target(name: "SwiftUIUtility"),
                .target(name: "DependenciesUtility"),
                .external(name: "Spyable"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
                .external(name: "Tagged"),
            ]
        ),
        .module(
            name: "VacancyInterface",
            category: .featureInterface,
            dependencies: [
                .target(name: "APIClientInterface"),
                .target(name: "TimetableInterface"),
                .external(name: "Spyable"),
                .external(name: "Dependencies"),
            ]
        ),
        .module(
            name: "NotificationsInterface",
            category: .featureInterface,
            dependencies: [
                .target(name: "DependenciesUtility"),
                .external(name: "Spyable"),
                .external(name: "Dependencies"),
            ]
        ),
        .module(
            name: "ConfigsInterface",
            category: .featureInterface,
            dependencies: [
                .external(name: "Spyable"),
                .external(name: "Dependencies"),
            ]
        ),
        .module(
            name: "SettingsInterface",
            category: .featureInterface,
            dependencies: [
                .target(name: "DependenciesUtility")
            ]
        ),
        .module(
            name: "ThemesInterface",
            category: .featureInterface,
            dependencies: [
                .target(name: "SwiftUIUtility"),
                .external(name: "Spyable"),
                .external(name: "MemberwiseInit"),
                .external(name: "Dependencies"),
            ]
        ),
        .module(
            name: "AuthInterface",
            category: .featureInterface,
            dependencies: [
                .target(name: "APIClientInterface"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
                .external(name: "Tagged"),
                .external(name: "Spyable"),
            ]
        ),
        .module(
            name: "AnalyticsInterface",
            category: .featureInterface,
            dependencies: [
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
                .external(name: "Spyable"),
            ]
        ),
        .module(
            name: "AppReviewPromptInterface",
            category: .featureInterface,
            dependencies: [
                .external(name: "Dependencies"),
                .external(name: "Spyable"),
            ]
        ),
        .module(
            name: "APIClientInterface",
            category: .featureInterface,
            productType: .framework,
            dependencies: [
                // DO NOT add any other feature (interface) here.
                .target(name: "SharedAppMetadata"),
                .external(name: "OpenAPIRuntime"),
                .external(name: "OpenAPIURLSession"),
                .external(name: "Dependencies"),
                .external(name: "Spyable"),
            ],
            additionalResources: ["OpenAPI/**", "Modules/Feature/APIClientInterface/Resources/**"]
        ),
        .module(
            name: "EvaluationsInterface",
            category: .featureInterface,
            dependencies: [
                .external(name: "Dependencies")
            ]
        ),
        .module(
            name: "FriendsInterface",
            category: .featureInterface,
            dependencies: []
        ),
        .module(
            name: "LectureDiaryInterface",
            category: .featureInterface,
            dependencies: [
                .target(name: "TimetableInterface"),
                .target(name: "DependenciesUtility"),
                .external(name: "Spyable"),
                .external(name: "Dependencies"),
                .external(name: "MemberwiseInit"),
            ]
        ),
        // Shared
        .module(
            name: "SharedUIComponents",
            category: .shared(ui: true),
            dependencies: [
                .target(name: "SwiftUIUtility"),
                .target(name: "DependenciesUtility"),
                .target(name: "FoundationUtility"),
                .target(name: "UIKitUtility"),
                .external(name: "MemberwiseInit"),
                .external(name: "SwiftUIIntrospect"),
            ]
        ),
        .module(
            name: "SharedUIWebKit",
            category: .shared(ui: true),
            dependencies: [
                .target(name: "SharedAppMetadata"),
                .external(name: "DequeModule"),
            ]
        ),
        .module(
            name: "SharedUIMapKit",
            category: .shared(ui: true),
            dependencies: []
        ),
        .module(
            name: "SharedAppMetadata",
            category: .shared(ui: false),
            dependencies: [
                .external(name: "Dependencies"),
                .external(name: "DependenciesAdditions"),
                .target(name: "DependenciesUtility"),
            ]
        ),
        // Utility
        .module(
            name: "DependenciesUtility",
            category: .utility(ui: false),
            dependencies: [
                .external(name: "Dependencies"),
                .external(name: "DependenciesAdditions"),
                .sdk(name: "WidgetKit", type: .framework),
            ]
        ),
        .module(
            name: "SwiftUIUtility",
            category: .utility(ui: true),
            dependencies: [
                .external(name: "SwiftUIIntrospect")
            ]
        ),
        .module(
            name: "UIKitUtility",
            category: .utility(ui: true),
            dependencies: [
                .external(name: "SnapKit")
            ]
        ),
        .module(name: "FoundationUtility", category: .utility(ui: false), dependencies: []),
        .module(name: "SwiftUtility", category: .utility(ui: false), dependencies: []),
    ],
    externalDependencies: [
        // Define dependencies exclusively for the main target.
        .external(name: "FirebaseCore"),
        .external(name: "FirebaseMessaging"),
        .external(name: "FirebaseAnalytics"),
        .external(name: "Dependencies"),
        .external(name: "DependenciesAdditions"),
        .external(name: "FacebookCore"),
        .external(name: "GoogleSignIn"),
        .external(name: "KakaoSDKAuth"),
        .external(name: "KakaoSDKCommon"),
        .external(name: "OpenAPIRuntime"),
        .external(name: "OpenAPIURLSession"),
    ],
    widgetDependencies: [
        .target(name: "TimetableInterface"),
        .target(name: "TimetableUIComponents"),
        .target(name: "ThemesInterface"),
        .target(name: "FoundationUtility"),
        .target(name: "DependenciesUtility"),
        .external(name: "Dependencies"),
        .external(name: "DependenciesAdditions"),
        .external(name: "MemberwiseInit"),
    ],
    deploymentTargets: .iOS("17.0.0")
)
