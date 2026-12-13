# LP Tools for iPhone

A SwiftUI app (iOS 17+) showing your LP Tools data: total value, Combined APR, in-range / out-of-range LPs, a value and
APR chart, and every position. Data comes from the LP Tools desktop app on your computer (1.2.0 or later), which serves
it at `GET /api/mobile/summary`. See `..\desktop\README.md`.

```
ios/
  project.yml                  XcodeGen spec → LPTools.xcodeproj (generated, not committed)
  Config/Base.xcconfig         shared build settings; includes Local.xcconfig
  Config/Local.xcconfig.example  copy to Local.xcconfig: your team ID and bundle ID prefix (not committed)
  Packages/LPToolsKit/         shared by the app and (Step 4) the widgets
    Models.swift               the summary JSON (Summary, Position, HistoryPoint…)
    APIClient.swift            calls LP Tools; friendly errors
    SharedStorage.swift        address (App Group defaults), token (shared Keychain), cached summary, SummaryService
    SharedViews.swift          RangeBar, InRangeBadge, HealthText
    MockData.swift + Resources/mock-summary.json   made-up sample data for demo mode and previews
    DeepLink.swift             lptools:// links shared by the widgets and the app
  LPToolsWidgets/              the widget extension: Provider.swift (timeline), LPToolsWidgets.swift (all sizes + previews)
  LPTools/                     the app (MVVM)
    LPToolsApp.swift           app entry, tabs, lptools:// links (Router)
    ViewModels/AppModel.swift  summary, range, loading/error state; SettingsViewModel.swift
    Views/                     Dashboard, HistoryChart, Positions (list + rows), PositionDetail, Settings
  Tests/LPToolsKitTests/       decoding (incl. the live 1.2.0 shape), cache, address, formatting
```

## What you need

- **A Mac with Xcode 16 or later.** iOS apps can't be built on Windows. Your own Mac, a rented cloud Mac
  (e.g. MacinCloud) or a CI service with macOS all work.
- **XcodeGen**, to generate the Xcode project: `brew install xcodegen`.
- **An Apple ID signed in to Xcode** (Xcode → Settings → Accounts).
  - The app and widgets share data through an **App Group**. Running on a real iPhone with App Groups needs the
    **Apple Developer Program** ($99/yr). With a free Apple ID, Xcode may refuse the App Group capability, and apps it
    installs stop opening after 7 days. The simulator works either way.

## Build and run

1. Copy this `ios` folder to the Mac.
2. Make your local config:
   ```bash
   cd ios
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```
   Edit `Config/Local.xcconfig`: `DEVELOPMENT_TEAM` (your team ID) and `LP_BUNDLE_ID_PREFIX` (e.g. `com.yourname`).
3. Generate and open the project:
   ```bash
   xcodegen generate
   open LPTools.xcodeproj
   ```
4. Pick the **LPTools** scheme and a simulator, then press ⌘R.
5. In the app: **Settings → Demo data** shows made-up positions with no server needed. Every screen also has SwiftUI
   previews using the same sample data. Open a view file and the canvas (⌥⌘↩).

