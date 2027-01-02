import XCTest
@testable import OptimusPopularisManager

final class LayerEngineTests: XCTestCase {
    func testHigherPriorityWinsDisplayAndAction() {
        let low = Layer(id: UUID(), name: "Low", priority: 10, enabled: true,
                        conditions: [.always],
                        keys: [0: KeyConfig(display: .text(text: "low", fontSize: 12, colorHex: "#FFFFFF"),
                                           action: .shell(command: "echo low"))])
        let high = Layer(id: UUID(), name: "High", priority: 100, enabled: true,
                         conditions: [.always],
                         keys: [0: KeyConfig(display: .picture(path: "/tmp/icon.png"),
                                            action: nil)])
        let resolved = LayerEngine().resolve(ProjectConfig(layers: [low, high]),
                                             context: ConditionContext(activeBundleID: nil,
                                                                        runningBundleIDs: [],
                                                                        languageCode: nil))

        if case .picture(let path)? = resolved[0]?.0 {
            XCTAssertEqual(path, "/tmp/icon.png")
        } else {
            XCTFail("Expected picture display")
        }
        if case .shell(let command)? = resolved[0]?.1 {
            XCTAssertEqual(command, "echo low")
        } else {
            XCTFail("Expected fallback shell action")
        }
    }

    func testDisabledAndInactiveLayersAreIgnored() {
        let disabled = Layer(id: UUID(), name: "Disabled", priority: 999, enabled: false,
                             conditions: [.always],
                             keys: [0: KeyConfig(display: .text(text: "disabled", fontSize: 12, colorHex: "#FFFFFF"), action: nil)])
        let inactive = Layer(id: UUID(), name: "Inactive", priority: 500, enabled: true,
                             conditions: [.appActive(bundleID: "com.example.app")],
                             keys: [0: KeyConfig(display: .text(text: "inactive", fontSize: 12, colorHex: "#FFFFFF"), action: nil)])
        let resolved = LayerEngine().resolve(ProjectConfig(layers: [disabled, inactive]),
                                             context: ConditionContext(activeBundleID: "com.apple.finder",
                                                                        runningBundleIDs: [],
                                                                        languageCode: nil))
        XCTAssertNil(resolved[0]?.0)
    }

    func testAppActiveCondition() {
        let context = ConditionContext(activeBundleID: "com.apple.finder",
                                       runningBundleIDs: [],
                                       languageCode: nil)
        XCTAssertTrue(ConditionEngine().evaluate([.appActive(bundleID: "com.apple.finder")], context: context))
        XCTAssertFalse(ConditionEngine().evaluate([.appActive(bundleID: "com.example.app")], context: context))
    }

    func testAppRunningCondition() {
        let context = ConditionContext(activeBundleID: nil,
                                       runningBundleIDs: ["com.microsoft.Excel", "com.apple.finder"],
                                       languageCode: nil)
        XCTAssertTrue(ConditionEngine().evaluate([.appRunning(bundleID: "com.microsoft.Excel")], context: context))
        XCTAssertFalse(ConditionEngine().evaluate([.appRunning(bundleID: "com.example.app")], context: context))
    }

    func testLanguageCondition() {
        let context = ConditionContext(activeBundleID: nil,
                                       runningBundleIDs: [],
                                       languageCode: "com.apple.keylayout.Russian")
        XCTAssertTrue(ConditionEngine().evaluate([.language(code: "com.apple.keylayout.Russian")], context: context))
        XCTAssertFalse(ConditionEngine().evaluate([.language(code: "com.apple.keylayout.US")], context: context))
    }

    func testMacroValidationRejectsMoreThan32Steps() {
        let steps = (0..<33).map { _ in MacroStep.delay(ms: 1) }
        XCTAssertThrowsError(try Macro(name: "too long", steps: steps).validate())
    }

    @MainActor
    func testEditingKeyConfigSurvivesRefresh() {
        let model = MVPModel()
        guard let alwaysLayer = model.project.layers.first(where: { layer in
            layer.conditions.contains(where: {
                if case .always = $0 { return true }
                return false
            })
        }) else {
            XCTFail("Expected a default always-active layer")
            return
        }
        model.selectedLayerID = alwaysLayer.id
        let expected = KeyConfig(display: .text(text: "preview", fontSize: 12, colorHex: "#FFFFFF"),
                                 action: ActionConfig.none)

        model.setKeyConfig(expected, for: 0)

        if case .text(let text, _, _)? = model.keyConfig(for: 0).display {
            XCTAssertEqual(text, "preview")
        } else {
            XCTFail("Edited display should remain in the selected layer after refresh")
        }
    }

    func testProjectJSONRoundTrip() throws {
        let layer = Layer(id: UUID(), name: "JSON", priority: 1, enabled: true,
                          conditions: [.always],
                          keys: [3: KeyConfig(display: .text(text: "hello", fontSize: 14, colorHex: "#123456"),
                                             action: .shortcut(name: "Test"))])
        let project = ProjectConfig(layers: [layer])
        let data = try JSONEncoder().encode(project)
        let decoded = try JSONDecoder().decode(ProjectConfig.self, from: data)

        XCTAssertEqual(decoded.layers.count, 1)
        XCTAssertEqual(decoded.layers[0].keys[3]?.display == nil, false)
        if case .shortcut(let name)? = decoded.layers[0].keys[3]?.action {
            XCTAssertEqual(name, "Test")
        } else {
            XCTFail("Expected shortcut action")
        }
    }
}
