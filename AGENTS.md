# AGENTS.md — Working Agreement

This file instructs AI coding agents working in this repo. Humans: `README.md` is the product doc; this is the collaboration contract. Keep both current — when a rule below is violated and it hurts, fix the code; when a rule is wrong, fix this file.

## Orientation

Read this before exploring; it saves a full README pass.

- Menu-bar-only SwiftUI macOS app. No dock icon, no main window.
- Entry point: `Ethernet Monitor/Ethernet_MonitorApp.swift` (`MenuBarExtra`, About window, tabbed Settings scene).
- Layering: `Models/` (pure value types) → `Services/` (I/O + system calls behind protocols) → `Views/` (SwiftUI). `NetworkMonitor` holds link state and orchestrates `TrafficState`, `UsageState`, and `HandoffState`.
- Sampling path: `SystemInterfaceByteCountProvider` reads counters, `RateEstimator` turns two reads into a delta, `RateSmoother` averages what text shows. Both samplers share all three; views never do rate math.
- **Single source of truth** for persisted keys: `Models/AppStorageKeys.swift`; their defaults: `Models/AppSettingsDefaults.swift`. Never rename a raw value (see section 6).
- Services expose small protocols (`GatewayProviding`, `MediaInfoProviding`, …) with `System*` production impls and `Mock*` test doubles. `nil` in `NetworkMonitor.init` means "use system default".
- Third-party dependencies: Sparkle 2.10.0 only, for in-app updates. Everything else is standard library or system frameworks.

### Quick Pre-flight

Before saying "done": build, run the narrowest suite then the full suite, confirm zero new warnings, and update `README.md` if user-visible behavior changed. Full checklist in section 9.

### Codebase Knowledge Graph (if present)

If `graphify-out/` exists in this repo, a Graphify knowledge graph (`graph.json`, `GRAPH_REPORT.md`) is available; `graph.html` is a human visualization — use the CLI queries instead. If it does not exist, ignore this section.

**When to use it.** Use the graph first for structural questions: architecture, dependencies ("what calls/uses/imports X?"), and impact analysis before changing a shared component. Use plain grep or direct file reads for exact strings or a single known file.

**How to query.**
- `graphify query "<question>"` for a scoped subgraph
- `graphify explain "<symbol>"` for one node and its connections
- `graphify path "<A>" "<B>"` for how two things connect
- Read `graphify-out/GRAPH_REPORT.md` only for a broad overview at the start of a task. Don't load `graph.json` directly.

**Trust and verification.**
- Edges tagged `EXTRACTED` come directly from the source.
- Edges tagged `INFERRED` are resolved guesses. Verify them in the actual code before relying on them.
- A missing edge does not prove two components are unrelated (dynamic calls, runtime wiring).
- Use the graph to find where to look, then read those files before editing.

**Keeping it fresh.**
- If you edited code, or pulled or checked out changes, since the graph was built, run `graphify update .` before querying it.
- If a query returns results that contradict the current code, run `graphify update .` and retry.
- For a full rebuild, run `/graphify .`

### Reference Docs

Primary sources for anything unfamiliar. Where a rule below is stricter than a doc, the rule below wins.

| Area | Reference |
| --- | --- |
| Swift language | https://developer.apple.com/documentation/swift |
| API naming & design | https://www.swift.org/documentation/api-design-guidelines/ |
| SwiftUI | https://developer.apple.com/documentation/swiftui |
| App Organization (`MenuBarExtra`, `Settings`) | https://developer.apple.com/documentation/swiftui/app-organization |
| AppKit (`NSImage`, `NSWorkspace`, dock policy) | https://developer.apple.com/documentation/appkit |
| Human Interface Guidelines (menu bar, layout) | https://developer.apple.com/design/human-interface-guidelines/ |
| Swift Concurrency | https://developer.apple.com/documentation/swift/concurrency |
| Swift Testing (unit tests) | https://developer.apple.com/documentation/testing |
| XCTest (UI tests) | https://developer.apple.com/documentation/xctest |
| Sparkle updates | https://sparkle-project.org/documentation/ |

Verify API availability against the macOS 26.0 floor (section 5) before using a symbol; ask first if it's newer.

