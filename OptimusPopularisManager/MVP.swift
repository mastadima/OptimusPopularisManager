import SwiftUI
import AppKit
import Carbon
import UniformTypeIdentifiers

struct ProjectConfig: Codable {
    var layers: [Layer]
}

struct Layer: Codable, Identifiable {
    var id: UUID
    var name: String
    var priority: Int
    var enabled: Bool
    var conditions: [LayerCondition]
    var keys: [Int: KeyConfig]
}

enum LayerCondition: Codable {
    case appActive(bundleID: String)
    case appRunning(bundleID: String)
    case language(code: String)
    case always

    private enum CodingKeys: String, CodingKey {
        case type, bundleID, code
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "appActive": self = .appActive(bundleID: try container.decode(String.self, forKey: .bundleID))
        case "appRunning": self = .appRunning(bundleID: try container.decode(String.self, forKey: .bundleID))
        case "language": self = .language(code: try container.decode(String.self, forKey: .code))
        default: self = .always
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .appActive(let bundleID):
            try container.encode("appActive", forKey: .type)
            try container.encode(bundleID, forKey: .bundleID)
        case .appRunning(let bundleID):
            try container.encode("appRunning", forKey: .type)
            try container.encode(bundleID, forKey: .bundleID)
        case .language(let code):
            try container.encode("language", forKey: .type)
            try container.encode(code, forKey: .code)
        case .always:
            try container.encode("always", forKey: .type)
        }
    }

    var summary: String {
        switch self {
        case .appActive(let id): return "Приложение активно: \(id)"
        case .appRunning(let id): return "Приложение запущено: \(id)"
        case .language(let code): return "Язык ввода: \(code)"
        case .always: return "Всегда"
        }
    }
}

struct KeyConfig: Codable {
    var display: DisplayConfig?
    var action: ActionConfig?
}

enum DisplayConfig: Codable {
    case nothing
    case picture(path: String)
    case text(text: String, fontSize: Double, colorHex: String)
    case dateTime(format: String)

    private enum CodingKeys: String, CodingKey {
        case type, path, text, fontSize, colorHex, format
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "picture": self = .picture(path: try container.decode(String.self, forKey: .path))
        case "text":
            self = .text(text: try container.decode(String.self, forKey: .text),
                         fontSize: try container.decode(Double.self, forKey: .fontSize),
                         colorHex: try container.decode(String.self, forKey: .colorHex))
        case "dateTime": self = .dateTime(format: try container.decode(String.self, forKey: .format))
        default: self = .nothing
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .nothing:
            try container.encode("nothing", forKey: .type)
        case .picture(let path):
            try container.encode("picture", forKey: .type)
            try container.encode(path, forKey: .path)
        case .text(let text, let fontSize, let colorHex):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
            try container.encode(fontSize, forKey: .fontSize)
            try container.encode(colorHex, forKey: .colorHex)
        case .dateTime(let format):
            try container.encode("dateTime", forKey: .type)
            try container.encode(format, forKey: .format)
        }
    }
}

enum ActionConfig: Codable {
    case none
    case defaultKey
    case macro(Macro)
    case automator(path: String)
    case shortcut(name: String)
    case applescript(source: String)
    case shell(command: String)

    private enum CodingKeys: String, CodingKey {
        case type, macro, path, name, source, command
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "defaultKey": self = .defaultKey
        case "macro": self = .macro(try container.decode(Macro.self, forKey: .macro))
        case "automator": self = .automator(path: try container.decode(String.self, forKey: .path))
        case "shortcut": self = .shortcut(name: try container.decode(String.self, forKey: .name))
        case "applescript": self = .applescript(source: try container.decode(String.self, forKey: .source))
        case "shell": self = .shell(command: try container.decode(String.self, forKey: .command))
        default: self = .none
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .none:
            try container.encode("none", forKey: .type)
        case .defaultKey:
            try container.encode("defaultKey", forKey: .type)
        case .macro(let macro):
            try container.encode("macro", forKey: .type)
            try container.encode(macro, forKey: .macro)
        case .automator(let path):
            try container.encode("automator", forKey: .type)
            try container.encode(path, forKey: .path)
        case .shortcut(let name):
            try container.encode("shortcut", forKey: .type)
            try container.encode(name, forKey: .name)
        case .applescript(let source):
            try container.encode("applescript", forKey: .type)
            try container.encode(source, forKey: .source)
        case .shell(let command):
            try container.encode("shell", forKey: .type)
            try container.encode(command, forKey: .command)
        }
    }
}

struct Macro: Codable {
    var name: String
    var steps: [MacroStep]

    func validate() throws {
        if steps.count > 32 {
            throw MVPError.validation("Макрос может содержать не более 32 шагов")
        }
    }
}

enum MacroStep: Codable {
    case key(keyCode: UInt16, modifiers: [String], delayMs: Int)
    case text(String)
    case delay(ms: Int)
    case shell(command: String)
    case applescript(source: String)
    case automator(path: String)
    case shortcut(name: String)
    case clipboardRead
    case clipboardWrite(String)

