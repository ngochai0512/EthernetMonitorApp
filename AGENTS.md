# AGENTS.md — Working Agreement

This file instructs AI coding agents working in this repo. Humans: `README.md` is the product doc; this is the collaboration contract. Keep both current — when a rule below is violated and it hurts, fix the code; when a rule is wrong, fix this file.

## 1. Verify, Don't Assume

- Read the code before changing it. Never edit from memory of an earlier turn.
- After any change: rebuild, re-run the affected tests, and confirm zero new warnings. The project's warning bar is zero — today's warning is tomorrow's build error under stricter language modes.
- Prefer the project's own test commands (see README). While iterating, run the narrowest suite that covers the change; run the full suite before declaring done.
- If a check fails, investigate the failure itself — don't "fix" it by weakening the test, unless the test is provably wrong (then say so explicitly).

## 2. Small, Reversible Steps

- One idea per change. Refactors stay behavior-identical; features stay minimal; never mix the two in one diff.
- Pure moves before behavior edits: relocate code first (build green), then change it (build green again).
- Never commit secrets, credentials, or local-only config. Respect `.gitignore`.
- Never force-push, skip hooks, or amend someone else's commit.
- You are only allowed to access files/folders explicitly named in the task, listed in the project's designated-scope config or I give you a path. If a task seems to require touching anything outside that scope, stop and ask rather than assuming it's in bounds.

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

## 4. Dependencies

- New third-party dependencies (SPM, npm, CocoaPods, etc.) require explicit approval before adding — propose in chat/PR description with a one-line reason, don't add one silently while solving an unrelated problem.
- Prefer the standard library or a dependency already in the project over introducing a new one for the same job.
- Pin versions explicitly; never add a dependency with an unbounded or "latest" version range.
- Removing a dependency is its own reviewable step — don't bundle it with an unrelated feature/refactor commit.

## 5. Toolchain

- Swift version: 5.0 or later
- Minimum deployment target: OS 26.0, for all other platforms. If APIs are newer than this floor, you have to asked me first.
- Xcode version: match CI's pinned version; if local Xcode differs, note it in the report rather than silently building against a mismatched SDK.

## 6. Conventions

- **Persistence keys, URLs, magic strings:** single source of truth (one constants module). Never rename a stored/persisted value — it silently resets user data.
- **Comments:** one line, one idea. File headers are filename → purpose. Explain *why*, never restate *what* the code says. No process markers (`NEW`, `TODO` without an owner, `FIXME` without a condition).
- **Previews/mocks:** previews and stories use frozen fakes — never live services, timers, or network in a preview.
- **Accessibility:** icon-only controls get labels; selection state is exposed; dynamic type and localization must not clip (prefer minimum sizes over fixed frames).
- **UI text:** user-facing copy is product copy — don't "improve" wording unprompted; flag inaccuracies instead.
- **API currency:** do not use deprecated or soon-to-be-deprecated methods/APIs. Always prefer up-to-date alternatives.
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

- Attention: when having only one closure inside a method/property such as
  ``` .filter { path.usesInterfaceType($0.type) } ```, you can write one-line.
  You also need to differentiate between accessing values using dots such as
  subscript syntaxes (arrays, dictionaries, structs, classes, enums, etc.) or
  optional chaining (keep it inline, e.g.
  ```Bundle.main.infoDictionary?["CFBundleShortVersionString"]```).

## 7. Error Handling

- Never swallow errors silently. `try?` and empty `catch {}` blocks require a one-line comment explaining why the error is safe to ignore.
- Errors that reach a user-facing surface get a human-readable message — no raw `Error.localizedDescription` dumped into UI without review.
- Propagate errors up to the layer that can meaningfully act on them (retry, show UI, log) rather than handling them at the point of failure by default.
- Logged errors include enough context (what operation, what input) to reproduce — not just the error type.

## 8. Testing Rules

- Unit tests use the project's standard framework; follow existing suite organization (one suite per module, `// MARK:` or describe-blocks).
- Tests are deterministic: frozen time, stubbed I/O, no real network, no wall-clock sleeps longer than needed, no assertions on timing/latency.
- Swift Concurrency: respect `@MainActor` isolation in tests rather than working around it with `Task { }` + sleeps; a lot of UI test flakiness traces back to actor-hopping races, not the thing under test.
- UI/E2E tests assert structure and state, never performance or pixel data. Known-flaky patterns (async queries, overlapping instances, animation races) get explicit waits and teardown guards — document each workaround with a one-line comment at the site.
- If the harness forbids something (e.g. a test target that can't import a framework), respect it and note the constraint in a comment — don't fight the build system.

## 9. Definition of Done

Before reporting a change as finished, confirm all of the following:

- [ ] Project builds with zero new warnings.
- [ ] Narrowest relevant test suite passes; full suite passes before declaring done.
- [ ] No dead code, commented-out code, or unexplained temporary hacks left behind.
- [ ] No new dependency added without approval (see section 4).
- [ ] No deprecated API introduced (see section 6 → API currency).
- [ ] README/docs updated if user-visible behavior or setup changed.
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

## 11. Commits

- Conventional style: `type(scope): imperative summary` — e.g. `refactor(server): extract Hub for presence and send ordering`. Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`.
- Body (when non-trivial): what moved, why, verification line. Pure refactors state "no behavior change" explicitly.
- One logical change per commit — don't bundle a refactor and a feature into one commit, and don't spread a single logical change across several unrelated commits either.
- Commit messages describe the change; release notes describe user impact. Internal refactors don't belong in release notes.