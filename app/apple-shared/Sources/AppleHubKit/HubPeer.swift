import Foundation

/// Why a sign-in stopped. The person can go on, knowing it.
public enum HubDoubt: Sendable, Equatable {
    /// Another Hub answers at the address.
    case other
    /// Nothing there says which Hub it is.
    case unknown

    public var warning: String {
        switch self {
        case .other: "A different Hub now uses this address. Choose your Hub again in the list, or continue if you replaced it."
        case .unknown: "Couldn’t confirm that this is your saved Hub. Another device may be using its address. Continue only if you’re sure."
        }
    }

    /// The button that signs in all the same.
    public var action: String {
        switch self {
        case .other: "Sign in to the new Hub"
        case .unknown: "Sign in anyway"
        }
    }
}

/// The Hub a password is for. An address can pass to another device, and before a sign-in only
/// the Hub's mDNS answer names it. That tells Hubs apart on a trusted network. It is no proof
/// against someone who forges the answer.
public struct HubPeer: Sendable {
    private let unit: String?
    private let accepted: HubDoubt?
    private let resolve: @Sendable (String) -> Set<String>

    /// `unit` is nil before the first sign-in: any Hub will do. `accepted` is the doubt the person
    /// chose to pass over.
    public init(unit: String?, accepting accepted: HubDoubt? = nil) {
        self.init(unit: unit, accepting: accepted, resolve: HubBinding.addresses)
    }

    init(unit: String?, accepting accepted: HubDoubt?, resolve: @escaping @Sendable (String) -> Set<String>) {
        self.unit = HubBinding.factoryID(unit)
        self.accepted = accepted
        self.resolve = resolve
    }

    var isKnown: Bool { unit != nil }

    /// Before the password is sent.
    func check(_ origin: URL) async throws {
        // Who accepts another Hub also accepts one that does not name itself.
        guard let unit, accepted != .other else { return }
        try settle(await doubt(at: origin, unit: unit))
    }

    /// Once the Hub gave its own `hub_id`.
    func check(id: String?) throws {
        guard let unit else { return }
        try settle(id == unit ? nil : .other)
    }

    private func settle(_ doubt: HubDoubt?) throws {
        guard let doubt, accepted != doubt, accepted != .other else { return }
        throw HubError.doubtful(doubt)
    }

    private func doubt(at origin: URL, unit: String) async -> HubDoubt? {
        // The certificate already ties the name to its server.
        if origin.scheme?.lowercased() == "https" { return nil }
        // The mDNS answer is about the Hub's own port only.
        guard origin.port == 8089, let host = origin.host(percentEncoded: false) else { return .unknown }
        let resolve = resolve
        // The lookup blocks its thread.
        return await Task.detached { HubBinding.doubt(host, unit: unit, resolve: resolve) }.value
    }
}
