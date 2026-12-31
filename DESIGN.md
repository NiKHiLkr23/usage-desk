# Usage Desk native interface

Keep the existing compact monochrome menu-bar panel, System appearance default, full-row
account hit targets, and interruptible size transitions with Reduce Motion support.

## Providers

Add account opens the shared form directly from every entry point. Codex / Claude choices
live on the form, each with a provider icon; Claude uses #D97757 orange. Preserve an unfinished
draft and its provider when returning to Add account.
Keep one account list and the existing Usage / Resets / Accounts tabs. Provider identity
travels with each stored profile; pre-provider saved profiles decode as Codex.
Use provider marks in the selected account header, quick account list, account menu, and
management sidebar. Provider text/tooltips/accessibility labels identify the icons.

Selecting a row changes the usage view. Each row owns a single unified hover and selection surface across its full width. An Active status pill marks the default Codex login; a compact Switch capsule sits beside signed-in saved Codex profiles and disables with a tooltip when switching is unavailable. Keep progress, success, and recovery feedback visible in Accounts.

Codex keeps the existing isolated browser sign-in flow. Claude connects an existing CLI
configuration directory, defaulting to ~/.claude. This matches the CLI identity used by T3
without replacing it. Users can choose a different configuration directory for another
account. A missing sign-in has a copyable, shell-quoted CLI login command and Refresh;
Usage Desk does not collect credentials or change Claude settings.

Claude usage is a point-in-time CLI control read, with its own five-hour/weekly windows.
Unknown windows stay unknown. Only report successful observation timestamps. Error recovery
preserves clearly labelled last-known usage. Claude resets show the reported schedule;
get_usage has no earned reset-credit feed, so hide the earned-credit controls for Claude.

Provider icons: Simple Icons v14.15.0 (CC0), notices in the bundled Resources/NOTICE.txt.
The website now uses an explicitly approved interactive native-style preview with sample accounts.
Keep authentic repository captures separate from the website preview.

## Action feedback

Copy buttons show a checkmark and “Copied” only after the clipboard accepts the value.
Keep their width stable and restore the normal label after two seconds; repeated copying
restarts that interval. A failed copy stays visible with a retry hint. Announce the result
to VoiceOver without retaining or announcing the command or sign-in URL. Feedback tasks
cancel when the control leaves the view. Use the same behavior for both providers.

Native menu items use a `Label` with an NSImage explicitly sized to 14 points. SwiftUI
frame/resizable modifiers do not define an NSMenu image’s size, and its bridge can drop
template tinting. Render menu icons with the current light/dark foreground; keep regular
provider icons templated. Retain the original pixel representation for crisp Retina rendering.

## Appearance motion

A circular reveal grows from the theme control over 480 ms. The overlay belongs to an AppKit
container above the SwiftUI hosting view, so appearance updates cannot remove its backing layer. Apply the new appearance immediately;
mask an in-memory picture of this app’s own content until the reveal completes. The overlay never
intercepts input and is discarded on replacement, navigation, dismissal or Reduce Motion. Never
persist or transmit the picture. Effective-theme changes only; System remains the default.

Apply explicit Light/Dark appearance to the owning popover window as well as the app.
Pass the chosen color scheme into SwiftUI so semantic colors repaint even when the menu-bar
anchor has its own appearance. System clears the application override and resolves the popover appearance from the app,
rather than its menu-bar anchor. Observe app appearance changes so System keeps following macOS.

## Keep awake

The dashboard footer places a 32-point coffee button immediately before Quit.
An app-owned IOKit PreventUserIdleSystemSleep assertion lasts only until toggled
off or app exit; it never persists across launch. Display sleep, lid-close and
forced sleep remain governed by macOS. Filled coffee plus a small solid dot mark
the active state even without hover, independently of color.

Pour is the selected dashboard design. While Off, hover plays forward once over
850 ms, holds, and resets immediately on exit. While On, the complete cup remains
visible while its brown liquid and steam follow a smooth 2.4-second periodic loop,
including without hover. Reduce Motion keeps a static, clearly active cup.
The animation clock exists only while On, motion is allowed, and its native window
is visible; hiding the popover stops rendering while retaining the sleep assertion.
Loop frames never acquire or release assertions.

Brew and Steam remain comparison-only alternatives in scripts/review-coffee.sh;
the normal app has no animation selector. Review recordings are native SwiftUI
animation studies with a synthetic footer and never account captures.
