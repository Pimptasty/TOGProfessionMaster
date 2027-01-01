# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Tool Usage (Always Follow)

**Always use dedicated tools for file operations — never Bash or PowerShell for these tasks:**

- **Read files** → Read tool (not `cat`/`type`/`Get-Content`)
- **Edit files** → Edit or Write tool (not `sed`/`Set-Content`/shell redirects)
- **Search content** → Grep tool (not `grep`/`rg`/`Select-String`)
- **Find files** → Glob tool (not `find`/`Get-ChildItem`/`ls`)

Only use Bash/PowerShell for operations with no dedicated tool equivalent: running scripts, git commands, process management.

## Peer review and harness contracts (Always Follow)

**Findings and harness requests travel through writ's inbox now, not files.** Read it at session
start with `{"tool":"review"}`. Peer-review findings arrive there; a gap in `Tests/wowapi` is a
request sent to the WoWAPITesting inbox. `Tests/HARNESS_CONTRACT.md` was deleted on 2026-09-30
(every request in it had been answered; git history keeps the thread). `docs/AUDIT.md` was deleted
on 2026-10-01: findings 29-33 were already inbox threads and 34-38 were fixed in code, so nothing
open was left in it; git history keeps rounds 1-30. Never recreate either file.

- **Never edit `Tests/wowapi`.** It is a submodule checkout; the next pull discards edits. A gap in
  the harness goes to the WoWAPITesting inbox as a request, with a reference implementation staged
  locally so the suite still runs.

## Project Overview

WoW Classic Era addon (Lua 5.1) that tracks guild profession recipes, cooldowns, and reagents across all characters and alts using a peer-to-peer sync system. Supports Vanilla/TBC/Wrath/Cata/MoP via a single codebase with version flags.

**Tech stack:** AceAddon-3.0, AceGUI-3.0, AceDB-3.0, AceComm-3.0, AceCommQueue-1.0, DeltaSync-1.0, LibGuildRoster-1.0, VersionCheck-1.0, LibDataBroker/LibDBIcon, CallbackHandler-1.0

## Development Rules (Always Follow)

