import XCTest
import VPNBuilder

final class ServerListTests: XCTestCase {
    func testKeepsOnlyWireGuardAndSortsByCountryCityLoad() throws {
        let servers = [
            try Fixtures.server(id: 1, code: "US", country: "United States", city: "New York", load: 10),
            try Fixtures.server(id: 2, code: "GB", country: "United Kingdom", city: "London", load: 50),
            try Fixtures.server(id: 3, code: "DE", country: "Germany", city: "Frankfurt", load: 5),
            try Fixtures.server(id: 4, code: "GB", country: "United Kingdom", city: "London", load: 20),
            try Fixtures.server(id: 5, code: "FR", country: "France", city: "Paris", wireguard: false),
            try Fixtures.server(id: 6, code: "GB", country: "United Kingdom", city: "Edinburgh", load: nil),
            try Fixtures.server(id: 7, code: "GB", country: "United Kingdom", city: "London", load: nil),
        ]
        let result = ServerList.wireGuardServers(servers).map(\.id)
        XCTAssertEqual(result, [3, 6, 4, 2, 7, 1])
    }

    func testFallsBackToCountryCode() throws {
        let servers = [
            try Fixtures.server(id: 1, code: "SE", country: nil, city: nil),
            try Fixtures.server(id: 2, code: "AT", country: "Austria", city: "Vienna"),
        ]
        XCTAssertEqual(ServerList.sorted(servers).map(\.id), [2, 1])
        XCTAssertEqual(ServerList.title(servers[0]), "SE")
        XCTAssertEqual(ServerList.title(servers[1]), "Vienna, Austria")
    }

    func testFlags() {
        XCTAssertEqual(ServerList.flag(countryCode: "GB"), "🇬🇧")
        XCTAssertEqual(ServerList.flag(countryCode: "us"), "🇺🇸")
        XCTAssertEqual(ServerList.flag(countryCode: "UK"), "🇬🇧")
        XCTAssertEqual(ServerList.flag(countryCode: nil), "🌐")
        XCTAssertEqual(ServerList.flag(countryCode: "GBR"), "🌐")
        XCTAssertEqual(ServerList.flag(countryCode: "1A"), "🌐")
    }
}
