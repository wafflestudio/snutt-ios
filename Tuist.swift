import ProjectDescription

let config = Tuist(
    project: .tuist(
        compatibleXcodeVersions: .list([.upToNextMajor("26.1.0"), .upToNextMajor("27.0.0")]),
        swiftVersion: "6.1.0",
        plugins: [],
        generationOptions: .options(
            disableSandbox: true,
            warningsAsErrors: .only([.staticSideEffects])
        ),
        installOptions: .options()
    )
)
