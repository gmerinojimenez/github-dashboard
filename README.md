# github-dashboard

Native GitHub dashboard for macOS (iOS and Android planned). Shows your open PRs,
PRs awaiting your review, recently merged PRs with post-merge CI, and fires
local notifications on new comments, failed jobs, review requests, and merges.

## Structure

```
apps/
  macos/                  # SwiftUI app (Xcode project generated via XcodeGen)
    project.yml
    GithubDashboard/      # App sources
packages/
  GitHubDashboardKit/     # Swift Package with the networking, auth, polling, diff, notifications logic.
                          # Designed to be reused by the future iOS app target.
```

## Prerequisites (macOS)

- Xcode 15.4+ (macOS 14 SDK) and a machine running macOS 14+.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`.
- A GitHub OAuth App (see below).

## Register a GitHub OAuth App

1. GitHub → Settings → Developer settings → OAuth Apps → New OAuth App.
2. Homepage URL: anything (e.g. `https://example.com`).
3. Authorization callback URL: anything (e.g. `https://example.com`). We don't use it — auth is done via the device flow — but GitHub requires the field to be filled.
4. **Check "Enable Device Flow"** and save.
5. Copy the **Client ID**.

## Build & run

```bash
cd apps/macos
xcodegen generate
open GithubDashboard.xcodeproj
```

Then press ⌘R in Xcode. On first launch:

1. Accept notification permission.
2. Open **Settings → Account**.
3. Paste your GitHub OAuth **Client ID** into the text field.
4. Click **Connect with GitHub**. The app will open `https://github.com/login/device` in your browser and copy a one-time code to your clipboard; paste it there and authorize. The app finishes the flow automatically.

## How it works

- `GitHubClient` issues a single GraphQL query per refresh pulling the three
  lists (mine open, review-requested, recently merged).
- `PollingEngine` runs on a configurable interval (1/3/5/10 min), feeds
  snapshots into `DiffEngine`, and emits `NotifiableEvent`s:
  comment / CI failure / review requested / merged / post-merge CI failure.
- Events are filtered by the user's scope and mute list, then delivered as
  local notifications via `UNUserNotificationCenter`.
- Token is stored in Keychain; settings and snapshot cache live under
  `~/Library/Application Support/GithubDashboard/`.

## Tests

```bash
cd packages/GitHubDashboardKit
swift test   # runs DiffEngineTests
```

## Roadmap

1. **macOS** — this iteration.
2. **iOS** — new app target reusing `GitHubDashboardKit`; background polling
   via `BGAppRefreshTask`.
3. **Android** — Kotlin + Jetpack Compose, Ktor, WorkManager for polling,
   EncryptedSharedPreferences for the token.
4. **Optional backend** — Cloudflare Worker receiving GitHub webhooks and
   forwarding APNs + FCM push notifications for true real-time delivery.
