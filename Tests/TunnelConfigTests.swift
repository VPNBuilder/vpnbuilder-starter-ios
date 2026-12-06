import XCTest
import VPNBuilder
import WireGuardKit

final class TunnelConfigTests: XCTestCase {
    // A valid Curve25519 private key (base64), test-only.
    let privateKey = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="

    func testPayloadHasNoPrivateKey() throws {
        let profile = try Fixtures.decode(VpnProfile.self, Fixtures.profileWireGuard)
        let server = try Fixtures.server(id: 100003, code: "GB", country: "United Kingdom", city: "London")
        let payload = try TunnelConfigBuilder.payload(profile: profile, server: server, privateKey: privateKey)

        XCTAssertFalse(payload.wgQuickConfig.contains(privateKey))
        XCTAssertFalse(WgQuickText.containsPrivateKey(payload.wgQuickConfig))
        XCTAssertTrue(payload.wgQuickConfig.contains("Address = 10.100.0.7/32, fd5b:8b:0:100::7/128"))
        XCTAssertTrue(payload.wgQuickConfig.contains("Endpoint = 203.0.113.20:51820"))
        XCTAssertEqual(payload.serverName, "London, United Kingdom")
        XCTAssertEqual(payload.serverId, 100003)
    }

    func testProviderConfigurationRoundTrip() throws {
        let payload = TunnelPayload(wgQuickConfig: "[Interface]\nAddress = 10.0.0.2/32\n", serverName: "X", serverId: 1)
        let dictionary = try payload.providerConfiguration()
        XCTAssertEqual(try TunnelPayload(providerConfiguration: dictionary), payload)
        XCTAssertThrowsError(try TunnelPayload(providerConfiguration: [:]))
        XCTAssertThrowsError(try TunnelPayload(providerConfiguration: nil))
    }

    func testRefusesToStoreAPrivateKey() {
        let payload = TunnelPayload(wgQuickConfig: "[Interface]\n PrivateKey= abc\n", serverName: "X", serverId: 1)
        XCTAssertThrowsError(try payload.providerConfiguration())
    }

    func testBuildErrors() throws {
        let server = try Fixtures.server(id: 1, code: "GB", country: "United Kingdom", city: "London")
        let unregistered = try Fixtures.decode(VpnProfile.self, Fixtures.profileUnregistered)
        XCTAssertThrowsError(try TunnelConfigBuilder.payload(profile: unregistered, server: server, privateKey: privateKey)) {
            XCTAssertEqual($0 as? TunnelConfigBuilder.BuildError, .keyNotRegistered)
        }
        let openVPNOnly = try Fixtures.decode(VpnProfile.self, Fixtures.profileOpenVPNOnly)
        XCTAssertThrowsError(try TunnelConfigBuilder.payload(profile: openVPNOnly, server: server, privateKey: privateKey)) {
            XCTAssertEqual($0 as? TunnelConfigBuilder.BuildError, .wireGuardUnavailable)
        }
    }

    func testEndpointHost() {
        XCTAssertEqual(TunnelConfigBuilder.endpointHost("203.0.113.20:51820"), "203.0.113.20")
        XCTAssertEqual(TunnelConfigBuilder.endpointHost("lon-1.example.com:51820"), "lon-1.example.com")
        XCTAssertEqual(TunnelConfigBuilder.endpointHost("[2001:db8::1]:51820"), "2001:db8::1")
        XCTAssertEqual(TunnelConfigBuilder.endpointHost("lon-1.example.com"), "lon-1.example.com")
    }

    /// The extension's parser accepts what the app builds, with the key added back.
    func testExtensionParsesThePayload() throws {
        let profile = try Fixtures.decode(VpnProfile.self, Fixtures.profileWireGuard)
        let server = try Fixtures.server(id: 100003, code: "GB", country: "United Kingdom", city: "London")
        let payload = try TunnelConfigBuilder.payload(profile: profile, server: server, privateKey: privateKey)

        let config = try WireGuardConfigParser.parse(payload.wgQuickConfig, privateKey: privateKey, name: payload.serverName)
        XCTAssertEqual(config.name, "London, United Kingdom")
        XCTAssertEqual(config.interface.privateKey.base64Key, privateKey)
        XCTAssertEqual(config.interface.addresses.map(\.stringRepresentation), ["10.100.0.7/32", "fd5b:8b:0:100::7/128"])
        XCTAssertEqual(config.interface.dns.map(\.stringRepresentation), ["10.100.0.1"])
        XCTAssertEqual(config.peers.count, 1)
        let peer = try XCTUnwrap(config.peers.first)
        XCTAssertEqual(peer.publicKey.base64Key, "hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE=")
        XCTAssertEqual(peer.endpoint?.stringRepresentation, "203.0.113.20:51820")
        XCTAssertEqual(peer.allowedIPs.map(\.stringRepresentation), ["0.0.0.0/0", "::/0"])
        XCTAssertEqual(peer.persistentKeepAlive, 25)
    }

    func testParserErrors() {
        XCTAssertThrowsError(try WireGuardConfigParser.parse("[Peer]\nPublicKey = x\n", privateKey: privateKey)) {
            XCTAssertEqual($0 as? WireGuardConfigParser.ParseError, .missingInterface)
        }
        XCTAssertThrowsError(try WireGuardConfigParser.parse("[Interface]\nAddress = 10.0.0.2/32\n", privateKey: privateKey)) {
            XCTAssertEqual($0 as? WireGuardConfigParser.ParseError, .noPeers)
        }
        XCTAssertThrowsError(try WireGuardConfigParser.parse("[Interface]\n", privateKey: "not-a-key")) {
            XCTAssertEqual($0 as? WireGuardConfigParser.ParseError, .invalidPrivateKey)
        }
        XCTAssertThrowsError(try WireGuardConfigParser.parse("[Interface]\nAddress = nope\n[Peer]\n", privateKey: privateKey)) {
            XCTAssertEqual($0 as? WireGuardConfigParser.ParseError, .invalid(key: "Address", value: "nope"))
        }
    }

    func testRemovingPrivateKey() {
        let text = "[Interface]\nPrivateKey = abc\nprivatekey=def\nAddress = 10.0.0.2/32\n"
        XCTAssertEqual(WgQuickText.removingPrivateKey(from: text), "[Interface]\nAddress = 10.0.0.2/32\n")
    }
}
