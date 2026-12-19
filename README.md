# SocialPulse

A modern popup chat, whisper messenger, persistent group/guild history tracker, and always-on **Friends Watchlist Overlay** for **World of Warcraft: Forever** (`Interface: 16001`, with Classic Era & Retail compatibility).

> **Fork Origin:** Forked from **ChatPulse v1.1.0** by `hknylmz` (MIT License) and renamed to **SocialPulse** (`SocialPulseDB`, `/sp`, `/socialpulse`).

---

## Added Functionality Since ChatPulse v1.1.0

### Always-On Friends Watchlist Overlay
- **Themed, resizable tabular overlay:** Styled with SocialPulse's active glassmorphic theme (`Skin.lua`), horizontally resizable (`160px`–`560px`) with auto-fitted columns, right-aligned zone column, subtle zebra striping, and a **`Chat`** button to open the main messenger window.
- **Modern `...` context menu (with hover tooltips):** Live toggles without closing the menu, including **Lock Position & Size**, **Transparent (hover-only chrome)**, and **Fade in Combat** (compatible with *Hide window during combat*).
- **Flexible friend & watchlist filtering:**
  - `Watchlist Only` — show only pinned Battle.net friends and manually added characters.
  - `Always Show Watchlist` — show all online friends *plus* watchlisted friends even while offline.
  - `Show Offline` & `In-Game Friends` toggles.
  - **Searchable Watchlist Picker (`Manage Watchlist...`):** Pin Battle.net friends or manually add/remove non-Battle.net characters.
- **Customizable row display:** Independently toggle `Class Icons`, `Character Name`, `Level`, `Location / Zone`, `Status Duration`, and `Prefer BattleTag`.
- **Multi-game Blizzard support:** Prioritizes active presence (`WoW: Forever > Other WoW > Other Blizzard Games > Battle.net App > Mobile`), displays Blizzard's native game icons, and tags other WoW flavors (`Retail`, `Classic`, etc.).
- **Duration & hover details:** Tracks offline duration (`lastOnlineTime` / guild roster / local `lastSeen`), AFK/DND/Online duration, **Last played** game/character (ignoring Battle.net App/Mobile), **Last WoW character**, and recent unread message previews in hover tooltips.
- **Row right-click menu:** Quick actions for `Open Chat`, `View Characters`, `Invite to Group`, `Mute Alerts`, and `Add/Remove Watchlist`.
- **Unread & VIP Watchlist alerts:**
  - Unread rows float to the top with a pulsing red glow, unread badge, and one-click **`OK`** button (or Right-click) to acknowledge without starting a reply.
  - Configurable **VIP Sound** (`Ready Check`, `Raid Warning`, `Level Up`, `Map Ping`, `Whisper`) with optional **VIP Alert in Combat** and taskbar flash.

### Battle.net Character Roster Tracker (`Chars`)
- Auto-records every WoW character a Battle.net friend is seen playing (name, class, level, realm, last known zone, last seen).
- Accessible via the **`Chars`** button in Battle.net chat headers or **`View Characters`** from the overlay row right-click menu.
- Supports manual **`+ Link Alt`** entries and native OK/Cancel confirmation dialogs before removing tracked characters.

### Per-Session Party & Raid History + Persistent Guild/Officer Chat
- **Per-session Party & Raid sidebar:** Groups chat into individual sessions tagged with your active character (`This Char` / `All Chars` filter pills in the sidebar, alt badges when viewing all characters, up to 40 unpinned sessions per channel, 300 messages/session, silent discard for 0-message groups, Pin protection, and Auto-Prune support).
- **Custom Session Rename:** Give any Party or Raid session a custom title (leave blank to revert to the auto zone name); custom names are searchable in the sidebar while keeping the original zone in the header metadata.
- **Session Notes:** Attach searchable personal notes to Party and Raid sessions, displayed in the session header.
- **Toggleable Join / Leave Events:** Automatically records member `+ joined` / `- left` notices in Party/Raid sessions (excluded from empty-session discard) with a **`J/L`** checkbox in the main title bar (and in Settings).
- **Identical-Roster Session Merging (optional):** Settings option (*Keep identical party/raid roster in one session*) to either split every run into its own session or automatically merge sessions from the same character whose complete participant roster matches an earlier saved session (with a `— Session resumed —` divider).
- **Guild-Scoped History + Officer Chat:** Stores Guild & Officer (`[O]`) history per `<GuildName>-<Realm>` (up to 500 messages each, Auto-Prune aware) so alts in the same guild share one history while alts in different guilds stay separate, with a header switcher button to browse other saved guild archives read-only.
- **Built-in Demo Data:** `/sp demo` and `/sp cleardemo` populate and cleanly remove sample Party, Raid, and Guild history without touching real logs.

