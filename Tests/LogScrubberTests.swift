import XCTest

final class LogScrubberTests: XCTestCase {
    func testRemovesWireGuardKeys() {
        let text = """
        [Interface]
        PrivateKey = yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=
        [Peer]
        PublicKey = hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE=
        PresharedKey = abc
        """
        let scrubbed = LogScrubber.scrub(text)
        XCTAssertFalse(scrubbed.contains("yAnz5TF"))
        XCTAssertFalse(scrubbed.contains("hP3mVx0"))
        XCTAssertTrue(scrubbed.contains("PrivateKey = [redacted]"))
        XCTAssertTrue(scrubbed.contains("PresharedKey = [redacted]"))
        XCTAssertTrue(scrubbed.contains("PublicKey = [key]"))
    }

    func testRemovesBareKeysAndUapiSecrets() {
        let scrubbed = LogScrubber.scrub("key hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE= private_key=c8a1f00d")
        XCTAssertEqual(scrubbed, "key [key] private_key=[redacted]")
    }

    func testRemovesTokensAndPasswords() {
        XCTAssertEqual(LogScrubber.scrub("Authorization: Bearer 12|abcDEF.ghi"), "Authorization: Bearer [redacted]")
        XCTAssertEqual(LogScrubber.scrub(#"{"token":"12|abc","name":"x"}"#), #"{"token":"[redacted]","name":"x"}"#)
        XCTAssertEqual(LogScrubber.scrub("password=hunter2&x=1"), "password=[redacted]&x=1")
    }

    func testRemovesEmailsAndIPs() {
        XCTAssertEqual(LogScrubber.scrub("user ada@example.com signed in"), "user [email] signed in")
        XCTAssertEqual(LogScrubber.scrub("endpoint 203.0.113.20:51820"), "endpoint [ip]:51820")
        XCTAssertEqual(LogScrubber.scrub("addr 10.100.0.7/32"), "addr [ip]/32")
        XCTAssertEqual(LogScrubber.scrub("v6 fd5b:8b:0:100::7/128"), "v6 [ip]/128")
        XCTAssertEqual(LogScrubber.scrub("v6 2001:db8:85a3:0:0:8a2e:370:7334 up"), "v6 [ip] up")
    }

    func testKeepsOrdinaryText() {
        let line = "2026-12-06T22:57:01.123Z [INFO] VPN status: Connected (server 100003), version 1.2.3"
        XCTAssertEqual(LogScrubber.scrub(line), line)
    }
}
