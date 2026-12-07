import Foundation

public struct AppSettings: Codable, Equatable, Sendable {
    public var defaultSessionDuration: TimeInterval
    public var twinklingStars: Bool

    public init(defaultSessionDuration: TimeInterval = 25 * 60, twinklingStars: Bool = true) {
        self.defaultSessionDuration = defaultSessionDuration
        self.twinklingStars = twinklingStars
    }

    private enum CodingKeys: String, CodingKey {
        case defaultSessionDuration
        case twinklingStars
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        defaultSessionDuration = try values.decodeIfPresent(
            TimeInterval.self,
            forKey: .defaultSessionDuration
        ) ?? 25 * 60
        twinklingStars = try values.decodeIfPresent(Bool.self, forKey: .twinklingStars) ?? true
    }
}