- **Use AceGUI widgets** — never raw `CreateFrame()` unless a specific WoW API requires it.
- **Use AceGUI methods** — e.g. `widget:SetFont()` not `widget.label:SetFont()`. Raw fontstring calls leak into recycled widgets.
- **Persistent windows** — never call `Release()` on a window that stays open. Use `ReleaseChildren()` + `Show()` to refresh content, matching the PersonalShopper/Grouper pattern.
- **Tooltip positioning** — always use `addon.Tooltip.Owner(frame)` (defined in Compat.lua). Never call `GameTooltip:SetOwner()` directly.
- **Column header style** — every column header (and prominent count/status label above a list) must use `AceGUI:Create("InteractiveLabel")` with the brand color: `widget:SetText("|c" .. (addon.BrandColor or "ffFF8000") .. labelText .. "|r")`. Never hard-code `|cffffd100` or any other yellow — the brand color is the single source of truth and any future palette change should propagate everywhere automatically. Reference implementation: [GUI/CooldownsTab.lua:DrawHeaders](GUI/CooldownsTab.lua).
- **Never override class-level methods on AceGUI widgets** (e.g. `widget.LayoutFinished = ...`). AceGUI's release pool keeps non-event method overrides alive on the widget table; when the pooled widget is later recycled into another tab, your override survives and breaks the new owner's layout. SimpleGroup's class-level `LayoutFinished` auto-sizes the widget to fit its content (AceGUIContainer-SimpleGroup.lua:25) — replacing it will manifest as "huge gap" or "wrong size" bugs in the OTHER tab that recycled the widget. Only set callbacks via `widget:SetCallback("OnRelease"/"OnEnter"/etc.)` (those go in `widget.events` and AceGUI clears them on release). **The TabGroup IS pool-recycled** -- every time the window closes -- and TabGroup copies `LayoutFinished` onto each instance, so assigning or nil-ing it deletes the method for the next owner (TOGPM did exactly that until v1.5.1). To stop a container auto-sizing, call `widget:SetAutoAdjustHeight(false)`; AceGUI's Release clears that flag.
- **Any raw change to a pooled widget that AceGUI's Release does not undo needs a release hook.** Release clears `userdata`, `events`, width/height, `noAutoHeight` and the frame's points and parent -- nothing else. A fontstring setting (`SetWordWrap`), a texture, frame level, alpha or mouse flag set directly on a widget's parts survives into the next owner; undo it with `addon.W:OnWidgetRelease(widget, "togpm:<key>", fn)`. And **clear every `self._x = widget` reference in a release hook** (`OnWidgetRelease`), so a timer or callback that fires after the window closes cannot write into a widget another addon now owns.
- **Never call `widget.frame:SetScript(...)` directly on AceGUI widgets** — same pool-recycling hazard as above, but for raw frame scripts. AceGUI clears `widget.events` (the SetCallback registry) on Release but does NOT reset scripts set on the underlying `widget.frame`. Worse, many widgets' Constructors install their own internal dispatcher there (e.g. Button's `frame:SetScript("OnEnter", Control_OnEnter)`) — overwriting it both leaks into other addons via the pool AND breaks the recycled widget's `widget:SetCallback("OnEnter", fn)` for the next owner. **Default fix: use `widget:SetCallback("OnEnter"/"OnLeave"/"OnClick"/"OnValueChanged"/...)` — Button, Dropdown, EditBox, CheckBox all wire Control_OnEnter to fire that registry and AceGUI clears the registry on release.** Only when a widget has no native dispatch for the event you need (e.g. SimpleGroup right-click handlers, `OnMouseDown` on any widget) use `addon.AceGUIFrameScripts(widget, { OnMouseDown = function(f, btn) ... end })` in [GUI/MainWindow.lua](GUI/MainWindow.lua) — it saves the prior script and RESTORES it on release (not nils it). Reference: rowGroup right-click in `GUI/CooldownsTab.lua` is the only legitimate user of the helper today.
- **Never call `widget:SetCallback("OnRelease", ...)` on a widget you didn't construct in a one-shot context** — `widget.events.OnRelease` only holds one callback, and the helper above uses it. Any second SetCallback("OnRelease", ...) on the same widget will stomp the cleanup and reintroduce the leak. If you need to do work on release AND raw-script restoration, hand the work to the helper rather than calling SetCallback("OnRelease") yourself.
- **Raw frames parked in an AceGUI widget go back through the library.** When AceGUI recycles a widget into another addon's UI, any raw frame of ours still parented to it visibly bleeds into that addon. Whenever you `:SetParent(someAceGUIWidget.content)` on a raw frame, hand it to `addon.W:AttachRawFrames(widget, frame)` (LibAceGUIWidgets), which Hides it, re-parents it to UIParent and clears its points when the widget is released. Lists use `addon.GUI.ParkList` ([GUI/SharedWidgets.lua](GUI/SharedWidgets.lua)), which does exactly that for a session-lifetime RowList host; toolbar controls use the `Toolbar*` helpers, which do the same for their holders. The old hand-rolled `addon.GUI.DetachPool` and every raw row pool were removed in v1.1.3.
- **Look at other addons in the workspace first** — PersonalShopper, Grouper, etc. often have the exact pattern needed. Check them before inventing a solution.
- **Fix lint/compile errors automatically** without being asked.

## Tooling

There is no build system, test runner, or package manager. The `.toc` version placeholder `@project-version@` is resolved by the CurseForge/BigWigs packager on release.

- **Linting:** `.luarc.json` configures Lua 5.1 LSP (lua-language-server). Several checks are intentionally disabled (need-check-nil, deprecated, param-type-mismatch). The `libs/` folder is excluded from workspace analysis.
- **Version sync:** `.vscode/tasks.json` runs `wow-version-replication.ps1` on folder open to mirror the addon across WoW installations on this machine.
- **No automated tests.** Verification is done in-game.

## File Load Order (from TOC)

Understanding this matters because Lua has no `require`; each file must only reference symbols defined in earlier files.