    private enum CodingKeys: String, CodingKey {
        case type, keyCode, modifiers, delayMs, text, ms, command, source, path, name, value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "key":
            self = .key(keyCode: try container.decode(UInt16.self, forKey: .keyCode),
                        modifiers: try container.decode([String].self, forKey: .modifiers),
                        delayMs: try container.decode(Int.self, forKey: .delayMs))
        case "text": self = .text(try container.decode(String.self, forKey: .text))
        case "delay": self = .delay(ms: try container.decode(Int.self, forKey: .ms))
        case "shell": self = .shell(command: try container.decode(String.self, forKey: .command))
        case "applescript": self = .applescript(source: try container.decode(String.self, forKey: .source))
        case "automator": self = .automator(path: try container.decode(String.self, forKey: .path))
        case "shortcut": self = .shortcut(name: try container.decode(String.self, forKey: .name))
        case "clipboardWrite": self = .clipboardWrite(try container.decode(String.self, forKey: .value))
        default: self = .clipboardRead
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .key(let code, let modifiers, let delay):
            try container.encode("key", forKey: .type)
            try container.encode(code, forKey: .keyCode)
            try container.encode(modifiers, forKey: .modifiers)
            try container.encode(delay, forKey: .delayMs)
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .delay(let ms):
            try container.encode("delay", forKey: .type)
            try container.encode(ms, forKey: .ms)
        case .shell(let command):
            try container.encode("shell", forKey: .type)
            try container.encode(command, forKey: .command)
        case .applescript(let source):
            try container.encode("applescript", forKey: .type)
            try container.encode(source, forKey: .source)
        case .automator(let path):
            try container.encode("automator", forKey: .type)
            try container.encode(path, forKey: .path)
        case .shortcut(let name):
            try container.encode("shortcut", forKey: .type)
            try container.encode(name, forKey: .name)
        case .clipboardRead:
            try container.encode("clipboardRead", forKey: .type)
        case .clipboardWrite(let value):
            try container.encode("clipboardWrite", forKey: .type)
            try container.encode(value, forKey: .value)
        }
    }

    var summary: String {
        switch self {
        case .key(let code, let modifiers, let delay):
            return "Клавиша \(code) \(modifiers.joined(separator: "+")) · \(delay) мс"
        case .text(let text): return "Текст: \(text)"
        case .delay(let ms): return "Пауза: \(ms) мс"
        case .shell(let command): return "Shell: \(command)"
        case .applescript: return "AppleScript"
        case .automator(let path): return "Automator: \((path as NSString).lastPathComponent)"
        case .shortcut(let name): return "Сценарий: \(name)"
        case .clipboardRead: return "Прочитать буфер"
        case .clipboardWrite(let value): return "Записать буфер: \(value)"
        }
    }
}

enum MVPError: LocalizedError {
    case validation(String)
    case execution(String)

    var errorDescription: String? {
        switch self {
        case .validation(let message), .execution(let message): return message
        }
    }
}

struct ConditionContext {
    var activeBundleID: String?
    var runningBundleIDs: Set<String>
    var languageCode: String?
}

struct ConditionEngine {
    func evaluate(_ conditions: [LayerCondition], context: ConditionContext) -> Bool {
        if conditions.isEmpty { return true }
        return conditions.allSatisfy { condition in
            switch condition {
            case .appActive(let id): return context.activeBundleID == id
            case .appRunning(let id): return context.runningBundleIDs.contains(id)
            case .language(let code): return context.languageCode == code
            case .always: return true
            }
        }
    }

    func currentContext() -> ConditionContext {
        let workspace = NSWorkspace.shared
        let active = workspace.frontmostApplication?.bundleIdentifier
        let running = Set(workspace.runningApplications.compactMap(\.bundleIdentifier))
        let language = Self.currentInputSourceCode()
        return ConditionContext(activeBundleID: active, runningBundleIDs: running, languageCode: language)
    }

    static func currentInputSourceCode() -> String? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        guard let value = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return nil }
        return Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String
    }
}

struct LayerEngine {
    let conditions = ConditionEngine()

    func resolve(_ project: ProjectConfig, context: ConditionContext) -> [Int: (DisplayConfig?, ActionConfig?)] {
        let sorted = project.layers
            .filter(\.enabled)
            .filter { conditions.evaluate($0.conditions, context: context) }
            .sorted { $0.priority > $1.priority }

        var result: [Int: (DisplayConfig?, ActionConfig?)] = [:]
        for keyIndex in 0..<78 {
            var display: DisplayConfig?
            var action: ActionConfig?
            for layer in sorted {
                guard let key = layer.keys[keyIndex] else { continue }
                if display == nil { display = key.display }
                if action == nil { action = key.action }
                if display != nil && action != nil { break }
            }
            result[keyIndex] = (display, action)
        }
        return result
    }
}

struct DisplayFrame: Equatable {
    enum Kind: Equatable { case nothing, picture, text, dateTime }
    var keyIndex: Int
    var kind: Kind
    var text: String?
}

