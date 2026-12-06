# WireGuardKit (vendored)

WireGuardKit and WireGuardKitC from [wireguard-apple](https://git.zx2c4.com/wireguard-apple) 1.0.16-27, MIT (see each folder's `COPYING`), unchanged.

`Frameworks/WireGuardKitGo.xcframework` is the wireguard-go bridge (`libwg-go.a` + `wireguard.h`), built from `wireguard-go-bridge/` by `../../scripts/build-wireguard-go.sh`. `Frameworks/WireGuardKitGo.BUILDINFO` records the Go and wireguard-go versions it was built with.

This package is linked only into the Packet Tunnel extension.
