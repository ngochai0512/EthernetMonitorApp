# Ethernet Monitor

Live Ethernet status, rates, and link health for your Mac — as a menu bar app.

## Features

- **Menu bar:** three modes — icon-only, live rates (`↓12M ↑3M`, bits or bytes), or link speed; full/compact formats; half-duplex badge in icon mode
- **Menu layouts:** Bento grid or List view
- **Live stats:** status, connection type, interface, IPv4/IPv6, gateway, download/upload rates
- **Adapter:** the hardware port behind the interface, whether the link is built-in, a USB adapter, or a dock, and the speed that path supports (e.g. `USB 3.0 (5 Gbps)`)
- **Link health:** duplex mode + negotiated speed (10 Mbps → 10 Gbps), with downgrade detection
- **Latency:** one-tap ping of the default gateway or an address set in Settings, showing average round-trip time and packet loss
- **Network log:** a local timeline of connect/disconnect, interface, duplex, speed, Wi-Fi hand-off, and ping events
- **Live graph:** per-interval throughput history (0.25s–2s, configurable)
- **Usage recap:** a Reflect-style Settings pane with 1M/3M/6M/12M windows, daily volume and peak-speed charts, most active day, peak download/upload, and peak hour
- **Memory guard:** optional restart prompt when the app passes 150 MB or 300 MB (150 MB by default, off available)
- **Notifications:** connect/disconnect, half-duplex fallback, link-speed downgrade
- **Ethernet hand-off:** optionally turn Wi-Fi off while Ethernet is connected, and back on when it goes (off by default)
- **Languages:** English and Vietnamese, plus a System option that follows macOS and falls back to English for unsupported languages
- **Updates:** automatic update checks, optional background downloads, signed updates, and an optional beta channel
- **Settings:** General (launch at login, language, notifications, Ethernet hand-off, ping address, memory warning), Appearance (icon, layout, graph), Usage (history and highlights), Updates, About

## Requirements