struct DisplayResolver {
    func resolve(_ display: DisplayConfig?, keyIndex: Int) -> DisplayFrame {
        guard let display else {
            return DisplayFrame(keyIndex: keyIndex, kind: .nothing, text: nil)
        }
        switch display {
        case .nothing:
            return DisplayFrame(keyIndex: keyIndex, kind: .nothing, text: nil)
        case .picture(let path):
            return DisplayFrame(keyIndex: keyIndex, kind: .picture, text: path)
        case .text(let text, _, _):
            return DisplayFrame(keyIndex: keyIndex, kind: .text, text: text)
        case .dateTime(let format):
            let formatter = DateFormatter()
            formatter.dateFormat = format
            return DisplayFrame(keyIndex: keyIndex, kind: .dateTime, text: formatter.string(from: Date()))
        }
    }
}

protocol KeyboardTransport {
    func apply(frames: [Int: DisplayFrame]) async throws
    func keyPressHandler(_ handler: @escaping (Int) -> Void)
    func start() throws
    func stop()
}

final class MockTransport: KeyboardTransport {
    private(set) var frames: [Int: DisplayFrame] = [:]
    private var handler: ((Int) -> Void)?

    func apply(frames: [Int: DisplayFrame]) async throws {
        self.frames = frames
        LogStore.shared.append("MockTransport: применено \(frames.count) кадров")
    }

    func keyPressHandler(_ handler: @escaping (Int) -> Void) {
        self.handler = handler
    }

    func simulateKeyPress(_ keyIndex: Int) {
        handler?(keyIndex)
    }

    func start() throws {
        LogStore.shared.append("MockTransport запущен")
    }

    func stop() {}
}

final class MSDTransport: KeyboardTransport {
    private var handler: ((Int) -> Void)?
    private let fileManager = FileManager.default

    func findVolume() -> URL? {
        guard let volumes = fileManager.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: []) else { return nil }
        for volume in volumes {
            let voptimus = volume.appendingPathComponent("VOPTIMUS", isDirectory: true)
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: voptimus.path, isDirectory: &isDirectory), isDirectory.boolValue {
                return voptimus
            }
        }
        return nil
    }

    func apply(frames: [Int: DisplayFrame]) async throws {
        throw MVPError.execution("MSD не поддерживает передачу кадров. Используйте основное окно для загрузки изображений; транспорт клавиатуры не реализован.")
    }

    func keyPressHandler(_ handler: @escaping (Int) -> Void) {
        self.handler = handler
    }

    func start() throws {
        guard findVolume() != nil else { throw MVPError.execution("Том VOPTIMUS не найден") }
        LogStore.shared.append("MSDTransport запущен")
    }

    func stop() {}

    func writeProjectJSON(_ project: ProjectConfig) throws {
        guard let volume = findVolume() else { throw MVPError.execution("Том VOPTIMUS не найден") }
        let data = try JSONEncoder().encode(project)
        try data.write(to: volume.appendingPathComponent("project.json"), options: .atomic)
    }

    func readProjectJSON() throws -> ProjectConfig? {
        guard let volume = findVolume() else { return nil }
        let url = volume.appendingPathComponent("project.json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try JSONDecoder().decode(ProjectConfig.self, from: data)
    }
}

final class LiveTransport: KeyboardTransport {
    func apply(frames: [Int: DisplayFrame]) async throws {
        throw MVPError.execution("LiveTransport не реализован — живой USB-протокол не используется")
    }
    func keyPressHandler(_ handler: @escaping (Int) -> Void) {}
    func start() throws { throw MVPError.execution("LiveTransport отключён") }
    func stop() {}
}

enum HIDHelper {
    static func fixCapsLockAndConsumerControl() throws {
        let matching = #"{"VendorID":1961,"ProductID":34,"DeviceUsagePage":12,"DeviceUsage":1}"#
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        process.arguments = ["property", "--matching", matching, "--set", #"{"DeviceEnabled":0}"#]
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            throw MVPError.execution("hidutil завершился с кодом \(process.terminationStatus)")
        }
        LogStore.shared.append("HID fix выполнен для VID 0x4d9/PID 0x22")
    }
}

final class LogStore: ObservableObject {
    static let shared = LogStore()
    @Published private(set) var entries: [String] = []

    var logURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("OptimusPopularisManager", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("MVP.log")
    }

    func append(_ message: String) {
        let line = "\(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .medium)): \(message)\n"
        DispatchQueue.main.async {
            self.entries.append(line)
            if self.entries.count > 500 { self.entries.removeFirst(self.entries.count - 500) }
        }
        if let handle = try? FileHandle(forWritingTo: logURL) {
            handle.seekToEndOfFile()
            handle.write(line.data(using: .utf8) ?? Data())
            try? handle.close()
        } else {
            try? line.write(to: logURL, atomically: true, encoding: .utf8)
        }
    }
}

final class ProjectStore: ObservableObject {
    static let shared = ProjectStore()
    @Published var project: ProjectConfig
    let url: URL

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("OptimusPopularisManager", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        url = directory.appendingPathComponent("Project.json")

        if let data = try? Data(contentsOf: url),
           let project = try? JSONDecoder().decode(ProjectConfig.self, from: data) {
            self.project = project
        } else {
            self.project = ProjectStore.defaultProject()
            try? JSONEncoder().encode(self.project).write(to: url)
        }
    }

