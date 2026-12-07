import Foundation

public struct CodableRepository<Value: Codable> {
    private let store: any KeyValueStore
    private let key: String
    private let defaultValue: Value

    public init(store: any KeyValueStore, key: String, defaultValue: Value) {
        self.store = store
        self.key = key
        self.defaultValue = defaultValue
    }

    public func load() -> Value {
        guard let data = store.data(forKey: key) else { return defaultValue }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(Value.self, from: data)) ?? defaultValue
    }

    public func save(_ value: Value) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        store.set(try encoder.encode(value), forKey: key)
    }
}
