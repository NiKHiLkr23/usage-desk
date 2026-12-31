<p align="center"><img src="assets/brand/logo-horizontal-light.svg" alt="Usage Desk" width="350"></p>
<p align="center">Codex and Claude usage, reset times, and accounts. One click from your Mac menu bar.</p>
<p align="center"><a href="LICENSE">MIT licensed</a> · macOS 14+ · SwiftUI + AppKit · No third-party Swift dependencies</p>

![Real Usage Desk macOS app, with account email anonymized](assets/screenshots/usage-light.png)

Usage Desk is a local menu bar utility for tracking Codex and Claude subscription accounts.
See remaining five-hour and weekly quotas, reset countdowns, and any earned resets returned by Codex.
Select an account in a compact list, or expand the same panel to manage its connection.

[Website](https://usage-desk.nikhilkr.in/) · [Report an issue](https://github.com/NiKHiLkr23/usage-desk/issues)

> **Version:** 0.1.1, in development. **Distribution:** source only; no prebuilt app.
> Get the source from [GitHub](https://github.com/NiKHiLkr23/usage-desk) and build it on your Mac using the instructions below.

## Features

- Remaining quota percentages and reset countdowns for reported usage windows.
- Earned-reset counts and details when Codex supplies them; redeem resets in Codex.
- Separate local Codex sign-ins via your browser, plus connections to existing Claude CLI profiles.
- Quick account selection, expanded account management, and inline Preferences.
- One anchored panel, smooth resizing, full-row account hit targets, and quit confirmation.
- System appearance by default, optional Light/Dark overrides, and Reduce Motion support.
- Automatic refresh, wake refresh, optional menu bar percentage, and launch at login.
- Optional coffee button to prevent idle system sleep until turned off or quit. Display sleep and lid-close behavior stay with macOS; the active Pour animation honors Reduce Motion.

## Requirements

- macOS 14 or newer; Apple silicon or Intel. Local builds target your Mac by default.
- Xcode Command Line Tools with Swift 6 or newer to build the app.
- For Codex: a recent **Codex CLI** with ChatGPT sign-in and app-server usage endpoints.
  Follow [OpenAI's Codex documentation](https://developers.openai.com/codex/cli/) to install and sign in.
- For Claude: **Claude Code CLI**, signed in with a Pro or Max subscription.
- Use either provider or both. Chrome is optional. Multiple Chrome profiles can make multiple-account sign-in easier.

## Claude accounts

Open **Add account**, select **Claude**, enter a label, and connect your existing Claude CLI profile.
The default is `~/.claude`. If T3 Code sets `CLAUDE_CONFIG_DIR`, choose that same directory.
Usage Desk reads the account returned by Claude CLI and displays five-hour and weekly quota
windows. Additional CLI profiles can be connected separately; existing Codex profiles remain Codex.

Claude Code must be installed and signed in with a Pro or Max subscription. Choose its executable
in Preferences if it is not detected. If needed, the connection page provides a **Copy sign-in
command** action; run that command in Terminal, complete Claude's browser sign-in, then Refresh.
No API key, browser-cookie extraction, or status-line/settings modification is required.

The Claude connector uses the CLI's **experimental** `initialize` / `get_usage` control protocol,
including `skip_behaviors: true`. It never submits a model prompt or scans transcript content.
CLI protocol changes may require an update. Unavailable data is reported explicitly, and earned
reset credits are not inferred from quota windows. The connector is independent of T3 sessions.

## Build and run

With macOS 14+ and Xcode Command Line Tools providing Swift 6+, run:

```sh
curl -fsSL https://usage-desk.nikhilkr.in/install.sh | sh
```

[Inspect the installer](https://usage-desk.nikhilkr.in/install.sh) before running it.
It fetches a pinned source revision from this repository, verifies the commit, builds locally,
and installs an ad-hoc-signed app into `~/Applications` without sudo. It does not install the
Codex or Claude CLI, or sign you in. In an interactive terminal, it offers to open Usage Desk when
installation finishes. Otherwise, open it from your home Applications folder.
An existing app is never overwritten; quit it and move it to Trash before reinstalling.
Your account data is retained. This source installer does not download a prebuilt app or
provide a notarized distribution build.

To build a checkout manually:

```sh
zsh scripts/build.sh
open "dist/Usage desk.app"
```

The script creates an ad-hoc-signed local build with the app icon. For a universal binary:

```sh
zsh scripts/build.sh --universal
```

Click the menu bar percentage (or “usage desk”) to open the panel. Move the app into
Applications before enabling launch at login. Local builds are not notarized distribution builds;
we do not ask users to disable Gatekeeper.

## Connect your accounts

1. For Codex, the current CLI account is discovered automatically if already signed in.
2. For another Codex account, open **Accounts → Add account**, select **Codex**, enter a label, and choose a Chrome profile or the default browser. Complete OpenAI sign-in and verify the returned email.
3. For Claude, open **Add account**, select **Claude**, enter a label, and connect the signed-in CLI profile. Claude accounts are not added automatically.
4. Repeat for each account, completing one sign-in at a time.
5. Click an account in the compact list to view its usage. The account’s gear button opens its connection settings.

A Chrome profile's Google email can differ from its OpenAI email. The returned OpenAI email is authoritative.
The panel may close while Chrome is active; sign-in continues. Reopen it to check the result.
Removing an account stops tracking it and retains its local authentication files.

## Switch Codex accounts (experimental)

Quit ChatGPT desktop (if installed) and end running Codex sessions. In Accounts, choose **Switch** beside a signed-in Codex profile and confirm the email. Keep clients closed until verification finishes, then open a new CLI session (and relaunch ChatGPT if installed). To switch back, choose **Switch** beside the previous login. Clicking a row only changes the usage view.

This build requires private file-based logins (`0600`) and the default `~/.codex` home. It exchanges the two `auth.json` files atomically with `renamex_np(RENAME_SWAP)`, leaving history and configuration directories in place. It verifies identity through fresh standalone CLI instances (and ChatGPT desktop's bundled Codex CLI when installed) and attempts to reverse the exchange if verification fails. The desktop UI can maintain its own session. Account-specific cloud history and expired sessions depend on OpenAI.

## What this app does and doesn't report

Usage Desk displays the subscription data returned by each provider’s CLI. It does **not** expose every ChatGPT feature/model quota,
redeem resets, run model turns, or buy credits.
API-key-only accounts cannot report ChatGPT-plan quotas. Unknown values stay unknown;
a countdown reaching zero is not proof that a quota has replenished.

This is an independent community project, not affiliated with or endorsed by OpenAI or Apple.

## Privacy and local storage

The native app has no Usage Desk backend, analytics, or account service. Codex communicates with OpenAI
and Claude communicates with Anthropic for authentication and usage reads. Additional Codex accounts use separate local homes under:

```text
~/Library/Application Support/ResetDesk/accounts/<uuid>/
```

Claude profiles use the existing configuration directory you select (normally `~/.claude`); they do not get a Codex home. Provider, label, and directory metadata are in `accounts.json` beside the accounts folder. Codex stores credentials locally; treat these
files as sensitive. The existing bundle identifier and `ResetDesk` storage name remain stable
for compatibility. The website and app do not share accounts. See [Privacy](docs/PRIVACY.md)
and [Security](SECURITY.md). Website-only visitor measurement is documented in [Analytics](docs/ANALYTICS.md);
it does not measure app activity or installations.

## Development and contributions

```sh
swift test --scratch-path .build --cache-path .cache
node scripts/check-website.mjs
npm run preview
```

Open the local URL printed by the preview server. The website is buildless HTML/CSS/JS;
Node is only needed for local tooling. Version metadata is synchronized from `VERSION` with
`node scripts/version.mjs <version>` and checked with `npm run version:check`. Tests use synthetic data by default and skip all three live checks.
See [CONTRIBUTING.md](CONTRIBUTING.md) for optional integration tests, screenshot mode, and pull requests.

- [Architecture](docs/ARCHITECTURE.md)
- [Brand assets](assets/brand/README.md)
- [Release and notarization](docs/RELEASING.md)
- [Website configuration](website/README.md)
- [Changelog](CHANGELOG.md)
- [Code of conduct](CODE_OF_CONDUCT.md)

## License

[MIT](LICENSE). Includes the original Usage Desk source and brand artwork in this repository.
OpenAI, Anthropic, and Apple names and marks remain their owners' property. No rights to those marks are granted.