    func save() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(project).write(to: url, options: .atomic)
    }

    static func defaultProject() -> ProjectConfig {
        let base = Layer(id: UUID(), name: "English & Control", priority: 10, enabled: true,
                         conditions: [.always], keys: [:])
        let context = Layer(id: UUID(), name: "Focused App", priority: 100, enabled: true,
                            conditions: [.appActive(bundleID: "com.apple.finder")], keys: [:])
        return ProjectConfig(layers: [base, context])
    }
}

@MainActor
final class ActionExecutor {
    struct Events: @unchecked Sendable {}

    var log: (String) -> Void = { _ in }

    func accessibilityTrusted(prompt: Bool = false) -> Bool {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = prompt ? [promptKey: true] as CFDictionary : [:] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func execute(action: ActionConfig) async throws {
        switch action {
        case .none, .defaultKey:
            return
        case .macro(let macro):
            try macro.validate()
            for step in macro.steps {
                try await executeStep(step)
            }
        case .automator(let path):
            try runProcess("/usr/bin/automator", [path])
        case .shortcut(let name):
            try runProcess("/usr/bin/shortcuts", ["run", name])
        case .applescript(let source):
            guard let script = NSAppleScript(source: source) else {
                throw MVPError.execution("Не удалось создать AppleScript")
            }
            var error: NSDictionary?
            script.executeAndReturnError(&error)
            if let error { throw MVPError.execution(error.description) }
        case .shell(let command):
            try runProcess("/bin/zsh", ["-lc", command])
        }
    }

    func executeStep(_ step: MacroStep) async throws {
        switch step {
        case .key(let code, let modifiers, let delay):
            try postKey(code: code, modifiers: modifiers)
            if delay > 0 { try await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000) }
        case .text(let text):
            guard accessibilityTrusted(prompt: true) else {
                throw MVPError.execution("Для вставки текста требуется разрешение Accessibility")
            }
            let source = CGEventSource(stateID: .hidSystemState)
            let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true)
            let characters = Array(text.utf16)
            characters.withUnsafeBufferPointer { buffer in
                event?.keyboardSetUnicodeString(stringLength: characters.count, unicodeString: buffer.baseAddress)
            }
            event?.post(tap: .cghidEventTap)
            let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            up?.post(tap: .cghidEventTap)
        case .delay(let ms):
            if ms > 0 { try await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000) }
        case .shell(let command):
            try runProcess("/bin/zsh", ["-lc", command])
        case .applescript(let source):
            guard let script = NSAppleScript(source: source) else { throw MVPError.execution("Не удалось создать AppleScript") }
            var error: NSDictionary?
            script.executeAndReturnError(&error)
            if let error { throw MVPError.execution(error.description) }
        case .automator(let path):
            try runProcess("/usr/bin/automator", [path])
        case .shortcut(let name):
            try runProcess("/usr/bin/shortcuts", ["run", name])
        case .clipboardRead:
            _ = NSPasteboard.general.string(forType: .string)
        case .clipboardWrite(let value):
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(value, forType: .string)
        }
    }

    private func postKey(code: UInt16, modifiers: [String]) throws {
        guard accessibilityTrusted(prompt: true) else {
            throw MVPError.execution("Для отправки клавиш требуется разрешение Accessibility")
        }
        var flags: CGEventFlags = []
        for modifier in modifiers {
            switch modifier.lowercased() {
            case "cmd", "command": flags.insert(.maskCommand)
            case "shift": flags.insert(.maskShift)
            case "option", "alt": flags.insert(.maskAlternate)
            case "control", "ctrl": flags.insert(.maskControl)
            default: break
            }
        }
        let source = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true)
        down?.flags = flags
        down?.post(tap: .cghidEventTap)
        let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false)
        up?.flags = flags
        up?.post(tap: .cghidEventTap)
    }

    private func runProcess(_ executable: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw MVPError.execution(error.localizedDescription)
        }
        if process.terminationStatus != 0 {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            throw MVPError.execution(output.isEmpty ? "Процесс завершился с кодом \(process.terminationStatus)" : output)
        }
    }
}

@MainActor
final class MVPModel: ObservableObject {
    @Published var project: ProjectConfig
    @Published var selectedLayerID: UUID?
    @Published var selectedKeyIndex: Int = 13
    @Published var resolved: [Int: (DisplayConfig?, ActionConfig?)] = [:]
    @Published var frames: [Int: DisplayFrame] = [:]
    @Published var logText: String = ""
    @Published var errorText: String?
    @Published var autoSwitching = true
    @Published var transportMode = "Mock"
    @Published var accessibilityStatus = false

    let store = ProjectStore.shared
    private let engine = LayerEngine()
    private let resolver = DisplayResolver()
    private let executor = ActionExecutor()
    private let mock = MockTransport()
    private let msd = MSDTransport()