1. `Locale/enUS.lua`. **Nothing is embedded** — LibDBIcon-1.0 and LibDataBroker-1.1 load from the standalone `LibDBIcon-1.0` addon (required dependency since v1.1.2), DeltaSync-1.0 from the standalone `DeltaSync` addon and LibGuildRoster-1.0 from the standalone `GuildRoster` addon, all declared in `## Dependencies`. The one exception is `UltimateProfessionMaster_Camelot.toc` (WoW Forever): LibDBIcon-1.0 is not published for Forever, so that TOC loads `Libs/LibDataBroker-1.1` then `Libs/LibDBIcon-1.0` first (LibDBIcon errors at load without LibDataBroker) and lists LibDBIcon-1.0 only under `## OptionalDeps`; LibStub keeps whichever copy has the higher MINOR. To undo once LibDBIcon ships for Forever: delete those two lines and folders, move LibDBIcon-1.0 back to `## Dependencies`, and empty `FOREVER_EMBEDS` in `Tests/loadorder_spec.lua`.
2. `TOGProfessionMaster.lua` — AceAddon instance, AceDB schemas, slash commands, utility functions
3. `Compat.lua` — version detection flags (`addon.isVanilla`, `addon.isTBC`, etc.) and API shims
4. `Data/` — static lookup tables (cooldown spell IDs, profession icons)
5. `Scanner.lua` — data engine: scans professions/cooldowns, manages DeltaSync, fires sync callbacks
6. `Modules/` — HashManager, ReagentWatch, SyncLog
7. `GUI/` — MinimapButton, MainWindow, BrowserTab, CooldownsTab, MissingRecipesTab, CraftingTab, GuildTab, AHProfitTab, ReagentTracker, Settings, Tooltip

## Architecture

### Data Storage (AceDB)

Two SavedVariables:

**The folder rename.** The addon folder, the TOCs and the saved tables are `UltimateProfessionMaster`, `UltimateProfessionMaster*.toc`, `UPM_GuildDB` and `UPM_Settings`. The game names a saved file after its folder, so the release also ships a `TOGProfessionMaster` folder (in the repo at `TOGProfessionMaster/`, moved beside the addon by `.pkgmeta` `move-folders`) with seven TOCs and one empty file, declaring the old `TOGPM_GuildDB` / `TOGPM_Settings`. Every addon TOC lists it in `## OptionalDeps`, so its data loads first, and `Modules/LegacyImport.lua` copies it into the new names at the top of `OnInitialize`, before AceDB opens them (merging when the new table already exists, and stamping `importedIntoUltimateProfessionMaster` into both). Internal names that other clients or addons see are NOT renamed: the AceAddon name (pinned as `addon.name = "TOGProfessionMaster"`, which VersionCheck keys on), the `TOGPM` global, the sync namespace `TOGPmv3`, the LibDataBroker and AceConfig names, and the AceLocale app name. Anything that needs the real folder (metadata, the profiler, texture paths, the blocked-action check) reads `addon.folder`. Never hard-code either folder name in a path. This is the same design as Ultimate Guild Invite v2.38.1. Specs: `Tests/legacyimport_spec.lua`. `tools/rename-to-ultimate.ps1` does the one-time rename of the working folder.

**`UPM_GuildDB`** (account-wide, guild-scoped):

```lua
.global.guilds["Faction-GuildName"] = {
  recipes:         [profId][recipeId] = { name, icon, reagents, crafters={charKey→true}, ... }
  skills:          [charKey][profId] = { skillRank, skillMax }
  cooldowns:       [charKey][spellId] = expiresAt  -- absolute server-time UNIX timestamp
  specializations: [charKey][profId] = spellId
  altGroups:       [charKey] = { array of account characters }
  hashes:          [itemKey] = { hash, updatedAt }
}
```

**`UPM_Settings`** (per-character UI prefs + lists):

```lua
.char = { shoppingList, shoppingAlerts, frames }  -- shoppingAlerts = crafter-online opt-in per recipe
```

**Key formats:**

- Guild key: `"Faction-GuildName"` — realm intentionally omitted for connected-realm clusters
- Character key: `"Name-NormalizedRealm"` via `GetNormalizedRealmName()`
- Cooldowns stored as absolute timestamps; transmitted as relative seconds-remaining and converted on receipt

### Data Flow

```text
WoW events (TRADE_SKILL_SHOW, BAG_UPDATE_COOLDOWN, etc.)
  → Scanner.lua  (scans, merges into GuildDB, invalidates hashes)
  → HashManager  (maintains Merkle-style leaf hashes for cooldowns + recipe sets)
  → DeltaSync-1.0 (broadcasts payload; P2P hash negotiation avoids redundant transfers)
  → Scanner.OnGuildDataReceived() (merges incoming data, rebuilds hashes)
  → CallbackHandler fires GUILD_DATA_UPDATED / SYNC_SENT / SYNC_RECV
  → GUI modules read GuildDB directly on refresh
```