Run the tests with ⌘U, or:
```bash
xcodebuild test -scheme LPTools -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Connect to LP Tools on your computer

1. On the PC: right-click the LP Tools tray icon → **Phone & widget access**.
   - **Copy address:** the `192.168.…` one for home Wi-Fi.
   - **Copy token.**
2. Get the token to the phone. Paste it into something that syncs (a note, a password manager, an email to yourself)
   and copy it from there.
3. In the app: **Settings**, paste the address and token, tap **Save**, then **Test connection**. It checks the
   address first, then the token, and says which one is wrong.
4. The first time, iOS asks to let LP Tools **find devices on your local network**. Allow it. If you said no:
   iPhone Settings → Privacy & Security → Local Network → LP Tools.

**Away from home:** install Tailscale on the PC and the iPhone (same account). Use the PC's `100.x.y.z:8787` address
from the same tray menu. It works on mobile data too.

## Running on your iPhone

1. Connect the iPhone by cable (or on the same Wi-Fi after pairing once). Trust the Mac when asked.
2. On the iPhone: Settings → Privacy & Security → **Developer Mode** → on (it restarts).
3. In Xcode, pick the iPhone as the run destination and press ⌘R. The first time, trust the developer on the
   iPhone: Settings → General → VPN & Device Management.

## Widgets

`LPToolsWidgets/` is a WidgetKit extension, embedded in the app. One widget, six sizes:

| Size | Shows |
|---|---|
| Small | Total value, Combined APR, in-range ✓ and out-of-range ⚠ counts |
| Medium | The same, plus a sparkline of total value (7 days) and its change |
| Large | Summary, sparkline, and the top 5 positions: out of range first, then low health, then biggest. Tap a row to open that position. |
| Lock Screen rectangular | ⚠ or ✓, total value, out-of-range count (or APR when all are in range) |
| Lock Screen circular | ⚠ with the out-of-range count, or ✓ with total value |
| Lock Screen inline | "LP $296.4k · ⚠ 1 out" |

**Out of range stands out:**
- Home screen widgets get a red wash and a red ⚠ pill.
- Out-of-range rows in the large widget are tinted red.
- On the Lock Screen, which is monochrome, a warning triangle replaces the tick.

**Old data:** when the data is over an hour old, or LP Tools couldn't be reached, the header shows a clock and how
long ago it was updated.

**How they get data:**
- They show the cached summary at once. The app saves it to the App Group on every refresh.
- They then ask LP Tools for a fresh one, using the address and token the app saved (shared Keychain).
- They ask iOS to refresh every 20 minutes. iOS decides the exact times within its daily budget.
- Whenever the app loads new data or you change Settings, it tells the widgets to update.

**Tapping:** a widget opens the Dashboard; a row in the large widget opens that position
(`lptools://position/<id>`).

**Adding one:** run the app once on the device, then long-press the home screen → **+** → LP Tools. For the Lock
Screen: long-press the Lock Screen → Customize → Lock Screen → add LP Tools.

**Previews:** open `LPToolsWidgets/LPToolsWidgets.swift` and the canvas. Every size has previews with sample data:
everything in range, one out of range, stale data, and not set up.

**On the go:** at home over Wi-Fi the widgets may only show cached data until you open the app once in a while,
because iOS's Local Network permission belongs to the app. Over **Tailscale** (`100.x` address) they fetch on their
own, on Wi-Fi or mobile data.

## How the numbers are worked out

They're the dashboard's own numbers. The app doesn't calculate anything.

- **Total value** is the dashboard's Total value: positions + wallet coins + unclaimed rewards.
- **Combined APR** = Σ(value × APR) ÷ Σ(value) over positions with a known rate.
- **Loop net APR** = (collateral × (lending APY + its native yield) − debt × borrow APY) ÷ net balance, plus Merkl.
- **The chart's history:**
  - 24h and 7d: a point every 15 minutes, saved by the desktop app from 1.2.0 on.
  - 30d: the same points, hourly.
  - All: one point a day from the dashboard's Net worth history.

## Troubleshooting

| What you see | Try |
|---|---|
| "Can't reach LP Tools… timed out / connection refused" | Is LP Tools running on the PC, and is phone access on (tray menu)? Same Wi-Fi? Windows Firewall: allow LP Tools on Private networks. NordVPN on the PC can block devices on your local network: allow LAN access in its settings, or disconnect it. |
| "LP Tools refused the token" | Copy the token again from the tray menu. If you made a new token, the old one stops working. |
| "still loading your positions" | LP Tools has just started. Wait for its first refresh (about a minute). |
| Chart says "Not enough history yet" | 24h and 7d fill in as LP Tools saves a point every 15 minutes. |
| Signing error about App Groups | Needs the paid Apple Developer Program, or test in the simulator. |
| Widget shows "Open the app to connect" | Open the app, add the address and token in Settings, and save. The widget follows. |
| Widget data is hours old | iOS refreshes widgets on its own schedule. Opening the app updates them at once. At home on Wi-Fi, use the Tailscale address so the widget can fetch without the app. |
| Widget doesn't appear in the gallery | Run the app on the device once (⌘R), then look again. |

## Secrets

Nothing secret is in this folder:
- The token is typed into the app and kept in the iPhone's Keychain.
- Your team ID lives in `Config/Local.xcconfig`, which `.gitignore` leaves out.
- The sample data is made up.
