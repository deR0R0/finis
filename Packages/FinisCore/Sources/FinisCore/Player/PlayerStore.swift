import Foundation

public enum PlayerStoreError: Error, Equatable, Sendable {
    case notOwned
}

/// The single owner of the player's profile and its persistence. Every mutation goes
/// through `update`, which saves before publishing and then notifies `onChange`.
@MainActor
public final class PlayerStore {
    public private(set) var profile: PlayerProfile
    public var onChange: (@MainActor (PlayerProfile) -> Void)?

    private let repository: CodableRepository<PlayerProfile>

    public init(repository: CodableRepository<PlayerProfile>) {
        self.repository = repository
        profile = repository.load()
    }

    /// Applies `change` to a copy of the profile and commits it only if the change and
    /// the save both succeed.
    @discardableResult
    public func update<Result>(_ change: (inout PlayerProfile) throws -> Result) throws -> Result {
        var next = profile
        let result = try change(&next)
        guard next != profile else { return result }
        try repository.save(next)
        profile = next
        onChange?(next)
        return result
    }

    public func setFocus(_ collectible: CollectibleID) throws {
        try update { profile in
            guard profile.setFocus(collectible) else { throw PlayerStoreError.notOwned }
        }
    }
}
