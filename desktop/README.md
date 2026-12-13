# LP Tools desktop app: source and phone access

The files here are the source of the desktop app's shell. They're packed, together with `..\LPTool.html` (as
`app/LPTool.html`), into `%LOCALAPPDATA%\Programs\lp-tools\resources\app.asar`.

| File | What it does |
|---|---|
| `main.js` | Window, tray menu, start at login, backups, and starting the phone & widget server |
| `preload.js` | The page's only bridge to the computer (`window.lpDesktop`) |
| `mobile.js` | Phone & widget server: stores the page's latest summary, keeps 15-minute history, serves it with a token |
| `package.json` | Name and version (1.2.0 adds phone access) |

## Phone & widget access

After every refresh that has loaded everything (about every 5 minutes), the dashboard page builds a summary from its
own numbers (`mobSummary()` in `LPTool.html`) and hands it to the app. The app serves the latest one. A phone or
widget asking for data never makes LP Tools read a blockchain node or an API.

**Turn it on or off, copy the address and token:** tray icon → right-click → **Phone & widget access**. It's on by default.

### Endpoints

```
GET /api/mobile/summary?range=24h|7d|30d|all     header: Authorization: Bearer <token>
GET /api/mobile/health                           no token; { "ok": true, "updatedAt": … }
```

- Port **8787** (change `mobile.port` in `%APPDATA%\LP Tools\desktop.json`, then restart LP Tools).
- `401`: no token or the wrong one. `503`: LP Tools hasn't finished its first refresh since being installed.
- Read-only: anything except GET gets `405`.

### Response

```jsonc
{
  "updatedAt": "2026-11-01T23:05:54.084Z",
  "totalTvlUsd": 282761.26,          // = the dashboard's Total value (positions + wallet coins + unclaimed rewards)
  "combinedApr": 0.0254,             // fraction: 0.0254 = 2.54%; = the dashboard's Combined APR
  "yearlyUsd": 7185.2,               // what combinedApr earns in a year
  "inRangeCount": 2, "outOfRangeCount": 0,   // LP positions only
  "split": { "lpUsd": 0, "loopsUsd": 0, "pendleUsd": 0, "curveUsd": 0, "walletUsd": 0, "unclaimedUsd": 0 },
  "wallets": [ { "address": "0x…", "label": "Saul3", "totalUsd": 0 } ],
  "range": "24h",
  "history": [ { "t": "ISO8601", "tvlUsd": 0, "apr": 0.025 } ],
  "positions": [ {
    "id": "…", "type": "lp | lend | loop | stake | vault | pendle | curve",
    "protocol": "Aero Slipstream", "chain": "Arbitrum", "name": "USDG/USD₮0 0.001%", "wallet": "0x…",
    "valueUsd": 0, "apr": 0.39,      // fraction; null when not known
    "inRange": true, "rangeLower": 1.0009, "rangeUpper": 1.001, "currentPrice": 1.000979, "priceUnit": "USD₮0 per USDG",  // LP only, else null
    "healthFactor": 2.27, "leverage": 1.6, "netApr": -0.028,   // loops (health factor also for lending), else null
    "collateralUsd": 0, "debtUsd": 0, "staked": false, "unclaimedUsd": 0
  } ]
}
```

**How the numbers are worked out** (same as the dashboard):
- **Combined APR** = Σ(value × APR) ÷ Σ(value) over every position with a known rate:
  - LP positions at their expected APR (24h fees and emissions at today's rates).
  - Loops, lending and staking at net APY on net balance.
  - Pendle LP at estimated APY, PTs at their fixed APY until maturity.
  - Curve at estimated APY.

  Wallet coins and unclaimed rewards count in `totalTvlUsd` but not in the APR, because they earn nothing.
- **Loop net APR** = (Σ collateral × (lending APY + the collateral's native yield) + Merkl on deposits − Σ debt × borrow
  APY + Merkl on borrows) ÷ net balance. **Leverage** = collateral ÷ net balance.

**History:**
- **24h and 7d** use the app's own points, one every 15 minutes, kept for 35 days in `%APPDATA%\LP Tools\mobile-history.json`.
- **30d** uses the same points thinned to one an hour.
- **All** uses one point a day from the dashboard's Net worth history.

Any days before the 15-minute points start come from that daily history.

## Reaching it from an iPhone

1. **Find the address:** tray → Phone & widget access → *Copy address*. Use the `192.168.…` one on your home Wi-Fi.
2. **Windows Firewall:** the first time LP Tools listens, Windows asks whether to allow it. Allow **Private networks**.
   If you missed the prompt: Windows Security → Firewall → *Allow an app through firewall* → LP Tools → Private.
3. **NordVPN:** while it's connected, other devices may not reach your PC. In NordVPN's settings, turn on
   **Invisibility on LAN** → off / *Allow remote access while connected to VPN*, or test with it disconnected.
4. **Away from home:** install **Tailscale** (free) on the PC and the iPhone, signed in to the same account. Use the PC's
   `100.x.y.z` address from the tray menu. It works anywhere, and nothing is opened to the internet.
5. **Quick check from the iPhone:** open Safari at `http://<address>:8787/api/mobile/health`. You should see `{"ok":true,…}`.

### Testing from this PC

```powershell
$t = (Get-Content "$env:APPDATA\LP Tools\desktop.json" -Raw | ConvertFrom-Json).mobile.token
Invoke-RestMethod http://127.0.0.1:8787/api/mobile/summary?range=7d -Headers @{ Authorization = "Bearer $t" }
```

The data is only as fresh as the last refresh while LP Tools is running. With the PC off, the phone gets the last
summary it saved, and the iPhone app shows when that was.