## 1. Verify, Don't Assume

- Read the code before changing it. Never edit from memory of an earlier turn.
- After any change: rebuild, re-run the affected tests, and confirm zero new warnings. Besides, only running related tests to the changed or newly added code since running the whole test suite takes a long time. The project's warning bar is zero — today's warning is tomorrow's build error under stricter language modes.
- Use the project's own commands (no wrapper scripts):

  ```sh
  # Build
  xcodebuild build -project "Ethernet Monitor.xcodeproj" -scheme "Ethernet Monitor" -destination "platform=macOS"

  # Unit tests only (fast while iterating)
  xcodebuild test -project "Ethernet Monitor.xcodeproj" -scheme "Ethernet Monitor" -destination "platform=macOS" -only-testing:"Ethernet MonitorTests"

  # Single suite: append the suite name, e.g. -only-testing:"Ethernet MonitorTests/NetworkMonitorTests"

  # Full suite (unit + UI) before declaring done
  xcodebuild test -project "Ethernet Monitor.xcodeproj" -scheme "Ethernet Monitor" -destination "platform=macOS"
  ```

  While iterating, run the narrowest suite that covers the change; run the full suite before declaring done.
- If a check fails, investigate the failure itself — don't "fix" it by weakening the test, unless the test is provably wrong (then say so explicitly).
- If a build fails because a nested sandbox blocks SwiftPM's manifest or the compiler's macro plugin server (`sandbox_apply: Operation not permitted`, `swift-plugin-server produced malformed response`), stop and report it — do not add sandbox-bypass flags such as `-disable-sandbox` (section 2).

## 2. Small, Reversible Steps

- **Do not commit or push until the user says so.** Implement, verify, and stop with the working tree dirty. Committing, amending, rebasing, tagging, stashing and pushing all require an explicit instruction in the turn that asks for them; a request to build, fix or refactor something is not permission to commit. When the work is ready, report it and say what the commit would contain — then wait.
- One idea per change. Refactors stay behavior-identical; features stay minimal; never mix the two in one diff.
- Pure moves before behavior edits: relocate code first (build green), then change it (build green again).
- Never commit secrets, credentials, or local-only config. Respect `.gitignore`.
- Never run destructive or irreversible git commands (e.g. `git reset --hard`, `git clean -fd`, `git checkout -- .`, `git push --force`, `git branch -D`, `git stash drop`, `git rebase` on pushed commits or on main branch). If one seems necessary, stop and ask first, and describe what would be lost.
- Never skip hooks or amend someone else's commit.
- Never run `sudo`, `rm -rf`, or `defaults delete` / `defaults write` against this app's bundle ID. Don't touch system settings or files outside the repo.
- Never try to disable, bypass, escape or loosen the sandbox such as "-disable-sandbox".
- Only touch files/folders explicitly named in the task or a path I give you. If a task seems to require anything outside that scope, stop and ask rather than assuming it's in bounds.
- Off-limits without an explicit ask: `Ethernet Monitor.xcodeproj/project.pbxproj`, `Assets.xcassets/**`, `build/`, `.github/workflows/**`. Xcode project edits are hand-merged and easy to corrupt — ask first and describe the change.

### File Deletion Policy

- Always ask for permissions (via dialog box in OpenCode) before deleting a file that's become unnecessary after a refactor.
- If the user says no, do not delete it.
- If the user says yes, don't hard-delete — move it to the parent folder of the project it came from.
  - *Illustrative example:* moving a superseded `NetworkInfo.swift` out of `EthernetMonitorApp` means placing it in that app's parent folder (e.g. Desktop) — the specific path is just an example, apply the same pattern (project folder → its parent) to whatever project you're in. Do not put it in the bin.

## 3. Architecture Hygiene

- Depend on abstractions, not concretions: I/O and system calls sit behind small protocols/interfaces so logic is testable with injected fakes. Production default is used when no override is passed — never hard-code concrete collaborators into call sites.
- Side effects (network, disk, subprocesses, notifications) are injectable and off the main thread unless the platform requires otherwise.
- Lifetimes are explicit: whoever owns a resource tears it down. Never touch isolated/actor state from destructors or global teardown paths.
- No dead code, no commented-out code, no "temporary" hacks without a one-line note saying when they go away. Delete rather than comment out.