    init() {
        project = store.project
        accessibilityStatus = executor.accessibilityTrusted()
        selectedLayerID = project.layers.first(where: { layer in
            layer.enabled && layer.conditions.contains(where: {
                if case .always = $0 { return true }
                return false
            })
        })?.id
            ?? project.layers.sorted { $0.priority > $1.priority }.first?.id
        executor.log = { [weak self] message in
            self?.logText = message
        }
        mock.keyPressHandler { [weak self] keyIndex in
            Task { await self?.executeKey(keyIndex) }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.Carbon.TISNotifySelectedKeyboardInputSourceChanged"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        refresh()
    }

    func refresh() {
        let context = ConditionEngine().currentContext()
        resolved = engine.resolve(project, context: context)
        var nextFrames: [Int: DisplayFrame] = [:]
        for index in 0..<78 {
            let display = resolved[index]?.0
            nextFrames[index] = resolver.resolve(display, keyIndex: index)
        }
        frames = nextFrames
        Task { @MainActor in
            do {
                if transportMode == "Mock" {
                    try await mock.apply(frames: nextFrames)
                } else if transportMode == "MSD" {
                    try await msd.apply(frames: nextFrames)
                } else {
                    throw MVPError.execution("Живой USB-транспорт не реализован. Для загрузки изображений используйте основное окно.")
                }
            } catch {
                errorText = error.localizedDescription
                LogStore.shared.append("Транспорт: \(error.localizedDescription)")
            }
        }
    }

    func executeKey(_ index: Int) async {
        guard let action = resolved[index]?.1 else { return }
        do {
            try await executor.execute(action: action)
            LogStore.shared.append("Клавиша \(index + 1): действие выполнено")
        } catch {
            errorText = error.localizedDescription
            LogStore.shared.append("Клавиша \(index + 1): \(error.localizedDescription)")
        }
    }

    func runAction(_ action: ActionConfig) async {
        do {
            try await executor.execute(action: action)
            LogStore.shared.append("Действие выполнено")
        } catch {
            errorText = error.localizedDescription
            LogStore.shared.append(error.localizedDescription)
        }
    }

    func runMacro(_ macro: Macro) async {
        do {
            try macro.validate()
            try await executor.execute(action: .macro(macro))
        } catch {
            errorText = error.localizedDescription
        }
    }

    func saveProject() {
        store.project = project
        do { try store.save(); LogStore.shared.append("Конфигурация сохранена") }
        catch { errorText = error.localizedDescription }
    }

    func addLayer() {
        let layer = Layer(id: UUID(), name: "Новый слой", priority: 50,
                          enabled: true, conditions: [.always], keys: [:])
        project.layers.append(layer)
        selectedLayerID = layer.id
        refresh()
    }

    func deleteSelectedLayer() {
        guard let id = selectedLayerID, project.layers.count > 1 else { return }
        project.layers.removeAll { $0.id == id }
        selectedLayerID = project.layers.first?.id
        refresh()
    }

    func keyConfig(for index: Int) -> KeyConfig {
        guard let id = selectedLayerID,
              let layer = project.layers.first(where: { $0.id == id }) else { return KeyConfig(display: nil, action: nil) }
        return layer.keys[index] ?? KeyConfig(display: nil, action: nil)
    }

    func setKeyConfig(_ config: KeyConfig, for index: Int) {
        guard let id = selectedLayerID,
              let layerIndex = project.layers.firstIndex(where: { $0.id == id }) else { return }
        project.layers[layerIndex].keys[index] = config
        refresh()
    }

    func resetSelectedKey() {
        setKeyConfig(KeyConfig(display: nil, action: nil), for: selectedKeyIndex)
    }

    func applyMSD() async {
        guard transportMode == "MSD" else { return }
        do {
            try msd.start()
            try await msd.apply(frames: frames)
        } catch {
            errorText = error.localizedDescription
        }
    }

    func fixAccessibility() {
        _ = executor.accessibilityTrusted(prompt: true)
        refreshAccessibilityStatus()
        if !accessibilityStatus,
           let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(settingsURL)
            errorText = "Добавьте Optimus Popularis Manager в разделе Accessibility, затем нажмите «Проверить доступ»."
        }
    }

    func refreshAccessibilityStatus() {
        accessibilityStatus = executor.accessibilityTrusted()
    }
}

struct MVPKeyboardView: View {
    @ObservedObject var model: MVPModel

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(48), spacing: 5), count: 13), spacing: 5) {
                ForEach(0..<78, id: \.self) { index in
                    Button {
                        model.selectedKeyIndex = index
                        Task { await model.executeKey(index) }
                    } label: {
                        VStack(spacing: 2) {
                            keyImage(frame: model.frames[index])
                            Text("\(index + 1)")
                                .font(.caption2)
                        }
                        .frame(width: 48, height: 48)
                        .background(model.selectedKeyIndex == index ? Color.accentColor.opacity(0.35) : Color(nsColor: .controlBackgroundColor))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(model.selectedKeyIndex == index ? Color.accentColor : Color.secondary.opacity(0.35), lineWidth: 1))
                        .cornerRadius(7)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
        }
    }

    @ViewBuilder
    private func keyImage(frame: DisplayFrame?) -> some View {
        if let frame, let text = frame.text {
            if frame.kind == .picture, let image = NSImage(contentsOfFile: text) {
                Image(nsImage: image).resizable().scaledToFit().frame(height: 26)
            } else {
                Text(text).font(.system(size: 8)).lineLimit(2).multilineTextAlignment(.center)
            }
        } else {
            Text("—").font(.caption)
        }
    }
}