**Broadcast debounce:** 30s coalescing timer in Scanner; P2P hash-offers sent on login.

### Module Communication

Modules do **not** call each other directly across layers. Communication uses:

1. **AceEvent** — WoW game events (PLAYER_ENTERING_WORLD, TRADE_SKILL_SHOW, etc.)
2. **`addon.callbacks`** (CallbackHandler-1.0) — custom events: `GUILD_DATA_UPDATED`, `SYNC_SENT`, `SYNC_RECV`, `REAGENT_WATCH_UPDATED`
3. **Shared GuildDB** — GUI modules read `gdb` directly; Scanner writes it

### Version Detection (Compat.lua)

`addon.isVanilla` / `addon.isTBC` / `addon.isWrath` / `addon.isCata` / `addon.isMists` are set at load time from `GetBuildInfo()` build number ranges. All version-branching uses these flags directly — no polymorphism pattern.

### DeltaSync-1.0 (external P2P library)

Loaded from the standalone `DeltaSync` addon (declared in `## Dependencies` and `.pkgmeta required-dependencies`). Resolved at runtime via `LibStub("DeltaSync-1.0", true)` in [Scanner.lua](Scanner.lua) — guild sync silently disables if the dependency is missing.

**Multi-host API (DeltaSync v4.0.0 / LibStub MINOR 15+).** DeltaSync is no longer a singleton. `Scanner:InitDeltaSync` creates an **isolated per-host object** via `DSlib:NewHost({…})` and stores it in `Scanner.DS`; it does **not** call the old `DS:Initialize` (that path kept per-addon state on the one shared LibStub table, so two DeltaSync consumers in a client clobbered each other). The init **hard-gates on `DSlib.NewHost and DSlib.MINOR >= 15`** — an older/stale DeltaSync disables guild sync rather than falling back to the singleton. Everything is called on the host, never the bare `DSlib` handle: every consumer already reads `Scanner.DS` (Settings guild-mode toggle, `TOGProfessionMaster.lua` roster sync) or receives it as a parameter (`HashManager:RebuildOnFirstLoad(DS, …)` / `:PadMissingProfessionPlaceholders(DS, …)` / `:ComputeHash`), so the host propagates automatically. The host inherits the full `DS:` method surface via a metatable, and the wire format is unchanged — a v15 host interoperates with any peer as before.

Custom P2P sync protocol built on AceComm. Key concepts:

- 7 logical channels: VERSION, DATA, QUERY, RESPONSE, DELTA, OFFER, HANDSHAKE
- Full payload on first contact → delta sync → hash-based leaf negotiation for ongoing sync
- `HashManager` provides the leaf keys (`cooldown:Name-Realm`, `recipes:profId`) and roll-ups (`guild:cooldowns`, `guild:recipes`)
- AceCommQueue-1.0 wraps `SendCommMessage` to prevent CRC errors under high traffic
- The `LibGuildRoster-1.0` LibStub library (the standalone `GuildRoster` addon, also vendored inside DeltaSync; MINOR ≥ 6 for the sister-roster API, MINOR 5+ for the base roster) is the **sole source of guild-roster truth** for TOGPM. Resolved as `Scanner.GuildRoster = LibStub("LibGuildRoster-1.0", true)`. It exposes query methods (`GetOnlineMembers`, `IsOnline`, `IsInGuild` — now a **strict** membership check, with a live-scan fallback before the first build, so display sites guard on `IsReady()` to avoid early-login false-flags — `IsReady`, `NormalizeName`, `GetNormalizedPlayer`) and CallbackHandler-1.0 transition events (`OnMemberOnline`, `OnMemberOffline`, `OnMemberJoined`, `OnMemberLeft`, `OnRosterReady`, `OnRosterUpdated`, `OnMemberRankChanged`, `OnRosterHashChanged`). The crafter-online alert in [TOGProfessionMaster.lua](TOGProfessionMaster.lua) registers `OnMemberOnline` on it. LibGuildRoster-1.0 replaced the retired GuildCache-1.0 in TOGPM v0.10.0; it is a capability superset that adds a multi-roster store (`SetSisterRoster`, `RemoveSisterRoster`, `GetRoster`, `GetRosterHash`, `IsInAnyRoster`, `MarkOnline`, `GetOnlineMembersScoped`, `GetHomeGuildKey`).

