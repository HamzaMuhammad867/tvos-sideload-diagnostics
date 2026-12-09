# tvOS sideload diagnostics

A minimal, independent tvOS app (no networking, no web content) built in seven packaging
variants, to find which configuration makes Sideloadly fail with errors such as
`addAppId: not JSON (XML)` or terminate during install.

Every variant installs as the **same app** (`com.optesol.sldiag`) plus one Top Shelf extension ID
(`com.optesol.sldiag.topshelf`), so the whole matrix uses **at most 2 App IDs**. Variant G uses
`com.example.sldiag` on purpose. A free Apple ID can register only 10 App IDs per 7 days.

## Variants

| IPA | Contents | Signature / entitlements | Tests |
|---|---|---|---|
| `A-base` | app only | unsigned | Baseline: should always install |
| `B-framework` | + embedded dynamic framework (arm64) | unsigned | Embedded frameworks (stand-in for VLCKit) |
| `C-topshelf` | + Top Shelf extension | unsigned | Extensions → a 2nd App ID |
| `D-appgroup` | app only | ad-hoc signed **with App Group** | App Group registration on a free account |
| `E-full-appgroup` | framework + Top Shelf | app **and** extension ad-hoc signed **with App Group** | Orbrisa-like layout with entitlements present |
| `F-full-plain` | framework + Top Shelf | unsigned | Same layout, no entitlements |
| `G-example-bundleid` | same as F | unsigned, bundle IDs `com.example.sldiag(.topshelf)` | The unchanged default bundle ID in Orbrisa's `Configs/Orbrisa.xcconfig` |

When a variant installs, the app shows the variant name, bundle ID, framework status, embedded
extensions, and whether the App Group container is available. If the group is missing, the app
uses its own sandbox instead of crashing.

## Procedure (on Windows with Sideloadly)

1. Download `sideload-diagnostic-ipas` from the latest successful Actions run and unzip it.
   `validation.txt` lists each IPA's architecture, MinimumOSVersion, frameworks, extensions and entitlements.
2. In Sideloadly, use your normal Apple ID. Leave **Advanced options** at their defaults, except
   turn off any bundle ID change, so the IPA's own IDs are tested.
3. Install in order **A → B → C → F → D → E → G**. Each one replaces the previous version on the TV.
4. For each, record: ✅ installed and launched / ❌ Sideloadly error (copy the exact text) / 💥 Sideloadly closed.
   On a 💥 crash, copy the last lines of Sideloadly's log (*Show log* or the log file in `%APPDATA%\Sideloadly`).
5. Stop at the first failure and note the variant. Then also try **G** if you haven't yet.

## Reading the result

| First failure | Cause | Fix for a sideloaded build |
|---|---|---|
| none fail except **G** | `com.example.*` IDs can't be registered to your team (App IDs are unique across Apple developer accounts; com.example is taken or reserved) | Build with your own bundle ID (e.g. set it in `Local.xcconfig`), or let Sideloadly change the bundle ID. Extension IDs must keep the `<app id>.` prefix. |
| **C** (and E, F, G) | Extension App ID couldn't be registered: App ID limit reached, or extension handling | Wait for the 7-day App ID window, or remove the extension from sideload builds |
| **D** / **E** only | App Group capability or group registration is refused for the account | Remove `com.apple.security.application-groups` from sideload builds; code must handle a missing group container |
| **B** | Framework packaging (missing arm64 slice, nested frameworks, or framework signing) | Check `validation.txt` architectures; embed frameworks flat in `Frameworks/` |
| **A** | Account, Sideloadly or device problem, unrelated to packaging | Re-login in Sideloadly, update Sideloadly, check Apple ID 2FA / app-specific password |

Static validation runs on every build. **Installation results require your Apple TV**; nothing here
claims a variant installs until you've tested it.

## Build

GitHub Actions → *Build sideload diagnostic IPAs* → **Run workflow** (or push to `main`).
On a Mac: `brew install xcodegen && xcodegen generate && bash scripts/package.sh`.