### Adding a Service or View

- New service → `Services/`; new view → `Views/`; new value type → `Models/<area>/`. Match the surrounding naming; one primary type per file named after it.
- A service that does I/O or shells out ships as three pieces: a protocol, a `System*` production impl, and a `Mock*` double in `Ethernet MonitorTests/Mocks.swift`. Wire the production default in `NetworkMonitor.init` with a `nil → system default` parameter.
- New persisted keys go in `AppStorageKeys.swift` and their default in `AppSettingsDefaults.swift` (section 6), with a test in `AppSettingsTests`.
- Add a unit test suite `Ethernet MonitorTests/<Name>Tests.swift` (Swift Testing) for the new unit; UI-level behavior belongs in the XCTest UI target.

## 4. Dependencies

- New third-party dependencies (SPM, npm, CocoaPods, etc.) require explicit approval before adding — propose in chat/PR description with a one-line reason, don't add one silently while solving an unrelated problem.
- Sparkle 2.10.0 is the approved updater dependency, pinned in `Package.resolved`; do not upgrade it without explicit approval.
- Prefer the standard library or a dependency already in the project over introducing a new one for the same job.
- Pin versions explicitly; never add a dependency with an unbounded or "latest" version range.
- Removing a dependency is its own reviewable step — don't bundle it with an unrelated feature/refactor commit.

## 5. Toolchain

- Swift version: 5.0 or later
- Minimum deployment target: macOS 26.0 or later. If APIs are newer than this floor, you have to ask me first.
- Keep `MACOSX_DEPLOYMENT_TARGET` at the literal `26.0`: Xcode's "recommended" upgrade rewrites it to `$(RECOMMENDED_MACOSX_DEPLOYMENT_TARGET)`, which is the SDK's floor, not the app's floor.
- Xcode version: match CI's pinned version; if local Xcode differs, note it in the report rather than silently building against a mismatched SDK.

## 6. Conventions

- **Persistence keys, URLs, magic strings:** single source of truth (one constants module). Never rename a stored/persisted value — it silently resets user data.
- **Magic numbers:** name them in the relevant constants/defaults (`Models/AppSettingsDefaults.swift` or the owning model) or enum. A literal is acceptable only where the surrounding expression is the definition.
- **Comments:** one line, one idea. File headers are filename → purpose. Explain *why*, never restate *what* the code says. No process markers (`NEW`, `TODO` without an owner, `FIXME` without a condition).
- **Previews/mocks:** previews and stories use frozen fakes — never live services, timers, or network in a preview. New SwiftUI views should include a `#Preview` using frozen `Mock*` doubles where the view is previewable; if a view cannot be previewed meaningfully, say why in the report instead of forcing a live preview.
- **Accessibility:** icon-only controls get labels; selection state is exposed; dynamic type and localization must not clip (prefer minimum sizes over fixed frames).
- **UI text:** user-facing copy is product copy — don't "improve" wording unprompted; flag inaccuracies instead.
- **API currency:** do not use deprecated or soon-to-be-deprecated methods/APIs. Always prefer up-to-date alternatives. Reference list in "Reference Docs" above.
- **Indentation:** tabs, one tab per nesting level (the codebase standard). No trailing whitespace.
- **Coding style for Swift/SwiftUI:** do not use one-line code since it is hard to see and debug.

Good:
```
HStack {
	Text("Metrics Preview ")
	Spacer()
	Text(metricsPreviewText)
		.font(.system(size:12))
		.monospacedDigit()
		.foregroundStyle(.secondary)
}
```
```
if !keepRates { 
  rateHistory.removeAll() 
}
```

Bad:
```
HStack{Text("Icon Preview "); Spacer(); let icon = NetworkIcon(rawValue: networkIconRaw) ?? .server; icon.image(for:true); icon.image(for:false) }
```
```
if !keepRates { rateHistory.removeAll() }
```

- Style for Swift/SwiftUI properties:

Good:
```
Image(nsImage: img)
	.resizable()
	.frame(width: 96, height: 96)
	.clipShape(RoundedRectangle(cornerRadius: 20))
```

