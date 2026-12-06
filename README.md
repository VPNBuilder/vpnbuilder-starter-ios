# VPNBuilder starter app for iOS

An open-source SwiftUI VPN app that [VPNBuilder](https://vpnbuilder.org) brands can fork, brand and ship. It signs people in with the [VPNBuilder Swift client](https://github.com/VPNBuilder/vpnbuilder-swift) and connects with **WireGuard** in a Packet Tunnel network extension.

<img src="docs/screenshots/sign-in.png" alt="Sign-in screen" width="280">

> **Provided as-is, without support.** This is a reference app and a starting point, not a finished product. We don't offer help with building, signing, App Review or customising it.
> If you want a managed, store-ready app instead, use **Request a build** in the VPNBuilder portal.

## What it is

- A small, readable iOS app (iOS 16+, SwiftUI, Swift 5.9+, strict concurrency checking).
- Sign in, create an account, forgot and reset password.
- Home: Connect/Disconnect driven by `NEVPNStatus`, a WireGuard server picker sorted by country with flags, and account and plan status.
- Settings: send logs to support (scrubbed, with a reference), sign out, help, privacy and terms links, and the app version.
- Start-up config: an update-required screen when the app is older than your `minSupportedVersion`, and your announcement banner.
- A Packet Tunnel extension running [WireGuardKit](https://git.zx2c4.com/wireguard-apple) (MIT).
- Branding in one file: `Config/Brand.xcconfig`.

## What it isn't

- **No billing.** There's no in-app purchase. People without a plan see a card linking to your website (see [Adding billing](#adding-billing)).
- **No OpenVPN.** WireGuard only (see [Why no OpenVPN?](#why-no-openvpn)).
- No macOS, tvOS, widgets, Siri, on-demand rules, kill switch, split tunnelling, TV sign-in, ticket inbox or device management. The Swift client supports several of these if you want to add them.
- It's not tested against every edge case of a production app. Test it yourself before you ship.

## Requirements

- [ ] **An Apple Developer account for an organisation**, not an individual. Apple rejects VPN apps from individual accounts (App Review Guideline 5.4).
- [ ] A Mac with **Xcode 15 or later**.
- [ ] Two **App IDs** in the Apple Developer portal: the app (`com.yourbrand.vpn`) and the extension (`com.yourbrand.vpn.tunnel`). Both need the **Network Extensions** capability and the same **App Group** (`group.com.yourbrand.vpn`). With automatic signing, Xcode creates these for you the first time you build for a device. Personal VPN is *not* needed.
- [ ] A **privacy policy** URL. App Review requires one for VPN apps; set it as your brand's privacy link in the VPNBuilder portal so the app shows it in Settings.
- [ ] A **VPNBuilder brand** and its **app key** (`pk_…`) from the portal's **Developers** page.
- [ ] A real iPhone or iPad to test the VPN. The tunnel doesn't run in the Simulator (the rest of the app does).

## Brand it in 5 minutes

1. **Fork and clone** this repository.
2. **Edit `Config/Brand.xcconfig`:**

   | Setting | What to put |
   |---|---|
   | `BRAND_BUNDLE_ID_PREFIX` | A reverse-DNS prefix you own, e.g. `com.acmevpn`. The app becomes `com.acmevpn.vpn`, the extension `com.acmevpn.vpn.tunnel`. |
   | `BRAND_DISPLAY_NAME` | The name under the icon, e.g. `Acme VPN`. |
   | `BRAND_APP_GROUP` | Defaults to `group.<prefix>.vpn`. Change it only if you need to. |
   | `BRAND_API_BASE_URL` | Leave as `https:/$()/mercury.vpnbuilder.org` unless your operator says otherwise (the `$()` is needed because `//` starts a comment in `.xcconfig` files). |
   | `BRAND_ACCENT_COLOR` | Your colour as hex `RRGGBB`. |
   | `MARKETING_VERSION` | Your version number. |

3. **Put your app key and team id in `Config/Local.xcconfig`** (git-ignored):

   ```sh
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```

   ```
   DEVELOPMENT_TEAM = AB12CD34EF
   BRAND_APP_KEY = pk_acmevpn_…
   ```

   The app key is public (it ships inside the app), so committing it to a private fork is fine too; just put it in `Brand.xcconfig` instead. **Release builds fail while the key is still `pk_yourbrand_REPLACE_ME`.**

4. **Replace the icon:** drop a 1024×1024 PNG (no transparency) over `App/Assets.xcassets/AppIcon.appiconset/AppIcon.png`. Optionally match `App/Assets.xcassets/AccentColor` to your colour.
5. **In the VPNBuilder portal**, set your brand's links (website, pricing, account, help, privacy, terms, support email), the minimum supported version and any announcement. The app reads them at start-up with `getAppConfig()`.
6. Open `StarterVPN.xcodeproj`, pick your iPhone and press **Run**.

Text such as "Sign in to connect." lives in the SwiftUI views under `App/Views`.

## WireGuardKitGo: the WireGuard Go bridge

WireGuardKit needs `libwg-go.a`, wireguard-go compiled as a static library. The official wireguard-apple Swift package builds it with an external Go build step during your Xcode build, which breaks often (Go not on Xcode's `PATH`, sandboxed build scripts, newer Go releases, Xcode updates).

This repository avoids that:

- `Packages/WireGuardKit` is a local Swift package with the WireGuardKit sources (MIT, unchanged) and a **prebuilt `WireGuardKitGo.xcframework`** (iOS device, iOS Simulator and macOS slices, about 17 MB).
- `scripts/build-wireguard-go.sh` rebuilds that xcframework from `Packages/WireGuardKit/wireguard-go-bridge/`. It needs [Go](https://go.dev/dl) (`brew install go`) and applies wireguard-apple's runtime patch (a monotonic clock that keeps counting while the phone sleeps) to a private copy of Go, never to your installed Go.

**Trade-off:** we commit the built binary, so you can clone and build **without Go** and without a build step that can fail. The cost is ~17 MB of binary in the repository, and you're trusting a binary you didn't build. If you'd rather build it yourself (recommended before you ship), run:

```sh
brew install go            # once
scripts/build-wireguard-go.sh
```

It overwrites the xcframework in place; `Packages/WireGuardKit/Frameworks/WireGuardKitGo.BUILDINFO` records the Go and wireguard-go versions used. Run it again when you bump wireguard-go in `wireguard-go-bridge/go.mod` or change the iOS/macOS minimums in the script.

## Building

Simulator, unsigned (the tunnel won't run there, the rest of the app will):

```sh
xcodebuild -scheme StarterVPN -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Tests (pure logic: config building, version comparison, server sorting, log scrubbing, wg-quick parsing):

```sh
xcodebuild -scheme StarterVPN -destination 'platform=iOS Simulator,name=iPhone 17' test
```

The project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen). The generated `StarterVPN.xcodeproj` is committed, so you don't need XcodeGen unless you change `project.yml` (then run `xcodegen`). You can also just edit the project in Xcode and stop using `project.yml`.

## Signing for a device

1. Set `DEVELOPMENT_TEAM` in `Config/Local.xcconfig` (your 10-character team id: [developer.apple.com/account](https://developer.apple.com/account) > Membership details).
2. Open `StarterVPN.xcodeproj`. Both targets use **automatic signing**. Select each target (StarterVPN and PacketTunnel) > **Signing & Capabilities** and check that the team is set and there are no errors. Xcode registers the App IDs, enables **Network Extensions** and **App Groups** on them and creates development profiles.
   - If you manage App IDs by hand: create both App IDs, enable **Network Extensions** and **App Groups** on both, create the App Group `group.<prefix>.vpn` and assign it to both.
3. Plug in your iPhone, select it and press **Run**. The first time you tap **Connect**, iOS asks to add a VPN configuration: tap **Allow**.
4. To ship: **Product > Archive** (uses the Release configuration, which checks the app key), then upload with the Organizer. In App Store Connect, answer the encryption questions (the Info.plist declares `ITSAppUsesNonExemptEncryption = NO`, the usual answer for apps that only use standard encryption, but check what applies to you) and give App Review a working test account with an active plan.

## Architecture

```
App/                     the app (SwiftUI)
  Model/AppModel.swift       start-up config, account, servers, connect
  Model/VPNController.swift  NETunnelProviderManager, NEVPNStatus, key registration
  Logic/                     pure logic (tested): versions, servers, errors, tunnel config
  Views/                     screens
PacketTunnel/            the Packet Tunnel extension
  PacketTunnelProvider.swift   starts WireGuardAdapter
  WireGuardConfigParser.swift  wg-quick text → WireGuardKit TunnelConfiguration
Shared/                  compiled into both: payload, Keychain key store, logs, log scrubber
Packages/WireGuardKit/   vendored WireGuardKit + prebuilt WireGuardKitGo.xcframework
Config/Brand.xcconfig    branding
```

**Connecting:**

1. The app registers a WireGuard key once per install (`registerWireGuardKey()`). The SDK generates a Curve25519 key pair, sends only the public key and retries once on `wireguard_key_in_use`. The **private key** goes into the Keychain under the **App Group's access group**, readable by the app and the extension only.
2. It fetches the server's profile with `getVpnProfile(serverId:)` (re-registering once if the profile has no WireGuard address, for example after the device was revoked).
3. It builds the wg-quick config (`wireGuardConfig(privateKey:)`), **removes the `PrivateKey` line**, and saves an `NETunnelProviderManager` whose `providerConfiguration` holds that config and the server name.
4. It starts the tunnel. The extension reads the config from `providerConfiguration` and the private key from the shared Keychain, and starts `WireGuardAdapter`.

**What's shared between the app and the extension:** the App Group (Keychain access group for the private key, and the `Logs/` folder where each writes its own log) and the VPN configuration. Nothing else.

**Why the account token never goes to the extension:** the token can sign in as the customer, change their account and see their devices. The extension doesn't need it: the app does every API call before starting the tunnel. Keeping the token in the app's private Keychain items (the SDK's default `KeychainTokenStore()`, no access group) means a bug in the extension, or anything that can read the VPN configuration, can't leak it. The private key is never in `providerConfiguration` either, because VPN configurations are stored by the system outside your app's Keychain.

**Errors:** the app maps the API's error codes (`VPNBuilderError.Code`) to messages in `App/Logic/UserMessage.swift`: wrong password, account exists, invalid reset code, `subscription_required` (refreshes the account and shows the no-plan card), `wireguard_key_in_use` (forgets the key so the next Connect registers a new one), device limit, offline and rate limits. If someone taps **Don't Allow** on the VPN prompt, they're told to try again and choose **Allow**. If the tunnel stops with an error, the app shows the extension's reason (`fetchLastDisconnectError`).

**Logs:** the app and the extension write short logs to the App Group. **Send logs to support** combines them, runs them through `LogScrubber` (removes keys, tokens, passwords, emails and IP addresses), lets the person preview them and sends them with `sendSupportLogs`, then shows the reference.

## FAQ

### Why no OpenVPN?

The usable OpenVPN libraries for iOS are built on OpenVPN 3, which is **AGPL-3.0**. Shipping it in your app would require you to publish your whole app's source code under the AGPL. WireGuard (WireGuardKit and wireguard-go) is MIT, so you can keep your app closed source. WireGuard is also faster and reconnects better on mobile. VPNBuilder's node servers support WireGuard; the server picker only shows servers whose `protocols` include `wireguard`.

### Adding billing

Apple requires in-app purchase for digital subscriptions sold inside an iOS app. The starter doesn't sell anything; the **No active plan** card (`NoPlanCard` in `App/Views/HomeView.swift`, marked `TODO(billing)`) links to your account or pricing page. Be aware App Review may reject a link to buy elsewhere unless your app qualifies for an exception, so plan to add in-app purchase before you submit. To add it:

- **RevenueCat** (recommended with VPNBuilder): add the RevenueCat SDK, call `Purchases.shared.logIn(user.revenuecatAppUserId)` after sign-in (see the `TODO(billing)` in `AppModel.didSignIn`), show RevenueCat's paywall in the no-plan card, then call `getMe()` after a purchase. Connect RevenueCat to your brand in the VPNBuilder portal so purchases activate the plan.
- **StoreKit 2** directly: you'll need your own server-side receipt validation that updates the VPNBuilder subscription.

### The Connect button does nothing in the Simulator

Network extensions don't run in the Simulator. Use a real device.

### "The VPN configuration couldn't be saved"

Either the person tapped **Don't Allow**, or the build isn't signed with the Network Extensions entitlement (check **Signing & Capabilities** on both targets).

### Can I add macOS?

Yes, with a macOS app target and a macOS Packet Tunnel extension sharing `App/Logic`, `Shared`, `PacketTunnel` and most views. `WireGuardKitGo.xcframework` already has a macOS slice. You'll need to replace a few UIKit-only bits (`UIPasteboard`, grouped background colours, keyboard modifiers) and, on macOS, use an App Group prefixed with your team id and the sandbox network entitlements.

## Licence

MIT, see [LICENSE](LICENSE). Third-party components (WireGuardKit, wireguard-go, Go) are MIT/BSD; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and include those notices in your app.
