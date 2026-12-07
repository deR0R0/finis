import Foundation

public struct AppSettings: Codable, Equatable, Sendable {
    public var defaultSessionDuration: TimeInterval
    public var twinklingStars: Bool
    public var deepFocus: DeepFocusSettings

    public init(
        defaultSessionDuration: TimeInterval = 25 * 60,
        twinklingStars: Bool = true,
        deepFocus: DeepFocusSettings = DeepFocusSettings()
    ) {
        self.defaultSessionDuration = defaultSessionDuration
        self.twinklingStars = twinklingStars
        self.deepFocus = deepFocus
    }

    private enum CodingKeys: String, CodingKey {
        case defaultSessionDuration
        case twinklingStars
        case deepFocus
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        defaultSessionDuration = try values.decodeIfPresent(
            TimeInterval.self,
            forKey: .defaultSessionDuration
        ) ?? 25 * 60
        twinklingStars = try values.decodeIfPresent(Bool.self, forKey: .twinklingStars) ?? true
        deepFocus = try values.decodeIfPresent(DeepFocusSettings.self, forKey: .deepFocus) ?? DeepFocusSettings()
    }
}
