import AlarmCore
import Foundation

@MainActor
final class JSONFileAlarmRepository: AlarmRepository {
    private let url: URL

    init(fileManager: FileManager = .default) {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        // Creating Application Support only fails if the sandbox is broken; save() will report it.
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        url = directory.appending(path: "alarms.json")
    }

    func load() throws -> [Alarm] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try JSONDecoder().decode([Alarm].self, from: Data(contentsOf: url))
    }

    func save(_ alarms: [Alarm]) throws {
        try JSONEncoder().encode(alarms).write(to: url, options: .atomic)
    }
}

@MainActor
final class UserDefaultsSettingsRepository: SettingsRepository {
    private let defaults: UserDefaults
    private let key = "alarmSettings"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> AlarmSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(AlarmSettings.self, from: data) else {
            return AlarmSettings()
        }
        return settings
    }

    func save(_ settings: AlarmSettings) {
        // Encoding a plain Codable struct cannot fail.
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}

@MainActor
final class UserDefaultsKeyValueStore: KeyValueStoring {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func data(forKey key: String) -> Data? { defaults.data(forKey: key) }

    func set(_ data: Data?, forKey key: String) { defaults.set(data, forKey: key) }
}