struct MVPInspectorView: View {
    @ObservedObject var model: MVPModel
    @State private var textValue = ""
    @State private var fontSize = 16.0
    @State private var colorHex = "#FFFFFF"
    @State private var dateFormat = "HH:mm"
    @State private var picturePath = ""
    @State private var actionKind = "none"
    @State private var actionValue = ""
    @State private var macroSteps: [MacroStep] = []
    @State private var macroName = "Macro"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Клавиша \(model.selectedKeyIndex + 1)")
                    .font(.title3.bold())

                GroupBox("Display") {
                    VStack(alignment: .leading, spacing: 8) {
                        let config = model.keyConfig(for: model.selectedKeyIndex)
                        displayPicker(config: config)
                        if case .text(let text, let size, let color)? = config.display {
                            TextField("Текст", text: Binding(get: { text }, set: { updateText($0, size: size, color: color) }))
                            HStack {
                                TextField("Размер", value: Binding(get: { size }, set: { updateText(text, size: $0, color: color) }), format: .number)
                                TextField("Цвет", text: Binding(get: { color }, set: { updateText(text, size: size, color: $0) }))
                            }
                        }
                        if case .picture(let path)? = config.display {
                            HStack {
                                Text(path.isEmpty ? "Изображение не выбрано" : (path as NSString).lastPathComponent)
                                    .lineLimit(1)
                                Spacer()
                                Button("Выбрать") { choosePicture() }
                            }
                        }
                        if case .dateTime(let format)? = config.display {
                            TextField("Формат даты", text: Binding(get: { format }, set: { model.setKeyConfig(updateDisplay(config, .dateTime(format: $0)), for: model.selectedKeyIndex) }))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
                }

                GroupBox("Action") {
                    VStack(alignment: .leading, spacing: 8) {
                        let config = model.keyConfig(for: model.selectedKeyIndex)
                        actionPicker(config: config)
                        switch config.action {
                        case .macro(let macro)?:
                            macroEditor(macro: macro)
                        case .automator(let path)?:
                            TextField("Workflow", text: Binding(get: { path }, set: { model.setKeyConfig(updateAction(config, .automator(path: $0)), for: model.selectedKeyIndex) }))
                        case .shortcut(let name)?:
                            TextField("Имя сценария", text: Binding(get: { name }, set: { model.setKeyConfig(updateAction(config, .shortcut(name: $0)), for: model.selectedKeyIndex) }))
                        case .applescript(let source)?:
                            TextEditor(text: Binding(get: { source }, set: { model.setKeyConfig(updateAction(config, .applescript(source: $0)), for: model.selectedKeyIndex) })).frame(height: 90)
                        case .shell(let command)?:
                            TextField("Команда", text: Binding(get: { command }, set: { model.setKeyConfig(updateAction(config, .shell(command: $0)), for: model.selectedKeyIndex) }))
                        default:
                            EmptyView()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
                }

                HStack {
                    Button("Reset key") { model.resetSelectedKey() }
                    Spacer()
                    Button("Save") { model.saveProject() }
                    Button("Run") {
                        let action = model.keyConfig(for: model.selectedKeyIndex).action
                        if let action { Task { await model.runAction(action) } }
                    }
                }
            }
            .padding(12)
        }
    }

    private func displayPicker(config: KeyConfig) -> some View {
        Picker("Display", selection: Binding(get: {
            if case .picture = config.display { return "picture" }
            if case .text = config.display { return "text" }
            if case .dateTime = config.display { return "dateTime" }
            return "nothing"
        }, set: { mode in
            let display: DisplayConfig
            switch mode {
            case "picture": display = .picture(path: "")
            case "text": display = .text(text: "Текст", fontSize: 16, colorHex: "#FFFFFF")
            case "dateTime": display = .dateTime(format: "HH:mm")
            default: display = .nothing
            }
            model.setKeyConfig(updateDisplay(config, display), for: model.selectedKeyIndex)
        })) {
            Text("Ничего").tag("nothing")
            Text("Picture").tag("picture")
            Text("Text").tag("text")
            Text("Date & Time").tag("dateTime")
        }
    }

    private func actionPicker(config: KeyConfig) -> some View {
        Picker("Action", selection: Binding(get: {
            switch config.action {
            case .macro: return "macro"
            case .automator: return "automator"
            case .shortcut: return "shortcut"
            case .applescript: return "applescript"
            case .shell: return "shell"
            case .defaultKey: return "defaultKey"
            default: return "none"
            }
        }, set: { mode in
            let action: ActionConfig
            switch mode {
            case "macro": action = .macro(Macro(name: "Новый макрос", steps: []))
            case "automator": action = .automator(path: "")
            case "shortcut": action = .shortcut(name: "")
            case "applescript": action = .applescript(source: "")
            case "shell": action = .shell(command: "")
            case "defaultKey": action = .defaultKey
            default: action = .none
            }
            model.setKeyConfig(updateAction(config, action), for: model.selectedKeyIndex)
        })) {
            Text("Нет").tag("none")
            Text("Default key").tag("defaultKey")
            Text("Макрос").tag("macro")
            Text("Automator").tag("automator")
            Text("Shortcuts").tag("shortcut")
            Text("AppleScript").tag("applescript")
            Text("Shell").tag("shell")
        }
    }

    private func macroEditor(macro: Macro) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Имя макроса", text: Binding(get: { macro.name }, set: { model.setKeyConfig(updateAction(model.keyConfig(for: model.selectedKeyIndex), .macro(Macro(name: $0, steps: macro.steps))), for: model.selectedKeyIndex) }))
            Text("\(macro.steps.count)/32 шагов")
                .foregroundColor(macro.steps.count > 32 ? .red : .secondary)

            ForEach(Array(macro.steps.enumerated()), id: \.offset) { item in
                HStack {
                    Text(item.element.summary).lineLimit(1)
                    Spacer()
                    Button("↑") { moveMacroStep(macro, item.offset, -1) }.disabled(item.offset == 0)
                    Button("↓") { moveMacroStep(macro, item.offset, 1) }.disabled(item.offset == macro.steps.count - 1)
                    Button("−") { removeMacroStep(macro, item.offset) }
                }
            }

            Menu("Добавить шаг") {
                Button("Текст") { addMacroStep(macro, .text("test")) }
                Button("Пауза") { addMacroStep(macro, .delay(ms: 100)) }
                Button("Клавиша") { addMacroStep(macro, .key(keyCode: 0, modifiers: [], delayMs: 100)) }
                Button("Shortcuts") { addMacroStep(macro, .shortcut(name: "My Shortcut")) }
                Button("Shell") { addMacroStep(macro, .shell(command: "printf test")) }
                Button("Automator") { addMacroStep(macro, .automator(path: "")) }
            }
            .disabled(macro.steps.count >= 32)

            Button("Run macro") {
                Task { await model.runMacro(macro) }
            }
        }
    }

    private func choosePicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let config = model.keyConfig(for: model.selectedKeyIndex)
        model.setKeyConfig(updateDisplay(config, .picture(path: url.path)), for: model.selectedKeyIndex)
    }

    private func updateText(_ text: String, size: Double, color: String) {
        let config = model.keyConfig(for: model.selectedKeyIndex)
        model.setKeyConfig(updateDisplay(config, .text(text: text, fontSize: size, colorHex: color)), for: model.selectedKeyIndex)
    }

    private func updateDisplay(_ config: KeyConfig, _ display: DisplayConfig) -> KeyConfig {
        KeyConfig(display: display, action: config.action)
    }

    private func updateAction(_ config: KeyConfig, _ action: ActionConfig) -> KeyConfig {
        KeyConfig(display: config.display, action: action)
    }

    private func addMacroStep(_ macro: Macro, _ step: MacroStep) {
        var newMacro = macro
        if newMacro.steps.count < 32 {
            newMacro.steps.append(step)
            replaceMacro(newMacro)
        }
    }

    private func removeMacroStep(_ macro: Macro, _ index: Int) {
        var newMacro = macro
        newMacro.steps.remove(at: index)
        replaceMacro(newMacro)
    }

    private func moveMacroStep(_ macro: Macro, _ index: Int, _ offset: Int) {
        var newMacro = macro
        let target = index + offset
        guard target >= 0 && target < newMacro.steps.count else { return }
        newMacro.steps.swapAt(index, target)
        replaceMacro(newMacro)
    }

    private func replaceMacro(_ macro: Macro) {
        let config = model.keyConfig(for: model.selectedKeyIndex)
        model.setKeyConfig(updateAction(config, .macro(macro)), for: model.selectedKeyIndex)
    }
}

