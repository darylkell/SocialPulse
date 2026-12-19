# ChatPulse Changelog

## v1.1.0
### New Features
- **Boxless Compact Message Feed:** Replaced bulky individual message cards with a clean, single-column Discord/IRC-style message flow (`HH:MM  Sender:  Message`) that fits 2–3× more messages on screen, automatically groups consecutive messages from the same sender, and adds subtle hover highlights.
- **Compact Pop-Out Mini-Window (Default Mode, `R`-Key Reply & Smart Combat Routing):** Whispers from Toast, Floating Widget, Auto-Open, and pressing `R` / `Shift+R` to reply open directly into a distraction-free, draggable, resizable mini-window with full persistent history (300 messages), scrollbar, **Copy**, **Clear**, **Invite**, **Who**, **Trade**, **Note**, Request banner, **Dock**, and saved position/size. After combat (and via the Floating Widget), whispers from **1 player** open straight into their mini-window, while whispers from **2+ different players** open the main window on the **Unread** tab. Both default pop-out and `R`-key behaviors are toggleable in Settings.
- **Improved Message Request Banner:** Redesigned the unknown-sender request alert with a high-contrast amber glass card, clear title and explanation, color-coded **Accept** (emerald) and **Block** (crimson) buttons with tooltips, and a live pending count badge on the **Requests** tab.
- **Live Character Counter & Auto-Split (>255 chars):** Typing or pasting long messages displays a live character counter and automatically splits messages exceeding WoW's 255-byte limit into `(1/2)`, `(2/2)` parts without breaking words, UTF-8 characters, or item links.
- **Clickable URL Copy Links:** Automatically detects web links (`http(s)://`, `www.`, Discord, Wowhead, WarcraftLogs, Raider.IO) in Whispers, Channels, and Pop-outs; clicking any link opens a pre-selected `Ctrl+C` copy popup.
- **Auto-Invite Keyword:** Automatically invite whispering players when they send a configured keyword (e.g. `inv, 123`), with a **Friends & Guild only** safety toggle in Settings.
- **Enhanced Message History & Channel Search:** Sidebar search now displays matching message counts and snippets with a quick clear button, highlights matching rows in gold, and adds a live search bar inside Guild, Party, and Raid channel headers.
- **Quick Trade Action & Context-Aware Right-Click Player Menu:** Added **Trade** to the Whisper header, Pop-out window, and Right-Click Player Menu, and enabled right-clicking the player name/avatar in both the main Whisper header and Pop-out mini-window (automatically hiding the redundant **Whisper** button when you are already messaging that player).
- **Auto-Prune Old Conversations:** Automatically clean up old read, unpinned conversations (`Off` / `7` / `14` / `30` / `60` days) from Settings to keep `SavedVariables` lightweight.
- **Raid Target Icons (`{rt1}`–`{rt8}`):** Renders WoW raid target icons (`{rt1}`–`{rt8}`, `{star}`, `{skull}`, `{cross}`, `{moon}`, `{diamond}`, `{triangle}`, `{square}`, `{circle}`, and localized client tags) natively inside Whispers, Channels, Pop-outs, and Toast notifications (ideal for Questie & raid callouts).
- **Proportional Scrollbars & Custom Jump-to-Bottom Icon:** Added a proportional vertical scrollbar and a custom frosted-glass double-chevron jump-to-bottom button (`icon_scroll_down.tga`) to the Chat History export popup, main chat feed, and Pop-out mini-windows.
- **Full 20-Language Localization:** Complete translations for all v1.1.0 UI elements, tooltips, alerts, and settings across all 20 supported languages.