### Per-Message Sender Metadata (`Cls`, `Lvl`, `Loc`)
- Snapshots each sender's **Class**, **Level**, and **Location / Zone** at the exact time a message is sent or received across Whispers, Battle.net, Guild/Officer, Party, Raid, Pop-outs, and Copy Log exports.
- Live title-bar toggles right on the main chat window:
  - **`Cls`** checkbox + **`Icon` / `Text`** style toggle (inline WoW class icon vs colored class name; Right-Click `Cls` also switches style).
  - **`Lvl`** checkbox — show/hide sender level.
  - **`Loc`** checkbox — show/hide sender zone.

### Alert Filters & Muted Alerts Manager
- **Alert source filters** in the overlay `...` menu: master `Enable Alerts` toggle plus per-source toggles for `Battle.net Friends`, `Watchlist & Added`, and `Everyone Else`.
- **Per-person mute sync:** Muting a person from the overlay row menu or chat window stays in sync across all views (messages continue to log silently without sounds, toasts, or unread badges).
- **Muted Alerts Manager (`/sp muted` / `Manage Muted...`):** Dedicated panel to view all muted Battle.net friends and characters, unmute with one click, or manually add people/characters to the muted list.

### UI, Notifications, Minimap & Bug Fixes
- **Quick notification dismissal:** Closing (`X`) or right-clicking an incoming toast marks the message read; the expanded floating bubble includes a quick `X` clear-all button and `Shift+Right-Click` clear-all (avoiding WoW Forever's middle-click Ping bleed-through).
- **Live chat status sync:** Syncs live friend online/offline status, offline duration (`Offline (3h)`), active Battle.net character name, and clean offline avatars into main chat and pop-out headers.
- **LibDBIcon / LibDataBroker minimap integration:** Registers cleanly with `LibDataBroker-1.1` + `LibDBIcon-1.0` at login when available (zero-dependency fallback otherwise), with an online friends breakdown in the minimap tooltip (`WoW`, `WoW (Other)`, active Blizzard games, `Battle.net`, plus `Unread`).
- **Comprehensive hover tooltips:** Added descriptive tooltips to all chat header, pop-out, and overlay context menu controls.
- **`R` reply input fix:** Deferred `SetFocus()` by 1 frame on the `R` reply hook so the triggering `'r'` keystroke is never typed into the chat input box.
- **Working `/who` & combat-safe Who card:** Replaced the broken combat-protected secure `/who` button with direct `C_FriendList.SendWho` calls on click so `/who` queries work reliably and the Who card can be closed in combat.

---

## Slash Commands
- `/sp` or `/socialpulse` — Toggle main messenger window
- `/sp config` — Open settings
- `/sp friends` (or `/sp f`) — Toggle Friends Overlay
- `/sp watch` — Open Watchlist picker
- `/sp muted` — Manage muted alerts
- `/sp test` — Send a simulated whisper
- `/sp demo` — Load demo Party, Raid & Guild history
- `/sp cleardemo` — Remove demo history
- `/sp theme [name]` — Switch theme
- `/sp lang [code]` — Switch language
- `/sp help` — Print all slash commands in chat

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
Forked from **ChatPulse v1.1.0** by `hknylmz` (MIT License).