- macOS 26.0+
- Xcode 26.6+ (Swift 5, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`)

## Build & Run

```sh
# Build
xcodebuild build -project "Ethernet Monitor.xcodeproj" -scheme "Ethernet Monitor" -destination "platform=macOS"

# Run tests (unit + UI)
xcodebuild test -project "Ethernet Monitor.xcodeproj" -scheme "Ethernet Monitor" -destination "platform=macOS"

# Unit tests only
xcodebuild test -project "Ethernet Monitor.xcodeproj" -scheme "Ethernet Monitor" -destination "platform=macOS" -only-testing:"Ethernet MonitorTests"

# UI tests only
xcodebuild test -project "Ethernet Monitor.xcodeproj" -scheme "Ethernet Monitor" -destination "platform=macOS" -only-testing:"Ethernet MonitorUITests"
```

Or open `Ethernet Monitor.xcodeproj` in Xcode and press `⌘R` (run) / `⌘U` (test).

## Project Structure

```
Ethernet Monitor/
├── Ethernet_MonitorApp.swift   # MenuBarExtra entry, menu-bar label, About window
├── Info.plist                  # Sparkle feed URL and EdDSA public key
├── Strings.swift               # Every user-facing string, resolved for the selected language
├── Localizable.xcstrings       # English source + Vietnamese translations
├── Models/
│   ├── Link/                   # Status, ConnectionType, DuplexMode, NegotiatingSpeed, USBSpeed, MediaInfo, EthernetTransport
│   ├── Menu/                   # MenuBarStyle, MenuBarMode, RateStyle, LinkSpeedStyle
│   ├── Update/                 # UpdateStatus
│   ├── Usage/                  # UsageDay, UsageHour, UsagePeak, UsageHistory, UsageStatistics, UsagePeriod
│   ├── Log/                    # NetworkLogEntry + typed events
│   ├── Ping/                   # PingResult + failure reasons
│   ├── Formatting/             # BandwidthUnit + BandwidthFormatter (bits/bytes, SI)
│   ├── AppStorageKeys.swift    # All UserDefaults keys (single source of truth)
│   ├── AppSettingsDefaults.swift # Defaults for those keys, shared by views and services
│   ├── Sampling/               # ByteCounterReading, CounterDelta, RateEstimator, RateSmoother
│   ├── NetworkIcon.swift
│   └── RateSample.swift
├── Services/
│   ├── NetworkMonitor.swift    # Link state + orchestration over the state owners
│   ├── TrafficState.swift      # Live rates + sampling policy
│   ├── UsageState.swift        # Usage recap + tracking policy
│   ├── HandoffState.swift      # Wi-Fi hand-off state + failure message
│   ├── NetworkLogState.swift   # Bounded event log with background persistence
│   ├── NetworkLogStore.swift   # Local JSON persistence for the log
│   ├── PingState.swift         # On-demand ping phase + result callback
│   ├── PingService.swift       # /sbin/ping invocation and output parsing
│   ├── UpdateController.swift  # Sparkle updater behind a testable protocol
│   ├── UpdateCoordinator.swift # Observable updater state for views and commands
│   ├── PathMonitorService.swift
│   ├── ByteCounterProvider.swift # sysctl NET_RT_IFLIST2 counter reads
│   ├── SamplingEngine.swift    # Interface, baseline, and timer shared by both samplers
│   ├── ThroughputMonitor.swift # Live sampling: timer + estimator + smoother
│   ├── UsageRecorder.swift     # Background sampling into the usage recap
│   ├── UsageHistoryStore.swift # Local JSON persistence for the recap
│   ├── MediaInfoProvider.swift # networksetup -getmedia parsing
│   ├── EthernetTransportProvider.swift # IORegistry walk: built-in / USB adapter / dock
│   ├── GatewayProvider.swift   # route -n get default parsing
│   ├── InterfaceAddressProvider.swift
│   ├── ProcessRunner.swift
│   ├── WiFiController.swift    # CoreWLAN Wi-Fi power control
│   ├── EthernetWiFiHandoff.swift
│   ├── HandoffOwnershipStore.swift # Persisted "we turned Wi-Fi off" flag
│   ├── AppSettings.swift
│   ├── SettingsPolicyBridge.swift # Applies defaults changes to sampling/usage/hand-off
│   ├── MemoryFootprint.swift   # Physical footprint for the memory guard
│   ├── MemoryGuard.swift       # Restart prompt policy (off / 150 / 300 MB)
│   └── NotificationDispatcher.swift
└── Views/
    ├── MenuContentView.swift / NetworkInfoView.swift
    ├── RateGraphView.swift / BentoCard.swift / MenuHeaderView.swift / DisconnectedView.swift
    ├── PingCard.swift           # Latency card + shared ping button
    ├── NetworkLogView.swift     # Network log window
    ├── MenuBarLabelView.swift   # Menu-bar modes + half-duplex badge
    ├── NetworkValueViews.swift / PreviewSupport.swift (`#if DEBUG` preview fakes)
    ├── WindowActivation.swift   # Brings scene windows in front of other apps
    ├── MemoryAlertPresenter.swift # Restart prompt shown by the memory guard
    └── SettingsView.swift + Settings/ (General, Appearance, Usage, Updates, About)
        # Settings scene window with one tab per pane
```

Services depend on small protocols (`GatewayProviding`, `MediaInfoProviding`, …) with `System*` production implementations and `Mock*` test doubles — `nil` in `NetworkMonitor.init` means "system default".

## How It Works

- `NWPathMonitor` tracks connectivity; interface priority is wired Ethernet → cellular.
- Throughput is sampled from 64-bit `if_data64` byte counters (`sysctl` `NET_RT_IFLIST2`) on a timer; deltas per interval give bytes/sec. Address lookups run off the main thread; a counter read is a 10 KB kernel copy, so it runs inline.
- Sampling runs only while it is visible (rates mode, or the popover graph is open) and pauses while offline, so idle wakeups stay near zero. The graph's point count is selectable (60–600) in Appearance and its sparkline is only built while the popover is open.
- The Usage recap samples the same counters on a slower, always-on timer (30s/1m/2m, on by default) and rolls deltas into local day and hour buckets, so totals keep accruing while the popover is closed. Rates use the real elapsed time; a sleep-sized gap still counts its bytes but is ignored for peak-rate purposes. History is written to `~/Library/Application Support/Ethernet Monitor/usage-history.json`, pruned to 12 months, and never leaves the Mac.
- Media info comes from `/usr/sbin/networksetup -getmedia`; gateway from `/sbin/route -n get default` — both run off-main with throttling.
- Ping runs `/sbin/ping` with three numeric probes, a 0.3 s interval, and a 4 s cap, off-main through `ProcessRunner`; IPv6 targets use `/sbin/ping6`. Latency is computed from the reply lines (not the summary), so partial loss is reported honestly. The target is the default gateway unless **General → Ping → Address** holds a hostname or IP address; an empty field keeps the gateway, and an invalid address disables the button instead of falling back silently.
- The network log records link transitions (connect/disconnect, interface, duplex, speed), Wi-Fi hand-off failures, and ping results. It keeps the newest 500 events in memory and writes them to `~/Library/Application Support/Ethernet Monitor/network-log.json`, capped and local-only; entries are also mirrored to unified logging. Open it from the list icon in the popover header.
- The Adapter row names the hardware port that `networksetup` reports, and classifies how the link is attached by walking the NIC's IORegistry ancestors (USB vendor/product, hub, Thunderbolt) — off-main and once per interface. The same walk reads each USB node's `Device Speed`, and the row shows the slowest one, which is the ceiling the path imposes: a gigabit adapter behind a USB 2.0 hub reads `USB 2.0 (480 Mbps)`, so a sub-gigabit link can be traced to the hub rather than the adapter.
- Notifications are gated by `AppSettings` (`enableNotifications` + per-event flags).
- Language is chosen in General and persisted under `appLanguage`; `LanguageStore` loads the matching `.lproj` so copy switches without a relaunch. System follows the Mac's first preferred language and falls back to English when it is neither Vietnamese nor English.
- The Ethernet hand-off (off by default) turns Wi-Fi off through CoreWLAN once Ethernet carries the link, and back on when it goes. It acts on transitions and only remembers changes it made itself, so it never fights a manual Wi-Fi toggle; that ownership is persisted, so a relaunch while docked can still restore the radio. It also applies the moment the setting is switched on, restores Wi-Fi when it is switched off, and restores it on quit so quitting while docked doesn't leave the radio off.
- Updates use Sparkle 2.10.0. `Info.plist` points at the appcast release asset; Sparkle verifies the EdDSA signature on each archive. The automatic-check and automatic-download toggles are Sparkle-owned defaults; only the beta channel is stored under `AppStorageKeys.beta`.

## Updates

- Sparkle checks `https://github.com/ngochai0512/EthernetMonitorApp-releases/releases/download/appcast/appcast.xml`.
- The feed and update archives live in a small **public** releases repository (`UPDATES_REPO`), so the source repository can stay private. Sparkle has no credentials of its own: pointing `SUFeedURL` at a private repository makes it receive 404 responses.
- The release workflow publishes the `.zip`/`.dmg` and appcast to that repository with the `UPDATES_TOKEN` secret. While the source repository is public it also refreshes the old source feed, so installs from before the split can move over in-app; if the source goes private first, those builds need one manual install.
- Existing users on a build that predates the release-asset feed (including 1.0) must install the next build manually once. After that, updates arrive in-app.
- **Settings → Updates** has automatic check, automatic download/install, Check now, live status, last-checked time, and beta updates.
- Updates are EdDSA signed. The private key lives only in the `SPARKLE_PRIVATE_KEY` GitHub Actions secret.
- Beta updates are off by default and are published as pre-releases on the `beta` channel.
- Release builds are ad-hoc signed with Hardened Runtime and `com.apple.security.cs.disable-library-validation` so Sparkle can load. Gatekeeper still warns on the first manual install: right-click → Open → Open.
- Do not delete the `appcast` release, its `appcast.xml` asset, or published version tags; they back the update feed.

### Setting up the updates repository

- Create a **public** repository — the checked-in feed assumes `ngochai0512/EthernetMonitorApp-releases` — with an initial commit, because GitHub Releases need a commit to tag.
- Add the `UPDATES_REPO` repository variable and the `UPDATES_TOKEN` secret (fine-grained PAT with *Contents: read and write* on that repository). `UPDATES_REPO` is optional: when empty the workflow publishes a normal GitHub Release on the source repository only, with no Sparkle feed (in-app updates stay disabled).
- Keep `Info.plist`'s `SUFeedURL` in sync with the chosen repository; it points at `<UPDATES_REPO>/releases/download/appcast/appcast.xml`.
- The source repository may stay private. Only the updates repository has to be public.

## Tests

- **Unit** (`Ethernet MonitorTests/`, Swift Testing, 343 `@Test` declarations): media/gateway parsing, speed/duplex mapping, adapter transport classification and path speed, usage bucketing/peaks/retention/aggregation and file persistence, settings defaults and policy bridging, traffic/usage/hand-off state policy, rate estimation and smoothing (measured elapsed, gaps, resets, decay), memory guard thresholds and latching, process runner, ping parsing/arguments (IPv4 + IPv6) and phase machine, ping target validation/fallback, network log capping/clearing and tolerant persistence, address provider, throughput sampling, facade behavior (throttles, notifications, snapshot, event logging, ping target), menu-bar mode label tokens, language resolution/persistence, and updater channel/facade/error behavior.
- **UI** (`Ethernet MonitorUITests/`, XCTest — UI bundles can't import Swift Testing): launch smoke, relaunch stability, Settings panes (including Updates), About window.

## Notes

- Menu-bar-only app: no dock icon, no main window. Settings opens via the gear button in the popover header (or the app menu → `Settings…` while the popover is open).
- Settings is a SwiftUI `Settings` scene with one tab per pane. Closing it unmounts the panes and their charts so the scene's retained window does not hold them; the Usage chart is also dropped while another tab is selected. Opening it activates the app and orders the window in front of other apps. The About icon is decoded as a 256 px thumbnail per view and released with it, instead of loading the full-size icon.
- The memory guard checks the process footprint every 30 s and asks once per launch whether to restart, at 150 MB or 300 MB (Settings → General → Performance). It never fires again in the same session; "Turn Off Warnings" writes the off value.
- Clicking the menu-bar icon shows the Dock icon and the app name on the left of the menu bar while the popover is open (Cmd-Tab appears too); clicking the name drops down About and Quit. Everything hides again once the popover and the menu are both closed.
- Stored keys live in `AppStorageKeys`; their defaults live in `AppSettingsDefaults`. Don't rename raw values (it would reset user prefs).
- Live rates divide the counter delta by the *measured* elapsed time between reads, so a late timer or a skipped tick can't distort the number. Reads that span a stall, a sleep, or an interface reset re-baseline instead of reporting a spike; the menu-bar and popover text show a short window mean, while the graph keeps the raw samples.
- Previews are Debug-only: `PreviewMonitors` lives under `#if DEBUG`, so any
  `#Preview` block using it must be gated the same way or the Release archive fails.
- Release builds are ad-hoc signed (`CODE_SIGN_IDENTITY="-"`) with Hardened Runtime and `disable-library-validation` for Sparkle, so Gatekeeper warns on first launch — right-click → `Open` → `Open` once to approve.

## Some thoughts from the developer
- I made this app because I want to practice the use of Swift, SwiftUI, Xcode, and some AI tools. It is my first app.
- I chose this project because it is a small enough to build in a short amount of time. I think I can improve/add more features beside Apple's solutions. 
- I think this app may be useful for people who use Ethernet a lot and I hope that you like it. 

## Contributions
- The app icon and some menubar icons are from [SVG Repo](https://www.svgrepo.com) 

© Ngoc Hari — developed by a Hanoian student.
