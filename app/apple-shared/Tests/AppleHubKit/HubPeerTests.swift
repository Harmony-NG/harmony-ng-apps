import Foundation
import Testing
@testable import AppleHubKit

private let saved = "12345678901234-123456"
private let stranger = "12345678901234-654321"

/// Any host answers as the Hub `saved`, except `*.invalid`, which is the Hub `stranger`.
private final class HubStub: URLProtocol, @unchecked Sendable {
    static let lock = NSLock()
    nonisolated(unsafe) static var seen = [String: [String]]()
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let url = request.url!
        Self.lock.withLock { Self.seen[url.host!, default: []].append(url.path) }
        let id = url.host!.hasSuffix(".invalid") ? stranger : saved
        let body = switch url.path {
        case "/api/auth/token": #"{"access_token":"temporary"}"#
        case "/api/status": #"{"hub_name":"Den","hub_id":"\#(id)"}"#
        default: #"{"ok":true}"#
        }
        let http = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// Signs in at `address`, where the saved Hub's mDNS name leads to `answer`. Gives what the Hub was asked.
private func signIn(_ address: String, unit: String? = saved, accepting: HubDoubt? = nil,
                    answer: Set<String> = []) async throws -> (requests: [String], error: HubError?, token: String?) {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [HubStub.self]
    let api = try HubClient(address: address, session: URLSession(configuration: config))
    let host = try #require(api.origin.host())
    HubStub.lock.withLock { HubStub.seen[host] = nil }
    let peer = HubPeer(unit: unit, accepting: accepting) { $0 == "harmony-ng-\(saved).local" ? answer : [] }
    var failure: HubError?
    do { try await api.login(username: "alex", password: "fixture", to: peer) }
    catch { failure = try #require(error as? HubError) }
    return (HubStub.lock.withLock { HubStub.seen[host] ?? [] }, failure, await api.sessionToken())
}

@Suite(.serialized) struct HubPeerTests {
    @Test func sameHubSignsInWithoutAQuestion() async throws {
        for (address, answer) in [("192.0.2.1", Set(["192.0.2.1"])), ("harmony-ng-\(saved).local", [])] {
            let result = try await signIn(address, answer: answer)
            #expect(result.error == nil && result.token == "temporary")
            #expect(result.requests == ["/api/auth/token", "/api/status"])
        }
    }

    @Test func passwordStaysHereUntilTheHubIsConfirmed() async throws {
        for (address, answer, doubt) in [
            ("192.0.2.2", Set(["192.0.2.9"]), HubDoubt.other),
            ("harmony-ng-\(stranger).local", [], .other),
            ("192.0.2.3", [], .unknown),
            ("192.0.2.3", ["192.0.2.3", "192.0.2.9"], .unknown),
            ("[2001:db8::1]", ["192.0.2.9"], .unknown),
            // The mDNS answer is about the Hub's own port only.
            ("192.0.2.4:8090", ["192.0.2.4"], .unknown)
        ] {
            let result = try await signIn(address, answer: answer)
            #expect(result.error == .doubtful(doubt), "\(address)")
            #expect(result.requests.isEmpty, "\(address)")
        }
    }

    @Test func aDoubtStopsUntilThePersonAcceptsIt() async throws {
        #expect(try await signIn("192.0.2.5", accepting: .unknown).token == "temporary")
        #expect(try await signIn("192.0.2.5", accepting: .other).token == "temporary")
        #expect(try await signIn("192.0.2.5", accepting: .other, answer: ["192.0.2.9"]).token == "temporary")
        let worse = try await signIn("192.0.2.5", accepting: .unknown, answer: ["192.0.2.9"])
        #expect(worse.error == .doubtful(.other) && worse.requests.isEmpty)
    }

    @Test func aSessionOnTheWrongHubIsEnded() async throws {
        for (address, accepting) in [("https://wrong.invalid", nil), ("wrong.invalid", HubDoubt.unknown)] {
            let result = try await signIn(address, accepting: accepting)
            #expect(result.error == .doubtful(.other) && result.token == nil)
            #expect(result.requests == ["/api/auth/token", "/api/status", "/api/auth/logout"])
        }
        #expect(try await signIn("wrong.invalid", accepting: .other).token == "temporary")
    }

    @Test func aCertificateOrAFirstSignInNeedsNoAnswer() async throws {
        #expect(try await signIn("https://192.0.2.6").token == "temporary")
        let first = try await signIn("http://192.0.2.7", unit: nil)
        #expect(first.token == "temporary" && first.requests == ["/api/auth/token"])
    }

    @Test func aNamedHostIsComparedByAddress() {
        func doubt(_ here: Set<String>) -> HubDoubt? {
            HubBinding.doubt("hub.lan", unit: saved) { $0 == "hub.lan" ? here : ["192.0.2.1"] }
        }
        #expect(doubt(["192.0.2.1"]) == nil)
        #expect(doubt(["192.0.2.2"]) == .other)
        #expect(doubt([]) == .unknown)
        // Saved tokens keep the stricter rule.
        #expect(!HubBinding.matches("hub.lan", unit: saved) { _ in ["192.0.2.1"] })
    }

    @Test func theSavedHubOutlivesItsSignIn() throws {
        let service = "HubPeerTests." + UUID().uuidString
        let vault = HubKeychain(service: service)
        defer { UserDefaults.standard.removeObject(forKey: service + ".unitOrigins.v1") }
        let origin = "http://192.0.2.1:8089"
        vault.bind(saved, to: origin)
        try vault.removeLocal(origin)
        #expect(vault.savedUnit(origin) == saved)
        #expect(try vault.localAccess(origin) == nil)
        vault.bind(stranger, to: origin)
        #expect(vault.savedUnit(origin) == stranger)
        try vault.forgetLocal(origin)
        #expect(vault.savedUnit(origin) == nil)
    }

    @Test func aReplacedHubLosesItsSavedSignIn() throws {
        let service = "HubPeerTests." + UUID().uuidString
        let vault = HubKeychain(service: service)
        defer {
            try? vault.remove(unitID: saved)
            UserDefaults.standard.removeObject(forKey: service + ".unitOrigins.v1")
        }
        let origin = "http://192.0.2.1:8089"
        try vault.save(HubAccess(token: "old", id: nil, unitID: saved), at: origin)
        vault.bind(saved, to: origin)
        #expect(try vault.localAccess(origin)?.token == "old")
        vault.bind(stranger, to: origin)
        #expect(try vault.read(unitID: saved) == nil)
        #expect(try vault.localAccess(origin) == nil)
    }
}