**Cross-guild ("sister guild") ownership, since v1.0.10 / LibGuildRoster MINOR 18 (GuildRoster 0.7.0):** the allied-guild LIST, its officer gate and gossip, the roster PULL (the library's own two messages over WHISPER -- no DeltaSync RosterSync host), the roster persistence (`LibGuildRosterDB`, keyed by home guild), the login re-feed and the GUILD relay are ALL the library's. The user's directive, 2026-09-13: *"i need it to not step on each other, because i need to build that into togbank too"* / *"probably best to do it in the library"* -- one list and one roster store for every TOG addon on the account. **TOGPM must never grow a feeder of its own again**: `addon:GetSisterGuilds` / `GetSisterGuildKeys` / `IsSisterGuildKey` / `SetSisterGuilds` are thin readers over `lib:GetSisterGuildNames` / `GetSisterGuildKeys` / `IsSisterGuildKey` / `SetSisterGuildNames`, the guild-scoped views refresh on the library's `OnSisterConfigChanged` / `OnSisterRosterUpdated` callbacks (registered in `Ace:OnEnable`), and `addon:MigrateSisterGuildsToLibrary` (run from `OnRosterReady`) moves an older build's `profile.sisterGuilds` / `guild.sisterRosters` into the library once and deletes the copies. The allied-guild **name tags** (`Ahmbrai <Other>`) are the library's too since MINOR 35 (the user, 2026-10-17: *"it should feed that to every addon that consumes a sister guild"*): `addon:GetGuildAbbrev` / `GetCharGuildAbbrev` / `SetGuildAbbrevOverrides` read and write `lib:GetGuildTag` / `GetCharGuildTag` / `SetGuildTag`, views repaint on `OnGuildTagsChanged`, and `addon:MigrateGuildTagsToLibrary` moves an old `profile.guildAbbrevs` once. Never re-add a TOGPM derivation or tag store; only the colour (`addon.GuildTagSuffix`) is TOGPM's. What is still TOGPM's is the profession DATA exchange with a sister guild -- `Scanner:RequestSisterData`, the `sister-pull` DELTA handler and the merge gate -- which gates on the library's list. **No `/who` anywhere**: GuildRoster carries a recorded directive against it (`C_FriendList.SendWho` needs a hardware event). Specs: `Tests/sisterguild_spec.lua`.

### GUI Pattern

All tabs follow the same structure:

- `MainWindow.lua` holds the root AceGUI Frame and TabGroup; routes tab switches
- Each tab (`BrowserTab`, `CooldownsTab`, `CraftingTab`, ...) implements `:Refresh()` which calls `ReleaseChildren()` then rebuilds content
- **Lists** in every tab are LibAceGUIWidgets RowLists (virtual rows, header, sort, hover and selection from the library), parked through `addon.GUI.ParkList`, with the scroll position kept per tab by `addon.GUI.ListScroll`
- Settings panel is generated by AceConfig-3.0 (appears in ESC → Game Menu → Options)

### External recipe sources (Modules/ExternalSources.lua)

Crafters for guild members UPM has no data for are pulled from **Ultimate Guild Roster Helper** (`UGRHelper.API`, armory data, WoW Forever) on `OnRosterReady`. UPM reads only each profession row's `spells` array (spell ids written by the UGRH App, requested on thread 99b717fa) and does **no id translation** -- the operator's call, 2026-12-01. The row's `recipes` array is armory recipe ids, not spell ids, and is ignored; a row without `spells` imports nothing. **Imported data rides the normal sync** (operator, 2026-12-01: "in a guild, there may only be ONE person that imports the data. we need to be able to share it with everyone in the guild using UPM"): each member is written as their own client's scans would write them -- the armory's full profession list becomes their authoritative profession snapshot (`gdb.skills[member]`, `lastScan[member].professions` = the App's fetch time), each profession's spells go through `Scanner:MergeRecipesIntoGdb`, a profession no longer listed is pruned by `ReconcileCraftersAgainstSkills`, and the crafters / skills / professions hashes are minted and a broadcast scheduled. The `professions:<member>` leaf is what carries a dropped profession to every guildmate (operator: "when someone's tradeskills change [...] we should be able to detect this on the import"). Newest snapshot wins: a member is written only when the fetch time is newer than `lastScan[member].professions`, never for the logged-in character, and never from an empty profession list. Never add a sync filter for it.

