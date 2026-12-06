# Changelog

## 0.1.0 (2026-12-06)

First release.

- SwiftUI iOS app (iOS 16+) with a Packet Tunnel extension running WireGuard (WireGuardKit).
- Sign in, create account, forgot and reset password with the VPNBuilder Swift client 0.1.0.
- Home: Connect/Disconnect driven by `NEVPNStatus`, WireGuard server picker sorted by country with flags, account and plan status, "no active plan" card linking to the brand's website.
- Connect flow: one WireGuard key per install (private key in the shared Keychain), `getVpnProfile(serverId:)`, VPN configuration without the private key or account token.
- Settings: send scrubbed logs to support (shows the reference), sign out (removes the VPN configuration), help/privacy/terms links, app version.
- Start-up config: update-required screen below `minSupportedVersion`, announcement banner.
- Branding in `Config/Brand.xcconfig`; Release builds fail with the placeholder app key.
- Prebuilt `WireGuardKitGo.xcframework` (iOS, iOS Simulator, macOS) and `scripts/build-wireguard-go.sh` to rebuild it.
- Unit tests for config building, version comparison, server sorting and log scrubbing.
