// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "LumaTranslator",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15)
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0")
    ],
    targets: [
        // ── Core ──
        .target(
            name: "LumaTranslatorCore",
            path: "Sources/LumaTranslatorCore",
            resources: [.process("Resources")]
        ),

        // ── Modules ──
        .target(
            name: "LumaSelectionProbeCore",
            dependencies: ["LumaTranslatorCore"],
            path: "Sources/LumaSelectionProbeCore"
        ),

        .target(
            name: "LumaTranslatorPanel",
            dependencies: ["LumaTranslatorCore"],
            path: "Sources/LumaTranslatorPanel",
            resources: [.process("Resources")]
        ),

        .target(
            name: "LumaTranslatorOnboarding",
            dependencies: ["LumaTranslatorCore"],
            path: "Sources/LumaTranslatorOnboarding",
            resources: [.process("Resources")]
        ),

        .target(
            name: "LumaTranslatorServices",
            dependencies: [
                "LumaTranslatorCore",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            path: "Sources/LumaTranslatorServices",
            resources: [.process("Resources")]
        ),

        .target(
            name: "LumaTranslatorSettings",
            dependencies: ["LumaTranslatorCore", "LumaTranslatorServices"],
            path: "Sources/LumaTranslatorSettings",
            resources: [.process("Resources")]
        ),

        .target(
            name: "LumaTranslatorAppCore",
            dependencies: [
                "LumaTranslatorCore",
                "LumaSelectionProbeCore",
                "LumaTranslatorServices",
            ],
            path: "Sources/LumaTranslator",
            exclude: [
                "LumaTranslatorApp.swift",
                "SettingsWindowState.swift",
                "OperationErrorPopoverView.swift",
                "EnhancedTextCapturePromptPopoverView.swift",
                "StatusItemEnhancedTextCapturePrompt.swift",
                "StatusItemErrorPresenter.swift",
                "StatusItemController.swift",
                "Resources",
            ],
            sources: [
                "AppCoordinator.swift",
                "AccessibilityPermissionAlertController.swift",
                "CaptureWorkflow.swift",
                "ModelConfigurationPreflight.swift",
                "OperationErrorPresenter.swift",
                "SelectionProviderAdapter.swift",
                "TranslationSession.swift",
                "TranslationSessionCoordinator.swift",
            ]
        ),

        // ── Main App ──
        .executableTarget(
            name: "LumaTranslator",
            dependencies: [
                "LumaTranslatorAppCore",
                "LumaTranslatorCore",
                "LumaSelectionProbeCore",
                "LumaTranslatorOnboarding",
                "LumaTranslatorPanel",
                "LumaTranslatorServices",
                "LumaTranslatorSettings",
            ],
            path: "Sources/LumaTranslator",
            exclude: [
                "AppCoordinator.swift",
                "AccessibilityPermissionAlertController.swift",
                "CaptureWorkflow.swift",
                "ModelConfigurationPreflight.swift",
                "OperationErrorPresenter.swift",
                "SelectionProviderAdapter.swift",
                "TranslationSession.swift",
                "TranslationSessionCoordinator.swift",
            ],
            resources: [.process("Resources")]
        ),

        // ── Demo Apps ──
        .executableTarget(
            name: "LumaSelectionProbeDemo",
            dependencies: ["LumaSelectionProbeCore"],
            path: "Demo/LumaSelectionProbeDemo"
        ),

        .executableTarget(
            name: "LumaPanelDemo",
            dependencies: ["LumaTranslatorPanel"],
            path: "Demo/LumaPanelDemo"
        ),

        // ── Tests ──
        .testTarget(
            name: "LumaTranslatorCoreTests",
            dependencies: ["LumaTranslatorCore"],
            path: "Tests/LumaTranslatorCoreTests"
        ),
        .testTarget(
            name: "LumaSelectionProbeCoreTests",
            dependencies: ["LumaSelectionProbeCore", "LumaTranslatorCore"],
            path: "Tests/LumaSelectionProbeCoreTests"
        ),
        .testTarget(
            name: "LumaTranslatorPanelTests",
            dependencies: ["LumaTranslatorPanel"],
            path: "Tests/LumaTranslatorPanelTests"
        ),
        .testTarget(
            name: "LumaTranslatorOnboardingTests",
            dependencies: ["LumaTranslatorOnboarding"],
            path: "Tests/LumaTranslatorOnboardingTests"
        ),
        .testTarget(
            name: "LumaTranslatorServicesTests",
            dependencies: ["LumaTranslatorServices", "LumaTranslatorCore"],
            path: "Tests/LumaTranslatorServicesTests"
        ),
        .testTarget(
            name: "LumaTranslatorSettingsTests",
            dependencies: ["LumaTranslatorSettings", "LumaTranslatorCore", "LumaTranslatorServices"],
            path: "Tests/LumaTranslatorSettingsTests"
        ),
        .testTarget(
            name: "LumaTranslatorTests",
            dependencies: ["LumaTranslatorAppCore", "LumaTranslatorCore"],
            path: "Tests/LumaTranslatorTests"
        ),
    ]
)
