# Third-party notices

This app includes the following third-party software. Each is under the MIT
licence; the full texts are below and next to the code.

| Component | Where | Licence |
|---|---|---|
| WireGuardKit and WireGuardKitC (wireguard-apple 1.0.16-27), https://git.zx2c4.com/wireguard-apple | `Packages/WireGuardKit/Sources/` | MIT, Copyright © 2018-2023 WireGuard LLC |
| wireguard-go bridge (`api-apple.go`, `wireguard.h`) and wireguard-go, https://git.zx2c4.com/wireguard-go | `Packages/WireGuardKit/wireguard-go-bridge/`, compiled into `WireGuardKitGo.xcframework` | MIT, Copyright © 2017-2023 WireGuard LLC / Jason A. Donenfeld |
| VPNBuilder Swift client, https://github.com/VPNBuilder/vpnbuilder-swift | Swift Package Manager dependency | MIT, Copyright © VPNBuilder |

`WireGuardKitGo.xcframework` statically links the Go runtime and standard
library (BSD-3-Clause, Copyright © 2009 The Go Authors) and golang.org/x/crypto,
x/net and x/sys (BSD-3-Clause, same copyright). Their licence text is at
https://go.dev/LICENSE.

"WireGuard" is a registered trademark of Jason A. Donenfeld. This app is not
affiliated with or endorsed by the WireGuard project.

If you ship an app built from this repository, include these notices (for
example in an "Acknowledgements" screen or your website).

## WireGuardKit (wireguard-apple)

```
Copyright © 2018-2023 WireGuard LLC. All Rights Reserved.

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## wireguard-go bridge

```
Copyright © 2018-2023 WireGuard LLC. All Rights Reserved.

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