Bad:
```
Image(nsImage: img).resizable().frame(width: 96, height: 96).clipShape(RoundedRectangle(cornerRadius: 20))
```

- **Exceptions — one-line is allowed only for these:**
  - A single trailing closure with a short body, e.g. `.filter { path.usesInterfaceType($0.type) }`.
  - Subscript or optional-chaining access, e.g. `Bundle.main.infoDictionary?["CFBundleShortVersionString"]`.
  - Everything else — chains of modifiers, multiple statements, any closure with a real body — follows the multi-line rule above.

- **Style for conditional statements with more than 3 conditions:** one condition per line:

```
if condition1,
	condition2,
	condition3,
	condition4 {
	// ...
} else {
	// ...
}
```

- **Style for enum cases:** one case per line.

Good:
```
	case cloud
	case device
	case globe
	case server
	case cable
```

Bad:
```
	case cloud, device, globe, server, cable
```

- **Style for switch:** one case per line; cases that return the same value may share a comma-grouped case line:

```
var typeCheck: Bool {
	switch kind {
	case .first, .second:
		return true
	case .third:
		return false
	}
}
```

## 7. Error Handling

- Never swallow errors silently. `try?` and empty `catch {}` blocks require a one-line comment explaining why the error is safe to ignore.
- Errors that reach a user-facing surface get a human-readable message — no raw `Error.localizedDescription` dumped into UI without review.
- Propagate errors up to the layer that can meaningfully act on them (retry, show UI, log) rather than handling them at the point of failure by default.
- Logged errors include enough context (what operation, what input) to reproduce — not just the error type.
- No force-unwraps (`!`) or `try!` in `Models/` or other pure logic. `!` is acceptable only where the invariant is local and obvious within a few lines.
- **Decoding tolerates missing new fields:** never add a non-optional `Codable` persisted property without a default; that turns every previously saved payload into a decode error. When a change cannot be additive, bump the stored version/schema and add a migration step, with a test decoding an old payload that lacks the new key.

## 8. Testing Rules

