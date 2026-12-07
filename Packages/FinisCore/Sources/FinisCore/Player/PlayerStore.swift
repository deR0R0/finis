import Foundation

public enum PlayerStoreError: Error, Equatable, Sendable {
    case planetNotOwned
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
    public func update(_ change: (inout PlayerProfile) throws -> Void) throws {
        var next = profile
        try change(&next)
        guard next != profile else { return }
        try repository.save(next)
        profile = next
        onChange?(next)
    }

    public func setFocusPlanet(_ planet: PlanetID) throws {
        try update { profile in
            guard profile.setFocusPlanet(planet) else { throw PlayerStoreError.planetNotOwned }
        }
    }
}