struct MVPLayerSidebar: View {
    @ObservedObject var model: MVPModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Слои").font(.headline)
                Spacer()
                Button("+") { model.addLayer() }
            }
            List(selection: $model.selectedLayerID) {
                ForEach(model.project.layers.sorted { $0.priority > $1.priority }) { layer in
                    VStack(alignment: .leading) {
                        Text(layer.name).font(.body)
                        Text("Приоритет \(layer.priority)").font(.caption).foregroundColor(.secondary)
                    }
                    .tag(layer.id)
                }
                .onDelete { offsets in
                    let sorted = model.project.layers.sorted { $0.priority > $1.priority }
                    for offset in offsets {
                        model.project.layers.removeAll { $0.id == sorted[offset].id }
                    }
                    model.refresh()
                }
            }
            .listStyle(.sidebar)

            if let index = model.project.layers.firstIndex(where: { $0.id == model.selectedLayerID }) {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Enabled", isOn: Binding(get: { model.project.layers[index].enabled }, set: { model.project.layers[index].enabled = $0; model.refresh() }))
                    Stepper("Priority: \(model.project.layers[index].priority)", value: Binding(get: { model.project.layers[index].priority }, set: { model.project.layers[index].priority = $0; model.refresh() }))
                    Text("Условия").font(.caption.bold())
                    ForEach(Array(model.project.layers[index].conditions.enumerated()), id: \.offset) { item in
                        Text(item.element.summary).font(.caption)
                    }
                    Menu("Добавить условие") {
                        Button("Всегда") { model.project.layers[index].conditions = [.always]; model.refresh() }
                        Button("Активное приложение") { model.project.layers[index].conditions.append(.appActive(bundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")); model.refresh() }
                        Button("Запущенное приложение") { model.project.layers[index].conditions.append(.appRunning(bundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")); model.refresh() }
                        Button("Язык ввода") { model.project.layers[index].conditions.append(.language(code: ConditionEngine.currentInputSourceCode() ?? "")); model.refresh() }
                    }
                    TextField("Название", text: Binding(get: { model.project.layers[index].name }, set: { model.project.layers[index].name = $0 }))
                    Button("Удалить слой") { model.deleteSelectedLayer() }.foregroundColor(.red)
                }
                .padding(.horizontal, 8)
            }
        }
    }
}

struct MVPMainView: View {
    @ObservedObject var model: MVPModel

    var body: some View {
        HStack(spacing: 0) {
            MVPLayerSidebar(model: model)
                .frame(width: 220)
                .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Virtual keyboard").font(.headline)
                    Spacer()
                    Text(model.accessibilityStatus ? "Accessibility: OK" : "Accessibility: требуется")
                        .font(.caption)
                        .foregroundColor(model.accessibilityStatus ? .green : .orange)
                    Button(model.accessibilityStatus ? "Проверить доступ" : "Настроить доступ") {
                        if model.accessibilityStatus {
                            model.refreshAccessibilityStatus()
                        } else {
                            model.fixAccessibility()
                        }
                    }
                    Picker("Режим", selection: $model.transportMode) {
                        Text("Mock — только экран").tag("Mock")
                        Text("MSD — не поддерживается").tag("MSD")
                        Text("Live — недоступен").tag("Live")
                    }
                    .frame(width: 205)
                    Button("Test Layer") { model.refresh() }
                    Button("Test MSD") {
                        model.transportMode = "MSD"
                        Task { await model.applyMSD() }
                    }
                    Button("Run selected") {
                        let action = model.keyConfig(for: model.selectedKeyIndex).action
                        if let action { Task { await model.runAction(action) } }
                    }
                }
                .padding(.horizontal, 12)

                MVPKeyboardView(model: model)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let error = model.errorText {
                    Text(error).foregroundColor(.red).lineLimit(2).padding(.horizontal)
                }
            }
            .frame(minWidth: 760)

            Divider()

            MVPInspectorView(model: model)
                .frame(width: 340)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 1320, minHeight: 760)
        .onAppear {
            model.refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshAccessibilityStatus()
        }
    }
}

