import Foundation
import Darwin

/// Only an authenticated status response may enroll a unit. A fresh address
/// lookup checks routing on a trusted LAN. TXT records never enroll a Hub.
public enum HubBinding {
    public static func factoryID(_ value: String?) -> String? {
        guard let value, value.utf8.count == 21,
              value.utf8.enumerated().allSatisfy({ $0.offset == 14 ? $0.element == 45 : (48...57).contains($0.element) })
        else { return nil }
        return value
    }

    static func numeric(_ host: String) -> Bool {
        var v4 = in_addr()
        var v6 = in6_addr()
        return inet_pton(AF_INET, host, &v4) == 1 || inet_pton(AF_INET6, host, &v6) == 1
    }

    static func matches(_ host: String, unit: String, resolve: (String) -> Set<String>) -> Bool {
        guard factoryID(unit) != nil, numeric(host) || self.unit(named: host) != nil else { return false }
        return doubt(host, unit: unit, resolve: resolve) == nil
    }

    /// The Hub that a `harmony-ng-<hub_id>.local` name stands for.
    private static func unit(named host: String) -> String? {
        let name = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard name.hasPrefix("harmony-ng-"), name.hasSuffix(".local") else { return nil }
        return factoryID(String(name.dropFirst(11).dropLast(6)))
    }

    /// Nil when `host` is the Hub `unit`.
    static func doubt(_ host: String, unit: String, resolve: (String) -> Set<String>) -> HubDoubt? {
        if let named = self.unit(named: host) { return named == unit ? nil : .other }
        // Lookups are IPv4 only, so they say nothing about an IPv6 address.
        guard !host.contains(":") else { return .unknown }
        let saved = resolve("harmony-ng-\(unit).local")
        guard !saved.isEmpty else { return .unknown }
        let here = numeric(host) ? [host] : resolve(host)
        if here == saved { return nil }
        return here.isDisjoint(with: saved) && !here.isEmpty ? .other : .unknown
    }

    static func addresses(_ name: String) -> Set<String> {
        var head: UnsafeMutablePointer<addrinfo>?
        var hints = addrinfo()
        hints.ai_family = AF_INET
        guard getaddrinfo(name, nil, &hints, &head) == 0, let first = head else { return [] }
        defer { freeaddrinfo(first) }
        var result = Set<String>()
        while let item = head {
            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(item.pointee.ai_addr, item.pointee.ai_addrlen, &buffer,
                           socklen_t(buffer.count), nil, 0, NI_NUMERICHOST) == 0 {
                result.insert(String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self))
            }
            head = item.pointee.ai_next
        }
        return result
    }

    public static func permits(_ origin: URL, unit: String?) async -> Bool {
        guard let host = origin.host(percentEncoded: false) else { return false }
        guard let unit else {
            // Legacy named origins remain exact. Never replay an unbound
            // legacy credential to a reassignable LAN address.
            return !numeric(host) || host == "127.0.0.1" || host == "::1"
        }
        return await Task.detached { matches(host, unit: unit, resolve: addresses) }.value
    }
}

extension HubKeychain {
    // Non-secret routing index. Keychain holds the sole copy of the grant.
    private var indexKey: String { service + ".unitOrigins.v1" }
    private var bindings: [String: String] {
        UserDefaults.standard.dictionary(forKey: indexKey) as? [String: String] ?? [:]
    }

    /// The Hub that proved itself at `origin`. Kept after a sign-out, so the next one still checks it.
    public func savedUnit(_ origin: String) -> String? { bindings[origin] }

    /// Ties `origin` to the Hub that proved it is `unit`. The sign-in of a Hub it replaced goes.
    public func bind(_ unit: String, to origin: String) {
        guard HubBinding.factoryID(unit) != nil else { return }
        var map = bindings.filter { $0.value != unit }
        if let replaced = map[origin] { try? remove(unitID: replaced) }
        map[origin] = unit
        UserDefaults.standard.set(map, forKey: indexKey)
    }

    public func localAccess(_ origin: String) throws -> HubAccess? {
        if let unit = bindings[origin] { return try read(unitID: unit) }
        return try read(origin)
    }

    /// Removes the saved sign-in, not which Hub it was for.
    public func removeLocal(_ origin: String) throws {
        if let unit = savedUnit(origin) { try remove(unitID: unit) }
        try remove(origin)
    }

    /// Once the Hub leaves the list, any Hub may sign in at its address.
    public func forgetLocal(_ origin: String) throws {
        try removeLocal(origin)
        UserDefaults.standard.set(bindings.filter { $0.key != origin }, forKey: indexKey)
    }

    public func save(_ grant: HubAccess, at origin: String) throws {
        guard let unit = grant.unitID else {
            // A Hub that gives no id has replaced the one saved here.
            if savedUnit(origin) != nil { try forgetLocal(origin) }
            return try add(grant, for: origin)
        }
        try add(grant, forUnitID: unit)
        bind(unit, to: origin)
    }

    public func candidate(for url: URL) async throws -> HubAccess? {
        let origin = url.absoluteString
        let map = bindings
        // Restrict moves to the previously approved scheme and port.
        var match: (unit: String, saved: Result<HubAccess?, Error>)?
        for (old, unit) in map {
            guard let prior = URL(string: old), prior.scheme == url.scheme, prior.port == url.port else { continue }
            // A signed-out Hub has nothing to offer: skip its slow lookup.
            let saved = Result { try read(unitID: unit) }
            if case .success(nil) = saved { continue }
            guard await HubBinding.permits(url, unit: unit) else { continue }
            guard match == nil, map[origin] == nil || map[origin] == unit else { return nil }
            match = (unit, saved)
        }
        if let match {
            guard let saved = try match.saved.get(), saved.unitID == match.unit else { return nil }
            return saved
        }
        guard map[origin] == nil, await HubBinding.permits(url, unit: nil) else { return nil }
        return try read(origin)
    }
}
