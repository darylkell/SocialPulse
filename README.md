# SocialPulse

A modern popup chat, whisper messenger, and always-on **Friends Watchlist Overlay** for **World of Warcraft: Forever** (plus Classic Era & Retail compatibility), built on the MIT-licensed **ChatPulse** v1.1.0 by `hknylmz`.

## Key Features

### Friends Watchlist Overlay
- **Always-on tabular overlay** styled with SocialPulse's active glassmorphic theme (`Skin.lua`), horizontally resizable (`160px`–`560px`), lockable, with optional **Transparent (hover-only chrome)** and **Fade in Combat** modes.
- **Flexible filtering** via the **`...`** context menu:
  - `Watchlist Only` — monitor only pinned friends/characters.
  - `Always Show Watchlist` — show all online friends *plus* watchlisted friends even when offline.
  - `Show Offline` / `In-Game Friends` — customize visibility live without closing the menu.
  - **Searchable Watchlist Picker** (`Manage Watchlist...`) with manual character tracking for non-Battle.net friends.
- **Customizable row display:** Toggle `Class Icons`, `Character Name`, `Level`, `Location / Zone`, `Status Duration`, and `Prefer BattleTag`, with auto-fitted columns and zero dead space.
- **Multi-game Blizzard support:** Prioritizes active games (`WoW: Forever > Other WoW > Diablo IV / Overwatch 2 / Hearthstone / etc. > Battle.net App > Mobile`), displays Blizzard's native game icons, and tags other WoW flavors (`Retail`, `Classic`, etc.).
- **Unread & VIP alerts:**
  - Unread rows float to the top with a pulsing red glow, unread badge, and one-click **`OK`** button (or **Right-click**) to acknowledge without opening a reply.
  - **VIP Watchlist Alert Sound** (configurable: Ready Check, Raid Warning, Level Up, Map Ping, Whisper) with optional **in-combat alert** and taskbar flash.
- **Hover details & character roster:**
  - Hovering shows offline/AFK/DND duration, **Last played** game/character, **Last WoW character**, and recent unread message previews.
  - **Battle.net Character Tracker (`Chars`):** Auto-records every WoW character a Battle.net friend is seen playing (class, level, realm, last known location, last seen) — accessible from both chat windows (`Chars` button) and the overlay row right-click menu (`View Characters`).

### Enhanced Messaging & Notifications
- **Popup Chat & Pop-out Mini-Windows:** Live-synced friend online/offline status, offline duration (`Offline (3h)`), active Battle.net character, and clean offline avatars.
- **One-click Notification Dismissal:** Closing (`X`) or right-clicking the auto-popup toast marks the message read; the floating bubble also includes a quick `X` (or middle-click) clear button.

## Slash Commands
- `/sp` or `/socialpulse` — Toggle main chat window
- `/sp friends` (or `/sp f`) — Toggle Friends Overlay
- `/sp watch` — Open Watchlist Picker
- `/sp config` — Open SocialPulse Settings
- `/sp test` — Simulate a test whisper

## Installation (WoW: Forever)
1. Copy the `SocialPulse` folder into:
   ```text
   <WoW Forever>\World of Warcraft\_forever_\Interface\AddOns\SocialPulse
   ```
   Or run the included helper script on Windows:
   ```powershell
   .\deploy.ps1
   ```
2. Run `/reload` in-game and enable **SocialPulse** in your AddOns list.

## License & Attribution
Distributed under the **MIT License** — see [LICENSE](LICENSE).
Based on **ChatPulse** v1.1.0 by `hknylmz` (MIT License).
