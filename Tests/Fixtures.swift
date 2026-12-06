import Foundation
import VPNBuilder

enum Fixtures {
    static func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    static func server(id: Int, code: String?, country: String?, city: String?, load: Int? = nil, wireguard: Bool = true) throws -> Server {
        let protocols = wireguard ? #"["openvpn-udp","wireguard"]"# : #"["openvpn-udp"]"#
        let json = """
        {"id":\(id),"country":{"code":\(code.map { "\"\($0)\"" } ?? "null"),"name":\(country.map { "\"\($0)\"" } ?? "null")},\
        "city":\(city.map { "\"\($0)\"" } ?? "null"),"hostname":"node-\(id).example","ip":"203.0.113.\(id % 250)",\
        "load":\(load.map(String.init) ?? "null"),"fleet":"nodes","protocols":\(protocols)}
        """
        return try decode(Server.self, json)
    }

    /// From the vpnbuilder-swift test fixtures (documentation addresses).
    static let profileWireGuard = #"""
    {"template":"client\n","transports":[{"id":"udp","proto":"udp","port":1194},{"id":"wireguard","proto":"wireguard","port":51820}],"credentials":{"username":"acme7k2m9x4q1b8z","password":"Xq4v9TzL2mWp8RkN"},"fleet":"nodes","wireguard":{"server_public_key":"hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE=","endpoint":"203.0.113.20:51820","allowed_ips":"0.0.0.0/0, ::/0","dns":["10.100.0.1"],"address":"10.100.0.7/32","address_v6":"fd5b:8b:0:100::7/128","persistent_keepalive":25}}
    """#

    static let profileUnregistered = #"""
    {"template":"client\n","transports":[],"credentials":{"username":"u","password":"p"},"fleet":"nodes","wireguard":{"server_public_key":"hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE=","endpoint":"203.0.113.20:51820","allowed_ips":"0.0.0.0/0, ::/0","dns":["10.100.0.1"],"address":null,"address_v6":null,"persistent_keepalive":25}}
    """#

    static let profileOpenVPNOnly = #"""
    {"template":"client\n","transports":[{"id":"udp","proto":"udp","port":1194}],"credentials":{"username":"u","password":"p"}}
    """#
}