### Polish & Fixes
- **Cross-Version `Shift+Click` Item/Spell/Quest Linking:** Fixed Shift+Click link insertion into ChatPulse main, pop-out, and toast input boxes across Classic Era, WoW Forever (`1.60.1`), and Retail (`11.x`/`12.x`) by hooking `ChatFrameUtil.InsertLink`, `ChatEdit_InsertLink`, `HandleModifiedItemClick`, `SetItemRef`, and bubble hyperlinks, while suppressing accidental `StackSplitFrame` popups.
- **Taint-Free Who Lookup (`ADDON_ACTION_BLOCKED` Fix):** Removed direct protected `SendWho()` calls; local Guild/Party/Raid/Friends info still loads instantaneously, while unknown players display cached info plus a secure `/who` macro button that updates the card live on `WHO_LIST_UPDATE`.
- **Floating Widget Anchor Lock & Smart Expansion:** Fixed the floating unread widget shifting position when expanding; the icon now stays pixel-locked in place and expands smoothly to the **right** on the left half of the screen, or to the **left** on the right half of the screen.
- **Compact Header & Layout Polish:** Reduced Whisper header height for more message space, widened the **Clear** button so localized labels never truncate, added `|cn...:` modern item quality color link support, fixed `GameTooltip:SetText` alpha arguments, and consolidated UI references to stay well below Lua 5.1's 60-upvalue limit.

## v1.0.0 (Release)
### New Features
- **Bottom Channel Tabs (Whispers, Guild, Party, Raid):** Switch between Whispers, Guild, Party, and Raid chats directly inside ChatPulse with persistent history across `/reload` and sessions (up to 150 messages per channel).
- **Full-Width Channel View:** Switching to Guild, Party, or Raid automatically hides the Whisper sidebar so group conversations expand cleanly to full width.
- **Send Messages to Channels:** Type and send messages directly to Guild, Party, Raid, or Instance (`INSTANCE_CHAT` for LFG/LFR/BG groups) right from the ChatPulse input bar.
- **Class-Colored Group Bubbles & Role Tags:** Incoming channel messages display each sender's class color along with `[L]` (Leader) and `[RW]` (Raid Warning) badges.
- **Click-to-Whisper & Right-Click Player Menu in Channels:** Left-click any player's name in Guild, Party, or Raid to open a Whisper; right-click their name for a quick context menu (Whisper, Invite, Who, Copy Name).
- **In-Addon Player Info ("Who") Card:** Clicking **Who** displays a themed ChatPulse player info card (Level, Class, Guild/Rank, Zone, Online status, plus quick Whisper & Invite buttons) instantly for Guild/Party/Raid/Friends and via live `/who` lookup for other players.
- **Smart Auto-Scroll & Scroll-to-Bottom Button:** Scrolling up to read older messages pauses auto-scroll and shows a floating button to jump back to the latest messages.
- **Sent Message History (`Up` / `Down`):** Press the Up/Down arrow keys in the input box to cycle through your recently sent messages without losing your current draft.
- **Chat Font Size Controls (`A-` / `A+`):** Quickly increase or decrease chat message font size (`9px`–`20px`) right from the top bar with live tooltips, persisted across sessions.
- **Per-Tab Unread Counters & Status Indicators:** Live unread counts on each bottom tab, guild/group member status in the header, and automatic input locking when you are not in a guild, party, or raid.

### Polish & Fixes
- **Window Layering Fix:** Raised the main window strata to `HIGH` with `SetToplevel(true)` so ChatPulse stays cleanly above Auction House, Bags, and other game panels while keeping Dialogs and Tooltips on top.
- **Immediate Roboto Font Application:** Dynamically created message bubbles now render immediately with the bundled Roboto font (or CJK font).
- **Silent Login:** Removed the chat login banner message to keep your chat frame clean on login and `/reload`.
- **20-Language Localization:** Full translations for all new channel tabs, menus, Who card, font tooltips, placeholders, and status messages across all 20 supported languages.

## v1.0.0-beta.1
- Initial beta release with modern pop-up Whisper & Battle.net messenger, zero focus-steal mini-toasts, smart folders, persistent history, 6 themes, and 20 languages.