@objc(OPMMVPViewController)
@MainActor
public final class OPMMVPViewController: NSViewController {
    private let model = MVPModel()

    public override func loadView() {
        let hosting = NSHostingView(rootView: MVPMainView(model: model))
        hosting.frame = NSRect(x: 0, y: 0, width: 1320, height: 760)
        self.view = hosting
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        installToolsMenu()
        model.refresh()
    }

    private func installToolsMenu() {
        guard let mainMenu = NSApp.mainMenu else { return }
        let toolsTitle = "Tools"
        if let existing = mainMenu.items.first(where: { $0.title == toolsTitle }) {
            existing.submenu?.removeAllItems()
            for item in menuItems() { existing.submenu?.addItem(item) }
        } else {
            let toolsMenu = NSMenu(title: toolsTitle)
            for item in menuItems() { toolsMenu.addItem(item) }
            let toolsItem = NSMenuItem(title: toolsTitle, action: nil, keyEquivalent: "")
            toolsItem.submenu = toolsMenu
            mainMenu.addItem(toolsItem)
        }
    }

    private func menuItems() -> [NSMenuItem] {
        let menuItem = NSMenuItem(title: "Enable Auto Switching", action: #selector(toggleAutoSwitching(_:)), keyEquivalent: "")
        menuItem.target = self
        menuItem.state = model.autoSwitching ? .on : .off

        let fixingItem = NSMenuItem(title: "Fix Caps Lock / Consumer Control", action: #selector(fixHID(_:)), keyEquivalent: "")
        fixingItem.target = self
        let logsItem = NSMenuItem(title: "Open Logs", action: #selector(openLogs(_:)), keyEquivalent: "")
        logsItem.target = self
        return [menuItem, fixingItem, logsItem]
    }

    @objc private func toggleAutoSwitching(_ sender: NSMenuItem) {
        model.autoSwitching.toggle()
        sender.state = model.autoSwitching ? .on : .off
        if model.autoSwitching { model.refresh() }
    }

    @objc private func fixHID(_ sender: Any?) {
        do {
            try HIDHelper.fixCapsLockAndConsumerControl()
            NSAlert.runMessage("HID-настройка применена", "hidutil запущен для VID 0x4d9/PID 0x22. Настройка может сбрасываться после перезагрузки.")
        } catch {
            NSAlert.runMessage("HID-настройка не применена", error.localizedDescription)
        }
    }

    @objc private func openLogs(_ sender: Any?) {
        NSWorkspace.shared.selectFile(LogStore.shared.logURL.path,
                                      inFileViewerRootedAtPath: LogStore.shared.logURL.deletingLastPathComponent().path)
    }
}

private extension NSAlert {
    static func runMessage(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
