# AGENTS.md — Working Agreement

This file instructs AI coding agents working in this repo. Humans: `README.md`
is the product doc; this is the collaboration contract. Keep both current —
when a rule below is violated and it hurts, fix the code; when a rule is
wrong, fix this file.

## 1. Verify, Don't Assume

- Read the code before changing it. Never edit from memory of an earlier turn.
- After any change: rebuild, re-run the affected tests, and confirm zero new
  warnings. The project's warning bar is zero — today's warning is tomorrow's
  build error under stricter language modes.
- Prefer the project's own test commands (see README). While iterating, run
  the narrowest suite that covers the change; run the full suite before
  declaring done.
- If a check fails, investigate the failure itself — don't "fix" it by
  weakening the test, unless the test is provably wrong (then say so
  explicitly).

## 2. Small, Reversible Steps

- One idea per change. Refactors stay behavior-identical; features stay
  minimal; never mix the two in one diff.
- Pure moves before behavior edits: relocate code first (build green), then
  change it (build green again).
- Never commit secrets, credentials, or local-only config. Respect `.gitignore`.
- Never force-push, skip hooks, or amend someone else's commit.
- Always ask for permissions (use dialog box in OpenCode) before deleting unnecessary files after being refactored. If user chooses no, do not delete. If yes, move it to the PARENT FOLDER (e.g. put old NetworkInfo.swift to the parent folder of EthernetMonitorApp, which is Desktop).
- You are only allowed to access designated files/folders. Do not modify files outside the project folder.

## 3. Architecture Hygiene

- Depend on abstractions, not concretions: I/O and system calls sit behind small protocols/interfaces so logic is testable with injected fakes. Production default is used when no override is passed — never hard-code concrete collaborators into call sites.
- Side effects (network, disk, subprocesses, notifications) are injectable and off the main thread unless the platform requires otherwise.
- Lifetimes are explicit: whoever owns a resource tears it down. Never touch isolated/actor state from destructors or global teardown paths.
- No dead code, no commented-out code, no "temporary" hacks without a one-line note saying when they go away. Delete rather than comment out.

## 4. Conventions

- **Persistence keys, URLs, magic strings:** single source of truth (one
  constants module). Never rename a stored/persisted value — it silently
  resets user data.
- **Comments:** one line, one idea. File headers are filename → purpose.
  Explain *why*, never restate *what* the code says. No process markers
  (`NEW`, `TODO` without an owner, `FIXME` without a condition).
- **Previews/mocks:** previews and stories use frozen fakes — never live
  services, timers, or network in a preview.
- **Accessibility:** icon-only controls get labels; selection state is
  exposed; dynamic type and localization must not clip (prefer minimum
  sizes over fixed frames).
- **UI text:** user-facing copy is product copy — don't "improve" wording
  unprompted; flag inaccuracies instead.
- **API currency:** do not use deprecated or soon-to-be-deprecated methods/APIs. Always prefer up-to-date alternatives.
- **Coding style:** do not use one-line code since it is hard to see and debug.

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

- Style for properties:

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

- Attention: when having only one closure inside a method/property such as <br> ``` .filter { path.usesInterfaceType($0.type) } ```, you can write one-line.<br> You also need to differentiate between accessing values using dots such as subscript syntaxes (arrays, dictionaries, structs, classess, enum,  etc.) or optional chaining <br>(keep it inline,  e.g. ```Bundle.main.infoDictionary?["CFBundleShortVersionString"]```).

## 5. Testing Rules

- Unit tests use the project's standard framework; follow existing suite
  organization (one suite per module, `// MARK:` or describe-blocks).
- Tests are deterministic: frozen time, stubbed I/O, no real network,
  no wall-clock sleeps longer than needed, no assertions on timing/latency.
- UI/E2E tests assert structure and state, never performance or pixel data.
  Known-flaky patterns (async queries, overlapping instances, animation
  races) get explicit waits and teardown guards — document each workaround
  with a one-line comment at the site.
- If the harness forbids something (e.g. a test target that can't import a
  framework), respect it and note the constraint in a comment — don't fight
  the build system.

## 6. Communication

- Plan mode means read-only: observe, analyze, propose. Never edit, run
  write-shaped commands, or change configs while planning.
- Ask when scope is ambiguous (granularity, defaults, irreversible choices);
  otherwise decide and state assumptions briefly.
- Report in this shape: what changed (files), why, how verified (build +
  test counts), what's left. Short and factual.
- Push back when asked to do something harmful (deleting tests to go green,
  weakening assertions, committing secrets) — explain and offer the safe
  alternative.

## 7. Commits

- Conventional style: `type(scope): imperative summary` — e.g.
  `refactor(server): extract Hub for presence and send ordering`.
  Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`.
- Body (when non-trivial): what moved, why, verification line. Pure
  refactors state "no behavior change" explicitly.
- Commit messages describe the change; release notes describe user impact.
  Internal refactors don't belong in release notes.