- Unit tests use the project's standard framework; follow existing suite organization (one suite per module, `// MARK:` or describe-blocks).
- Tests are deterministic: frozen time, stubbed I/O, no real network, no wall-clock sleeps longer than needed, no assertions on timing/latency.
- Swift Concurrency: respect `@MainActor` isolation in tests rather than working around it with `Task { }` + sleeps; a lot of UI test flakiness traces back to actor-hopping races, not the thing under test.
- UI/E2E tests assert structure and state, never performance or pixel data. Known-flaky patterns (async queries, overlapping instances, animation races) get explicit waits and teardown guards — document each workaround with a one-line comment at the site.
- If the harness forbids something (e.g. a test target that can't import a framework), respect it and note the constraint in a comment — don't fight the build system.
- Compare floating-point results (rates, durations, totals) with a tolerance matching the threshold already used in the code under test; never assert exact equality on a computed `Double`.

## 9. Definition of Done

Before reporting a change as finished, confirm all of the following:

- [ ] Project builds with zero new warnings.
- [ ] Narrowest relevant test suite passes; full suite passes before declaring done.
- [ ] No dead code, commented-out code, or unexplained temporary hacks left behind.
- [ ] No new dependency added without approval (see section 4).
- [ ] No deprecated API introduced (see section 6 → API currency).
- [ ] README/docs updated if user-visible behavior or setup changed.
- [ ] Nothing committed, amended, tagged or pushed unless the user asked for it in this turn (section 2).
- [ ] Commit message follows the Conventional style in section 11.

If any box can't be checked, say so explicitly in the report rather than
omitting or hiding it.

## 10. Communication

- Plan mode means read-only: observe, analyze, propose. Never edit, run write-shaped commands, or change configs while planning.
- Ask when scope is ambiguous (granularity, defaults, irreversible choices); otherwise decide and state assumptions briefly.
- If stuck on a requirement that can't be resolved by stating an assumption — especially anything irreversible or security-relevant — stop and ask rather than guessing. A wrong guess on those is more expensive than the delay of asking.
- Report in this shape: what changed (files), why, how verified (build + test counts), what's left. Short and factual.
- Push back when asked to do something harmful — for example:
  - deleting or weakening tests to make a build go green
  - committing secrets
  - silently disabling a failing CI check
  - hardcoding a test's expected output to match broken behavior

  Explain why, and offer the safe alternative instead of just refusing.

## 11. Commits & PRs

- Nothing here happens until the user asks. Prepare the change, leave it uncommitted, and offer the message (section 2).
- Suggesting is not committing. When the user says 'suggest commit message', it means suggesting.
- Conventional style: `type(scope): imperative summary` — e.g. `refactor(server): extract Hub for presence and send ordering`. Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`.
- Body (when non-trivial): what moved, why, verification line. Pure refactors state "no behavior change" explicitly.
- One logical change per commit — don't bundle a refactor and a feature into one commit, and don't spread a single logical change across several unrelated commits either.
- Commit messages describe the change; release notes describe user impact. Internal refactors don't belong in release notes.
- PRs: one logical change, targeting `main`, with a description stating what/why/how-verified and any unchecked DoD boxes. CI must be green before merge — don't disable or bypass a failing check to land it.

## 12. CI, Release & Versioning

- **CI build** (`.github/workflows/objective-c-xcode.yml`): push/PR to `main`, builds + analyzes on `macos-latest`. It does **not** run tests or pin Xcode — treat it as a compile gate only; the full test suite is your job locally.
- **Release** (`.github/workflows/release.yml`): tag-only (`v*`); there is no manual dispatch. It checks out full history, pins Xcode 26.6, archives Release, ad-hoc signs (`CODE_SIGN_IDENTITY="-"`), verifies Sparkle/entitlement/code signature, publishes `.zip` + `.dmg`, generates signed appcasts, and updates the `appcast` GitHub Release asset in the updates repository.
- Version comes from the tag: `MARKETING_VERSION` = tag minus `v` and any `-beta.N` suffix; `CURRENT_PROJECT_VERSION` = `git rev-list --count HEAD`. Checkout must use `fetch-depth: 0`; a shallow clone makes every build `1`.
- Tag from a commit newer than the previous release. Never tag stable and beta from the same commit; they would share `CFBundleVersion`.
- Beta tags contain `beta`: the workflow adds `sparkle:channel>beta`, marks the GitHub Release pre-release, and keeps it out of the default channel.
- The feed is `releases/download/appcast/appcast.xml` **in the public updates repository** (`UPDATES_REPO`). Never delete that release, rename the asset, or mark it draft. While the source repository is public the workflow also refreshes its own appcast, so builds from before the split can still update.
- `SPARKLE_PRIVATE_KEY` is the EdDSA private key in GitHub Actions secrets. Never commit it. Losing it breaks updates for existing users.
- `UPDATES_REPO` (repository variable) must be a public repository that hosts only the release archives and appcast; `UPDATES_TOKEN` must be a fine-grained PAT with contents write on it. The source repository may be private. Sparkle cannot authenticate to release assets, so `Info.plist`'s `SUFeedURL` must always point at `UPDATES_REPO`, never at the source; keep the two in sync.
- Never move, re-tag, or delete a published version tag; cut a new one instead. Never delete a release that appears in the appcast.
- Existing builds that predate the release-asset feed (including 1.0) must install the next build manually once. Release builds remain ad-hoc signed, so Gatekeeper requires right-click → Open on that first install; `disable-library-validation` is required for Sparkle under Hardened Runtime.
- Keep the README's `Xcode` / deployment-target line in sync with what the workflows actually pin.

### Release Runbook

1. Confirm `SPARKLE_PRIVATE_KEY`, `UPDATES_REPO` and `UPDATES_TOKEN` exist; the updates repository must be public and have at least one commit.
2. Merge to `main`; working tree clean.
3. Tag `vX.Y.Z` or `vX.Y.Z-beta.N` on a commit newer than the last release; push the tag.
4. Watch the Release workflow; do not create a GitHub Release manually.
5. Verify `https://github.com/<UPDATES_REPO>/releases/download/appcast/appcast.xml` returns 200 and contains the new item, signature, and beta channel when applicable.
6. If coming from a build that predates the release-asset feed, install the next build manually once; test the following tag as an in-app update.