### Optional Dependencies

- **TOGBankClassic** — when loaded, adds "Bank" stock buttons in the recipe browser
- **GreenWall** — when loaded, cooldown announcements relay to confederate guild channel

## Changelog & Commit Process (Always Follow)

**Before every commit, you MUST:**

1. Ask the user: "What version should I use for this commit? (current latest is vX.X.Y)" — check `CHANGELOG.md` for the current latest.
2. Wait for their answer before writing the changelog entry or running `git commit`.
3. Stage **all** modified and untracked addon files — never cherry-pick only the files you worked on. Run `git status` first and add everything relevant.

**⚠ WHEN to ask, because getting the timing wrong is worse than not asking.** Steps 1-2 belong to **commit time** and to writing **release documentation** — patch notes, the CurseForge description, a tag message. That is the whole of their scope.

**Never ask about the version in a reply to a bug report, mid-diagnosis, in a "here's what I found" message, or in a status summary.** When the user has just said something is broken, an unrelated procedural question reads as changing the subject to dodge being told you got it wrong — that is how it lands whatever you intended. It happened twice in one session on 2026-08-07 and was the single thing that made the user angriest.

Finish the diagnosis, fix the defect, *then* ask when you actually reach the commit. If a version number has to appear in a code comment while you are still working, pick the obvious next one, say so in a clause, and confirm it at commit time rather than blocking.

Context for why it can wait: the user develops against an **unpackaged working copy**. The TOC's `@project-version@` is only substituted by the packager at release, so a dev install renders the placeholder literally and nothing being tested depends on the number.

**Release tagging (Always Follow):**

- Release tags MUST use the template **`UltimateProfessionMaster-vX.Y.Z`** (e.g. `UltimateProfessionMaster-v1.7.0`) — **never** a bare `vX.Y.Z`. Changed at v1.7.0 for the rebrand (operator, 2026-10-21: "you need to tag this as UltimateProfessionMaster-v1.7.0 we need to change the tags to align with the brand"); every release through v1.6.1 is tagged `TOGProfessionMaster-vX.Y.Z` and those tags stay as they are. The tag is the addon's version string (`@project-version@`); VersionCheck-1.0 compares only its digit groups, so the prefix change does not affect guild version checks.
- Pushing any tag triggers the release workflow (`.github/workflows/release.yml` fires on `tags: '**'`), which packages and publishes to CurseForge. Only create/push a tag when the user explicitly asks.
- Tag the exact commit being released (annotated tag) and push it: `git tag -a UltimateProfessionMaster-vX.Y.Z -m "..." <sha>` then `git push origin UltimateProfessionMaster-vX.Y.Z`.

**Changelog rules:**

- `CHANGELOG.md` lives at the repo root. Update it on every commit — never skip it.
- Always prepend a new entry. Never edit existing entries.

**Format:**

```markdown
## [v0.0.X] (YYYY-MM-DD) - Short Title

### New Features
- **Feature name** — What it does, why it matters, where to find it. Location: `GUI/File.lua`.

### Bug Fixes
- **Bug description** — Root cause and fix. Location: `Module/File.lua`.

### Improvements
- **Improvement** — What changed and why.

---
```

- Increment patch (Z) for bug fixes/polish; minor (Y) for new user-facing features.
- Today's date is always available in the system context as `currentDate`.
- File locations reference TOGProfessionMaster paths (e.g. `GUI/BrowserTab.lua`), not copy-addon paths.

**CurseForge description rules:**

- `docs/Curseforge_Description.html` lives in the repo and is committed and pushed like any other file (it is pasted into the CurseForge listing by hand; `.pkgmeta` ignores `docs`, so it never ships in the package). Update it on every commit alongside `CHANGELOG.md`.
- The "Recent Updates" section in the HTML keeps **only the last 5 patches**. When prepending a new patch entry, drop the oldest one so the section stays at 5 entries max.
- The HTML patch entries should match the CHANGELOG format but condensed (one bullet per fix/feature, code-formatted file paths, `&mdash;` for em-dashes, `&ge;` for `>=`, `&rarr;` for arrows).

## Common Slash Commands

```text
/togpm          -- open main window
/togpm sync     -- force immediate broadcast of own data
/togpm debug    -- toggle debug output
/togpm purge    -- purge all guild data
/togpm version  -- show addon version
```
