<!-- charset-ok: this file is never drawn by the WoW client. The BigWigs packager
     publishes it verbatim as the GitHub release body and it is read on the
     CurseForge listing -- both render UTF-8, and the em dashes in entries up to
     v1.0.7 are already published under those release tags, so rewriting them
     would make the repo disagree with what people have read. New entries from
     v1.0.8 on use -- and -> . Added 2026-08-19. -->
# Ultimate Profession Master Changelog (formerly TOG Profession Master)

## [v1.20.0] (2027-01-01) - The addon folder is now UltimateProfessionMaster, and your data comes across

### Improvements

- **The folder, the TOCs and the saved data are renamed, and the old data is
  brought across.** The operator, 2027-01-01: "we need to do the work like we
  did for Ultimate Guild Invite, by making a new folder, migrating to it, and
  then migrating the save data so it's seamless for the users". The game names
  a saved file after the addon folder, so a plain rename would have started
  every player with an empty database. The release now ships two folders
  through `.pkgmeta` `move-folders`, as Ultimate Guild Invite v2.38.1 does:
  `UltimateProfessionMaster` (the addon; seven `UltimateProfessionMaster*.toc`,
  saving under `UPM_Settings` / `UPM_GuildDB`) and `TOGProfessionMaster` (seven
  TOCs and one empty file, not LoadOnDemand, declaring the old `TOGPM_Settings`
  / `TOGPM_GuildDB` so the old saved file still loads by name). Every addon TOC
  lists `TOGProfessionMaster` under `## OptionalDeps`, so the old data is in
  memory before `OnInitialize`. New `Modules/LegacyImport.lua` runs first in
  `OnInitialize`, before AceDB opens the new tables: for each old table not yet
  stamped `importedIntoUltimateProfessionMaster`, it deep-copies it into the
  new name, or merges into a new table that already exists (the new table's
  values win; of two lists the longer is kept whole), and stamps both. It
  copies rather than shares, so the old file stays as it was as a backup and
  a player who rolls back keeps everything. `LoadAddOn` is tried only when no
  old table is in memory and the old folder is not loaded. The outcome reaches
  the player as one chat line at login: data brought across, or the old
  folder would not load, with the game's reason. Locations:
  `Modules/LegacyImport.lua`, `TOGProfessionMaster.lua`, `TOGProfessionMaster/`,
  every TOC, `.pkgmeta`, `Locale/enUS.lua`.
- **Names other clients and addons see are unchanged, so updated and
  not-yet-updated guildmates keep syncing.** The AceAddon used to take the
  folder name from `...`, which would have renamed it with the folder and
  moved this addon to a new VersionCheck host. It is now pinned:
  `addon.name = "TOGProfessionMaster"`. The `TOGPM` global, the sync namespace
  `TOGPmv3`, the LibDataBroker, AceConfig and AceLocale names stay too. The
  real folder is `addon.folder`, and that is what the version lookup, the
  `/upm perf` profiler lines, the minimap icon path and the Crafting tab's
  blocked-action check now use (the client names a blocked addon by its
  folder, so the old literal would have ignored every block of our own).
- **Developer tooling.** `wow-version-replication.ps1` reads `.pkgmeta`'s
  `move-folders` and copies the `TOGProfessionMaster` folder beside the addon
  in every installed flavour, this one included, as the package does; a dry
  run shows where each moved file lands. `tools/rename-to-ultimate.ps1` does
  the one-time rename of the working folder, removes the old dev copies from
  the other flavours, points the test-harness submodule at the new path and
  installs the old-settings folder everywhere. `Tests/perf/openperf.lua` reads
  the new saved file when it exists and the old one otherwise. New
  `Tests/legacyimport_spec.lua` covers the import and the packaging wiring.

- **Every comment removed from the Lua code.** On the operator's directive
  (no comments in code), 16,803 comments came out of 139 of the 146
  git-tracked `.lua` files, specs included, through the
  `strip-comments-check` / `strip-comments-apply` desk tools (the harness's
  `Tests/wowapi/tools/strip_comments.lua`, as Ultimate Guild Invite did in
  v2.32.3). Per file the tool proves the code tokens are unchanged and that
  the result compiles before writing; none was refused. `---@` annotations and
  `-- luacheck:` directives stay. The embedded `Libs/` copies of LibDataBroker
  and LibDBIcon were excluded, as third-party code. The full suite passed
  after the strip (2,562). The history the comments carried is in this
  changelog, `CHANGELOG_ARCHIVE.md` and git. The TOCs are comment-free too:
  only `UltimateProfessionMaster_Camelot.toc` had any, three lines explaining
  that WoW Forever embeds LibDataBroker and LibDBIcon (recorded in CLAUDE.md
  and pinned by `Tests/loadorder_spec.lua`). Its `## OptionalDeps` line also
  gets the missing space after `TOGProfessionMaster,`.

### Bug Fixes

- **A guild sync message still waiting to go out is no longer queued a second
  time.** Found by AceCommQueue (inbox thread 6e0c6fd9) after the operator's
  capture showed up to 11 large messages queued at once on the data channel.
  The resend hold started when the broadcast was handed to DeltaSync and
  assumed 800 bytes a second on the wire. AceCommQueue now paces every addon
  from one shared budget of about 500 bytes a second and sends bulk traffic
  only when nothing normal is waiting, so a 12 KB crafter list could still be
  queued when its 25-second hold ran out, and a second request for the same
  version then queued an identical copy behind it. A guild broadcast is now
  sent through `Scanner:_BroadcastTracked`, which passes DeltaSync a completion
  callback: while the send is pending the same version is not sent again (for
  at most 10 minutes, in case no completion ever arrives); once it is
  delivered the normal 10-second hold starts from that moment; if the client
  refused it or it was never attempted, the hold is dropped so the next
  request sends it. This takes effect only with a DeltaSync that sets
  `BROADCAST_DATA_ONCOMPLETE`, which DeltaSync v4.11.0 (MINOR 37, released
  2027-01-01) does; with an older DeltaSync UPM behaves exactly as before.
  Location: `Scanner.lua`. Specs: `Tests/scanner_broadcast_spec.lua`, "a guild
  broadcast still on its way out", and `Tests/scanner_host_spec.lua`, "a guild
  leaf send through the real host", which drives the installed DeltaSync,
  AceCommQueue and AceComm, so it reads whatever DeltaSync is installed.

KNOWN COST: the guild database is held twice, in memory and on disk, for as
long as the old-settings folder is installed, because the old copy is kept as
the backup. Ultimate Guild Roster's fallback read of the saved table (used
only before UPM has started up) and PersonalShopper's load-order line name the
old names in their released versions; both addons have made the change, and it
reaches players with their next releases (PersonalShopper v0.9.3). Until a
player updates them, UGR's early fallback reads the old frozen copy and
PersonalShopper may load before UPM. Whether the CurseForge
app removes the old full install's files when the new package ships the
`TOGProfessionMaster` folder is not verified, and the whole migration is not
yet tried in game.

---

## [v1.19.1] (2026-12-30) - Search uses the widgets library's accent fold

### Improvements

- **Accent-free search comes from LibAceGUIWidgets.** The operator ruled on
  2026-12-22 that the fold belongs in the widgets library rather than in each
  addon. LibAceGUIWidgets v0.25.0 (MINOR 64) adds `W:SearchFold` with the same
  table, so UPM's own fold table is deleted and `addon.SearchFold` hands the
  text to the library. With an older LibAceGUIWidgets the search only
  lower-cases, as it did before v1.19.0. `addon.W_MINOR` stays at 36, because
  raising it turns the whole window off on an older copy just to keep one
  search nicety. The accent specs now run against the installed library.
  Locations: `Compat.lua`, `Tests/compat_spec.lua`.

---

## [v1.19.0] (2026-12-22) - Crafter name limit on item tooltips, accent-free search

### New Features

- **Crafter name limit on item tooltips** (Discord request, Natsu, 2026-12-17).
  The `[UPM]` crafters line listed every guild crafter of the item with no
  limit, about 150 names on a common craft. It now lists the first 10 and ends
  with "and more!". The limit is a new Settings slider, "Most crafter names on
  a tooltip", from 5 to 25; AceConfig's range control carries a text box that
  stays in step with the slider. It greys out while the crafters line is off.
  Online crafters are still sorted first, so the cut keeps them. The IDs line's
  `crafters=N` count still counts every crafter. The limit and its 5/25/10
  bounds live in `addon.Tooltip.MaxCrafterNames`, which clamps and rounds a
  saved value; Settings reads the same constants, and a spec pins the AceDB
  default to them. Locations: `Compat.lua`, `Tooltip.lua`, `GUI/Settings.lua`,
  `TOGProfessionMaster.lua`, `Locale/enUS.lua`.
- **Searches ignore accents** (Discord request, Vishiswaz, 2026-12-18: typing
  "Helena" should find "Hëlena", in every Ultimate addon). Every search box --
  Professions, Crafting, Missing Recipes, Guild and Profit Planner -- now runs
  both the typed text and the searched text through `addon.SearchFold`, which
  lower-cases and maps the accented Latin-1 letters (plus Œ/œ, Š/š, Ž/ž, Ÿ) to
  their plain letters (`ë` -> `e`, `ß` -> `ss`, `Æ` -> `ae`, `Þ` -> `th`).
  Letters with no plain equivalent are left as they are. The fold works on
  UTF-8 byte pairs with a lookup table, so text with no accents passes through
  after one `find`. The other two reports in the same Discord batch (the
  Relations row alignment and the relation picker's autofill) are Ultimate
  Guild Roster's member info pane and were forwarded there. Locations:
  `Compat.lua`, `GUI/BrowserTab.lua`, `GUI/CraftingTab.lua`,
  `GUI/MissingRecipesTab.lua`, `GUI/GuildTab.lua`, `GUI/AHProfitTab.lua`.

### Bug Fixes

- **"Script ran too long" after an Ultimate Guild Roster Helper import**
  (DeltaSync peer review, inbox d5c1a9c5, from a player report in
  #lib-deltasync, 2026-12-19). `External:Import` runs inside LibGuildRoster's
  `OnRosterReady` callback and re-hashed every profession it touched back to
  back in that one frame; each crafters hash walks the whole profession, so a
  large guild ran past the script time limit inside DeltaSync's hash and the
  import stopped part-way, leaving later professions' hashes stale. The
  professions now go to `HashManager:QueueProfessions`, which hashes one
  profession per frame from its own OnUpdate frame and calls the broadcast once
  the queue is empty. A profession already queued is not queued twice, so
  imports that land before the queue drains hash it once; a queue left from
  another guild's data is dropped. It is driven by OnUpdate rather than chained
  `C_Timer.After` calls (writ refuses a timer callback that re-arms a timer),
  and not by `addon.Warmer`, whose `Clear` empties the whole queue when the
  recipe browser re-warms and would drop a pending hash. DeltaSync's faster
  hash, in its next release, cuts each profession's cost further. The same
  back-to-back hashing ran in two more places that can touch every profession
  at once: merging a guildmate's synced data (`Scanner:OnGuildDataReceived`)
  and pruning a dropped profession's crafters
  (`Scanner:ReconcileCraftersAgainstSkills`). Both now queue their professions
  too. The scan and learned-recipe paths hash one profession per event and are
  left as they are. Locations: `Modules/HashManager.lua`,
  `Modules/ExternalSources.lua`, `Scanner.lua`.

- **The WoW Forever current-release spec could not load ItemDB 1.18.0.** It
  named `SourcesImenso.lua` and `SourceNamesImenso.lua`, which ItemDB v1.18.0
  removed, so the whole file failed to load. The list now matches ItemDB's
  Forever TOC (adding `ItemPlacesLearned.lua`), and the spec checks each file it
  loads against `ItemDB_Camelot.toc` / `ProfessionDB_Camelot.toc`, so the next
  removal names the file instead of failing at `loadfile`. Location:
  `Tests/foreverrelease_spec.lua`.

### Improvements

- **`Compat.lua` is at 100% line coverage** (was 95.84%, 24 lines). New
  specs cover the old container globals, the bare spell texture / link
  fallbacks and the no-spell-API answers, the WoW Forever talent read through
  `C_ClassTalents.GetActiveConfigID`, a specialization API with no family it
  reads, `Bank.StatusText`, and the bank request dialog's quantity-under-one
  and no-banker refusals, its "Unknown" item name, and its two anchor
  placements. Locations: `Tests/compat_spec.lua`, `Tests/talents_api_spec.lua`.
- **`Scanner.lua` is at 100% line coverage** (was 84.55%, 330 lines). New
  specs cover the sync host's callbacks (refused-send reporting, request
  routing including an allied guild's pull, delivery, guild-only mode, the P2P
  probes), the version-check recount and its 3-30 second clamp, the ten-minute
  catch-up broadcast, `/togpm status` and `/togpm dsstatus`, the WoW Forever
  and craft-window event paths, the salt shaker's second look, the trainer
  scan's item-link and name fallbacks, the spellbook name cache, the
  clock-rollover cooldown read, the two-read profession drop, Retail child
  lines, the allied-guild payload, and the merge's legacy skills leaf,
  ride-along ranks and specialisations, relayed alt groups and
  relay-fabricated profession lists. `MergeRecipeMetaIntoGdb`, which nothing
  had called since the recipemeta leaf was retired in v0.7.0, is removed with
  its three specs (spec removal approved by the operator). Locations: `Tests/scanner_host_spec.lua`
  (new), `Tests/scanner_sync_spec.lua`, `Tests/scanner_cooldowns_spec.lua`,
  `Tests/scanner_drive_spec.lua`, `Tests/scanner_learn_spec.lua`,
  `Tests/scanner_trainer_spec.lua`, `Tests/scanner_scan_spec.lua`,
  `Tests/scanner_merge_spec.lua`, `Tests/retaillines_spec.lua`.

---

## [v1.18.0] (2026-12-17) - Current release filter, crafting stations, quieter guild sync

### New Features

- **Current release checkbox on the Professions and Missing Recipes tabs**
  (operator, 2026-12-15), as Dibs has. One shared setting, on by default. It
  hides a recipe when a material, the item it makes, or its only scroll is not
  out yet in ItemDB's release data; a crafted material counts as out when some
  recipe for it that is valid on this client can be made. A recipe anyone in the
  guild data knows always shows, whether it is stored under its spell or under
  the item it makes, and the share export is not filtered. When the box hides
  every row, both tabs say so and how to see them. Only ItemDB's WoW Forever
  data carries release information, so the box appears only there. Location:
  `Modules/RecipeGate.lua` (`IsReleased`, `FilterReleased`),
  `GUI/SharedWidgets.lua` (`ToolbarReleasedOnly`), `GUI/BrowserTab.lua`,
  `GUI/MissingRecipesTab.lua`; specs in `Tests/recipegate_spec.lua` and, against
  the real Forever data, `Tests/foreverrelease_spec.lua`.
- **The Crafting tab names the station and tools a recipe needs** (operator,
  2026-12-15): a "Requires:" line under the reagents, such as a loom or sewing
  machine, with anything you don't have or aren't standing near in red. It
  re-checks twice a second while shown, so it turns white as you walk up. The
  client supplies the list: `GetTradeSkillTools`, `GetCraftSpellFocus` for the
  Enchanting window, `C_TradeSkillUI.GetRecipeRequirements` on WoW Forever.
  Location: `Modules/Crafting/CraftingEngine.lua` (`GetRequirements`),
  `GUI/CraftingTab.lua` (`RefreshRequirements`); specs in
  `Tests/craftingtab_draw_spec.lua`.

### Bug Fixes

- **Spellcloth and Shadowcloth showed each other's icon on the Cooldowns tab**
  (peer review from TOGTools, 2026-12-16). The icon overrides mapped spell 31373
  to item 24272 and spell 36686 to item 24271; ItemDB names 24271 Spellcloth and
  24272 Shadowcloth in every flavour and locale. Swapped. Location:
  `Data/CooldownIds.lua` (`ICON_OVERRIDES`).
- **Guild sync sent far more than it needed to** (field reading from TOGTools,
  2026-12-15: about 565 sync messages a minute on one client). DeltaSync's
  request format carries only `hash`, `version`, `keys`, `type` and `parent`,
  so the profession, player list and cooldown stamps UPM put beside them never
  arrived: per-player requests went unanswered and every profession difference
  ended in the whole crafter list going out to the guild. Those values now
  travel inside `keys` and `parent`. A crafters request is answered with the
  per-player hash list, and only the players that differ are then pulled.
  Roll-up requests carry 64 bucket sums (`HashManager:GetBuckets`,
  `FilterByBuckets`), so the answer lists only the buckets that differ. The
  same data is not sent again while the last copy is still leaving the client,
  including when a guildmate just sent it. A client no longer pulls its own
  character's leaves, and a cooldown expiry that re-reads within 2 seconds of
  the held one keeps the held value. Payloads no longer carry the `subsync`
  marker: a released version that saw it asked with a `player-subhashes`
  request whose profession DeltaSync drops, and nobody could answer. Without it
  that version asks for the whole profession and gets the whole list. The
  per-player list goes out as a `crafter-hashes` message, which released
  versions ignore. Answering for one player, or hearing such an answer meant
  for someone else (marked `scoped`), no longer closes our own open request for
  that profession. A `crafter-hashes` message whose profession is not a number
  is ignored, a leaf or sub-hash whose key is not text is skipped, and a skill
  rank that is not a number counts as zero, instead of raising an error that
  dropped the rest of the message. Location:
  `Scanner.lua` (`RequestOffered`, `ServeLeaves`, `ServeCrafters`,
  `ServePlayers`), `Modules/HashManager.lua`; specs in
  `Tests/scanner_sync_spec.lua`, `Tests/scanner_broadcast_spec.lua`.
- **A player's recipes that never arrived are asked for again** after 3
  minutes. When they arrive and the copies still differ the wait is 30
  minutes, and it ends early when that player's newer profession list adds the
  profession.
- **A cooldown scanned in the same frame it started** was read as not running
  until the next scan, because its start time equalled the clock. Location:
  `Scanner.lua` (`GetCooldownLeft`).
- **Purge guild data now also forgets old scan times and pending pulls**, so
  crafters fetched again after a purge are not refused as having dropped the
  profession. Location: `GUI/Settings.lua`.

### Improvements

- **The greyed-out "Show Ultimate Guild Roster nicknames" option now says why**
  (Discord report, 2026-12-15). `UGR.API` first ships in the Ultimate Guild
  Roster release after 0.28.0, so v1.17.0 greyed the box out for everyone with
  no explanation. A line under it now says whether Ultimate Guild Roster is not
  loaded or needs an update, and goes away once nicknames are shared. Location:
  `GUI/Settings.lua` (`ugrNicknamesWhyOff`), `Locale/enUS.lua`; specs in
  `Tests/settings_spec.lua`.

---

## [v1.17.0] (2026-12-15) - Ultimate Guild Roster nicknames, login cleanup no longer runs too long

### New Features

- **Show Ultimate Guild Roster nicknames** (Discord request, 2026-12-14). A new
  setting, off by default, draws guild members as "Nickname (Character)" in the
  Professions crafter list, the Cooldowns and Guild tabs, and item tooltips. A
  nickname that only repeats the character's full, first or last name is not
  shown. It reads Ultimate Guild Roster's public `UGR.API` (VERSION 1) and is
  greyed out when that is missing; the views repaint when a nickname changes.
  Location: `TOGProfessionMaster.lua` (`CharDisplayName`, `WatchUGRNicknames`),
  `GUI/Settings.lua`, `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`,
  `GUI/GuildTab.lua`, `Tooltip.lua`; specs in `Tests/ugrnicknames_spec.lua`.

### Bug Fixes

- **"script ran too long" about a minute after login in a guild with many
  departed members** (Discord #lib-deltasync, 2026-12-15; traced by the
  DeltaSync session, inbox 324012d5). `RunPendingPurge` dropped four leaf
  hashes per purged character through `DropOrphanLeaf`, and each drop
  recomposed a whole-guild roll-up in both hash revisions. It also walked every
  recipe and every alt list once per character. The sweep now decides who is
  gone first, strips recipes and alt lists in one pass, and drops the hashes
  through the new `HashManager:DropCharacterLeaves`, which refreshes each
  roll-up once. An aborted sweep kept its flags, so the next login finishes it.
  The alt-list pass now walks `altClaims` as well as `altGroups`, so a claim
  whose listed members all leave together is stripped too. "Purge my data"
  uses the same function. Location: `TOGProfessionMaster.lua`,
  `Modules/HashManager.lua`, `GUI/Settings.lua`.
- **The first-load hash rebuild had the same cost**: every missing leaf it
  minted refreshed a roll-up that the end of the rebuild recomputes anyway. It
  now refreshes each one once. Location: `Modules/HashManager.lua`
  (`RebuildOnFirstLoad`).
- **The Ultimate Guild Roster Helper import had it too**, refreshing two
  roll-ups per imported member. It now refreshes each one once. Location:
  `Modules/ExternalSources.lua`, `Modules/HashManager.lua`
  (`InvalidateMembersSkills`).
- **"Purge guild data" kept the recipe hashes of the data it deleted**, so UPM
  went on advertising recipes it no longer held. It now clears the hashes with
  the data. Location: `GUI/Settings.lua`.
- **The purge specs never ran with DeltaSync attached**, so the hash path that
  raised was untested. `Tests/purge_spec.lua` now sets `Scanner.DS` and counts
  roll-up hashes for 40 purged characters (8; the old loop made 320).

---

## [v1.16.2] (2026-12-13) - Recipe search ignores other addons' tooltip lines, secure Crafting tab open on WoW Forever

### Bug Fixes

- **Searching a character's name on the Professions tab listed recipes that
  character has nothing to do with** (Discord report, 2026-12-12: "vishi" on WoW
  Forever listed the Azure Gustwoven set, whose only crafter is someone else).
  Each recipe's search text includes its crafted item's tooltip, and that was
  read from a hidden `GameTooltipTemplate` frame. On clients with
  `TooltipDataProcessor`, every addon's item post-call writes onto every item
  tooltip, ours included, so bag-count and collection lines (which carry
  character names) became searchable. Where the client has
  `C_TooltipInfo.GetItemByID` (WoW Forever, TooltipInfoDocumentation.lua in the
  forever tree) the text now comes from that call's `lines[].leftText`, which
  is the client's own data before any addon adds to the frame. Classic Era's
  `C_TooltipInfo` has no functions, so it keeps the scraper; whether an addon
  can write into that frame there is not verified. Which addon added the name
  on the reporter's client is not known. Specs in
  `Tests/tooltipsearch_spec.lua`. Location: `TOGProfessionMaster.lua`
  (`GetItemTooltipSearchText`), `.luacheckrc`.
- **Your own character's name now finds your own recipes.** Your crafts are
  shown as "You", and only that word went into the search text, so searching
  your name never matched them. The "You" crafter entry now also carries the
  character's name for search; the row still shows "You". Location:
  `GUI/BrowserTab.lua` (`buildCrafterList`), spec in
  `Tests/browserlist_spec.lua`.
- **`Tests/browserlist_spec.lua` failed when run on its own** (`attempt to
  index field 'GUI'` at file scope): it never loaded `GUI/SharedWidgets.lua`
  and only passed in the full suite because an earlier file had. It now loads
  it itself.

### Improvements

- **WoW Forever: clicking the Crafting tab now opens the profession through
  the game's own secure spell cast** instead of `C_TradeSkillUI.OpenTradeSkill`
  from addon code, which the client refused on some clicks with an
  `UNKNOWN()` ADDON_ACTION_BLOCKED (operator's proposal, 2026-12-13: "can't me
  clicking on UPM or on the Crafting tab be the hardware event you would need
  for a button?"). An invisible secure button, built by LibAceGUIWidgets'
  `CreateSecureOverlayButton` (so it sits on a UIParent holder, never parented
  or anchored to the pooled TabGroup, and its state driver hides it for all of
  combat), lies over the Crafting tab while another tab is shown. Its PreClick
  sets `type=spell` / `spell=<castName>` only out of combat, with no profession
  open and no pending jump (the same gate as `OpenBeforeDraw`, now shared as
  `CraftingTab:TabOpenEntry`), and claims the show before the cast; its
  PostClick clears the attributes, logs the attempt as `tab-secure` for
  `/upm opendebug`, and selects the tab with `OpenBeforeDraw` skipped. It is
  registered for the release only (`clicks = "up"`, `useOnKeyDown` false), so
  the ActionButtonUseKeyDown CVar does not change which half casts. No visible
  button: alpha 0, the tab's highlight is lit while the pointer is over it.
  Differs from the todo's design in two places: the claim is made in PreClick,
  before the cast, as `ClaimNextShow` requires; and there is no
  `AttachRawFrames`, because the button is never parented to the TabGroup and
  the library detaches it on the TabGroup's release (a raw Hide of a secure
  frame on a combat close is the v1.16.1 bug). With LibAceGUIWidgets MINOR 60
  (requested on thread 4c30f266) it passes the library's `invisible` and `fit`
  options, so the library draws nothing and keeps the button on the tab's
  whole rect; against an older library UPM sets alpha 0 and sizes the button
  itself (`CraftingTab:LibraryFitsOverlay`). Not verified in game: that an
  alpha-0 secure button takes the click, and whether the profession window's
  tab-cast cascade still leaves another profession open after a secure cast
  (the old path re-asked `OpenTradeSkill`; this one does not). Location:
  `GUI/CraftingTab.lua`, `GUI/MainWindow.lua`; specs in
  `Tests/craftingtab_draw_spec.lua`.
- **Test harness pin moved `baca63c` -> `ca7401b`** (WoWAPITesting thread
  056b1734): a frame anchored on two opposite sides now reports its anchored
  size over an earlier `SetSize`, as the client does, so the
  `SetSize(nil, nil)` reset the overlay spec carried for the old rule is gone.
  The move spans 125 harness commits; their Adoption entries ask consumers to
  delete stand-ins UPM never had.

---

## [v1.16.1] (2026-12-12) - Quieter guild sync, no blocked-action error closing UPM in combat

### Bug Fixes

- **Closing UPM in combat on WoW Forever raised ADDON_ACTION_BLOCKED on
  `ProfessionsFrame:EnableMouse()`** (BugSack and taint.log, 2026-12-11, a
  Hardcore death whose `CloseAllWindows` closed our window mid-combat). Taint
  log: "An action was blocked in combat because of taint from
  TOGProfessionMaster", 30 lines, all `EnableMouse` / `EnableMouseWheel` on
  ProfessionsFrame and its children from `restoreMouse`. Uncloaking put the
  hidden profession window's mouse input back immediately, and ProfessionsFrame
  is protected in combat. Now the uncloak restores alpha at once and, in
  combat, defers the mouse restore and the K-binding clear to
  `PLAYER_REGEN_ENABLED` (`Engine:_DeferUntilCombatEnds` /
  `_RestoreAfterCombat`). The cloak no longer runs in combat (it could not mute
  the mouse there), and `OnMainWindowClosed` skips `HideUIPanel` in combat.
  This is NOT the `UNKNOWN()` block on `OpenTradeSkill`, which is still open
  and waiting on a taint log of it. Specs in `Tests/craftsuppress_spec.lua`.
  Location: `Modules/Crafting/CraftingEngine.lua`.
- **Guild sync kept re-sending the same alt-group leaf every few seconds**
  (operator's comm monitor, 2026-12-11: `togpmv-d` 739 sent / 3243 received in
  7 minutes, ~1 MB; WoW Forever SavedVariables sync log: `accountchars:Sienara
  Drakos` arriving over and over as `[no-op]`, `guild:accountchars (1 differ)`
  on every subhash round). The subhashes diff fetched an `accountchars:` leaf on
  ANY hash difference, but the receive side only takes a strictly newer one, so
  a peer holding an equal or older copy was asked again, dropped again, and the
  roll-up never agreed. Cooldowns and professions already had the strict-newer
  gate at request time; alt groups now do too. The receive gate also compared
  only the revision-1 hash while the diff compares revision 2 where both have
  it, so a newer group that matched on revision 1 and differed on revision 2 was
  fetched but never taken; it now uses the same `hashesDiffer`, and so do the
  cooldown and professions receive gates, which had the same revision-1-only
  comparison. Specs in `Tests/scanner_sync_spec.lua`. Location: `Scanner.lua`
  (`OnGuildDataReceived`).
- **`guild:skills` is no longer advertised in the L0 sync broadcast.** Once a
  client holds an owner's professions snapshot, the subhashes diff never fetches
  that owner's `skills:` leaf, so `guild:skills` could differ between two
  clients for good. Every L0 round then had a peer broadcast its whole 35 KB
  skills subhash list to the guild, arriving "0 differ" (same sync log). The
  professions snapshot carries the same data. DeltaSync offers a key only when
  both sides list it (`P2PSession.lua` `OnHashListReceived`), so a client on
  this build neither offers nor is offered it. Clients on older builds still
  exchange it among themselves. The roll-up is still kept and still answered
  when a peer asks for its subhashes. Location: `Modules/HashManager.lua`
  (`GetL0BroadcastMap`), spec in `Tests/hash_spec.lua`.
- **The banker-picker spec failed against the current LibAceGUIWidgets**: its
  menu fill reads `GameTooltip:IsOwned`, and `compat_spec.lua` nils
  `GameTooltip` before every test. The spec now gives that test a tooltip, as
  the client always has one. Location: `Tests/compat_spec.lua`.

---

## [v1.16.0] (2026-12-07) - Talent group number for Ultimate Guild Roster, WoW Forever Crafting tab open

### New Features

- **`TOGPM.API.GetSpec` returns `activeGroup`, the talent group (1 or 2) the
  active spec is in** (Ultimate Guild Roster, inbox thread 35d27db6, so its
  "Spec 1" is the first talent group rather than whichever spec is active).
  The scan records the group number `GetActiveSpecGroup` reports as `g` beside
  the spec, it rides the owner-minted `professions:<charKey>` snapshot inside
  `t`, and receivers adopt it. `TOGPM.API.MINOR` is new and reads 2. nil on
  Retail (one spec, no groups), on a client that does not answer 1 or 2, when
  nothing is spent, and for a character last scanned on an older UPM. A relay
  on an older build re-serves `t` without `g`; the receiver keeps the group it
  holds while both spec names are unchanged. Not verified in game on any
  client. Specs in `Tests/talents_api_spec.lua`. Location: `Compat.lua`
  (`ReadPlayerTalentSpec`), `Scanner.lua`, `Modules/HashManager.lua`,
  `Modules/API.lua`.

### Bug Fixes

- **WoW Forever: the Crafting tab's automatic profession open is made before
  the tab is redrawn** (`ADDON_ACTION_BLOCKED` "UNKNOWN()", still not
  explained). The saved open log from the operator's game on 2026-12-05 shows
  2 of 4 opens made from the tab's Draw, after the old tab was released and
  the new one built, were blocked, while 0 of 4 dropdown opens, made straight
  from a click, were, two of them from the same cold state (nothing open,
  window hidden). The tab click now opens the profession first, in
  `OnGroupSelected` before `ReleaseChildren`, and Draw only shows the result.
  That the redraw is the cause is not proven; these attempts are logged as
  `tab-early` so the next blocks can confirm or rule it out. Classic clients
  are unchanged. Specs in `Tests/craftingtab_draw_spec.lua`. Location:
  `GUI/CraftingTab.lua` (`OpenBeforeDraw`), `GUI/MainWindow.lua`.

---

## [v1.15.0] (2026-12-05) - List scroll speed, Craft All down the whole queue, trainer skill levels, Vendor only filter error

### New Features

- **List scroll speed setting** (operator, 2026-12-05: "can we have a setting
  to increase the scroll speed on the crafting tab? it should be a tool in the
  LibAceGuiWidgets library that we adopt"). Settings has a "List scroll speed"
  slider, 1-10 rows per mouse-wheel notch, applied live to every scrolling list
  in the window (Crafting, the queue, Professions, Missing Recipes, Cooldowns,
  Profit Planner). It uses LibAceGUIWidgets' per-list `wheelRows` /
  `SetWheelRows` (MINOR 55, requested on thread 1cab44d0; the library declined
  a library-wide default because its config is shared with every other addon's
  lists). An older LibAceGUIWidgets scrolls one row as before. Specs in
  `Tests/gui_pool_spec.lua`, including one against the real RowList. Location:
  `GUI/SharedWidgets.lua` (`addon.GUI.WheelRows`, `ScrollSpeed`,
  `ApplyScrollSpeed`, `ParkList`), `GUI/CraftingTab.lua` (queue list),
  `GUI/Settings.lua`, `Locale/enUS.lua`.

### Bug Fixes

- **The Missing Recipes tab raised "attempt to index a boolean value"**
  (`MissingRecipesTab.lua:1552`, operator's BugSack 2026-12-05) when it
  checked a recipe with no known source for a vendor. The source cache stored
  `false` for "no sources", so every read after the first handed callers a
  boolean instead of nil, and `SoldByVendor` indexed it. The cache now
  remembers those recipes in a separate set and only ever answers a table or
  nil; `SoldByVendor` also checks for a table. Spec in
  `Tests/sourcedb_spec.lua`. Location: `Data/SourceDB.lua`,
  `GUI/MissingRecipesTab.lua`.
- **Craft All made only the first recipe in the queue** (operator,
  2026-12-05, thread fc36c079: "if i have 3 things queued up, it only does
  the first one"). The run ended after the first batch, so Craft All did
  exactly what Craft Next does. The game still needs a click to start each
  recipe (`DoTradeSkill` outside a click was blocked in v1.1.1), so the run
  now stays open between batches: the button turns into "Continue (N left)"
  and each click makes the next recipe, until nothing in the queue is
  craftable. An interrupted craft or Clear All ends the run. The tooltip and
  the chat prompt say so. Specs in `Tests/craftqueue_spec.lua` (three queued
  recipes, three clicks, queue empty) and `Tests/craftingtab_draw_spec.lua`
  (the label). Location: `Modules/Crafting/CraftQueue.lua`
  (`IsCraftAllWaiting`), `GUI/CraftingTab.lua`, `Locale/enUS.lua`
  (`CraftCraftAllContinue`).
- **WoW Forever: the skill column showed "?" for trainer-taught recipes**
  (operator, 2026-12-05: Dusky Bracers, Green Leather Bracers, Guardian
  Gloves). ProfessionDB's Forever tables carry no learn level for them
  (difficulty starts at the placeholder 1, no `requiredSkill`), because
  Forever's game files do not have it; Vanilla's value cannot stand in, since
  Forever's tiers differ, and the client's recipe info has only the grey
  level. A trainer window does say what each recipe needs, so UPM now reads it
  (`GetTrainerServiceSkillReq`) on `TRAINER_SHOW` / `TRAINER_UPDATE`, matches
  each service to its recipe by the client's spell name within the trainer's
  profession (a name two recipes share is skipped), and keeps it account-wide
  in `TOGPM_Settings.global.trainerSkill`. The "?" is replaced with that
  number. Recipes the character already knows are listed only under the
  trainer's "Used" filter, so tick it once at the trainer to fill those in.
  Specs in `Tests/skilltiers_spec.lua`. Location: `Scanner.lua`
  (`CaptureTrainerSkills`, `addon.TrainerSkill`),
  `Modules/Crafting/CraftingEngine.lua` (`FormatSkillTiers`),
  `TOGProfessionMaster.lua`.

### Improvements

- **WoW Forever: profession-open attempts are saved to SavedVariables**
  (`TOGPM_Settings.global.openLog`, last 20, with the result and any block
  written onto each), so the attempts around an `ADDON_ACTION_BLOCKED` can be
  read from disk after a `/reload` instead of asking for `/togpm opendebug`.
  Each attempt also records seconds since the addon loaded (`load+Ns` in
  `/togpm opendebug`). In game on 2026-12-05 one blocked and three working
  first tab opens matched on every recorded field, including a click 13 s
  after a reload, so the block's cause is still not known. Location:
  `Modules/Crafting/CraftingEngine.lua` (`_LogOpenAttempt`,
  `_FormatOpenAttempt`).

---

## [v1.14.0] (2026-12-03) - From the Guild tab to a character's recipes

### New Features

- **Click a character on the Guild tab to see their recipes.** Each character
  line under a profession now opens the Professions tab filtered to that
  character in that profession (operator, 2026-12-03: "when i click on one of
  the lines here, it should take me to the professions tab with it filtered
  for that person/profession"). The search box shows their name, but the list
  keeps the recipes that exact character crafts, read from the guild data by
  character key: a namesake (Bob and Bobby) is not kept, and your own
  characters, which the list names "You", are found. A gathering profession
  the dropdown does not offer shows all of their recipes. The view switches
  to Guild and the skill-tier filter is cleared for the session (the saved
  choice is untouched) so nothing hides them; typing anything else in the
  search box returns to a normal search. The row has a hover tip. Seen working
  in game. Location: `GUI/GuildTab.lua` (`OpenInProfessions`, member rows
  carry `charKey`), `GUI/BrowserTab.lua` (`FocusCrafter`, `FocusedCrafter`,
  `FilterByCrafter`), `Locale/enUS.lua`.
- **`TOGPM.API.ShowMember(charKey, anchor)`** for other addons (Ultimate Guild
  Roster's member details, inbox 7ea82459). Opens UPM's window on the Guild
  tab focused on that one character: the search shows their name and matches
  the exact key, and any skill range is cleared. With `anchor`, the window's
  top-left is placed once at the anchor's top-right, converted through both
  frames' scales and pinned to that screen point, not saved and not anchored
  to the caller's frame. Returns `true`, or `false` with `"no_record"` (no
  professions held for the key, or a bad key; never errors) or `"no_ui"` (the
  window did not open). An addition, so API `VERSION` stays 1. Location:
  `Modules/API.lua`, `GUI/MainWindow.lua` (`DockBeside`),
  `GUI/GuildTab.lua` (`FocusMember`).

### Improvements

- **Specs** for both: `ShowMember`'s return codes, docking and an
  already-open window, `FocusMember`'s exact match and cleared range, and the
  member-row click (tab, profession, guild view, tiers cleared, exact-crafter
  filter, namesake excluded, focus dropped on a new search). Location:
  `Tests/mainwindow_spec.lua`, `Tests/guildtab_spec.lua`.

---

## [v1.13.0] (2026-12-02) - Guild recipes from Ultimate Guild Roster Helper

### New Features

- **Guildmates' recipes from Ultimate Guild Roster Helper, shared with the
  whole guild.** On WoW Forever the Ultimate Guild Roster Helper App downloads
  every guild member's professions and known recipes from Blizzard's armory,
  and its addon serves them in game through `UGRHelper.API`. UPM now reads
  that, so a member who never ran UPM still shows as a crafter (operator,
  2026-12-01: "it should build in the framework to be able to pull it in as a
  data source"). Only one guild member needs the Helper: what they import
  rides UPM's normal guild sync to everyone running UPM, and needs no new
  version on their side (operator: "in a guild, there may only be ONE person
  that imports the data. we need to be able to share it with everyone in the
  guild using UPM"). Each member is written exactly as their own client's
  scans would write them: the armory's profession list becomes their
  authoritative profession snapshot (`professions:<member>` leaf, stamped with
  the App's fetch time) and each profession's recipes go through
  `Scanner:MergeRecipesIntoGdb`. UPM reads only each row's `spells` (spell
  ids the App writes from app 0.1.3); the armory's own `recipes` ids are not
  spell ids and are ignored, so there is no id translation. Runs on
  LibGuildRoster's `OnRosterReady`. Seen working in game on the operator's
  client: Anti-Venom listed 70 crafters. Location:
  `Modules/ExternalSources.lua`, `TOGProfessionMaster.lua`, every `.toc`.

### Improvements

- **A changed profession is caught on import.** A profession missing from a
  member's armory list is dropped from their snapshot and its recipes are
  pruned, here and on every guildmate through the existing dropped-profession
  path (operator: "when someone's tradeskills change, they can only ever have
  2. we should be able to detect this on the import"). The newest snapshot
  wins, whether it came from the member's own UPM or an import, so the same
  data is not rewritten on every login. An empty profession list writes
  nothing, so missing data never wipes a member. Known gap: a single recipe
  removed from a profession the member keeps stays in guildmates' data until
  that member runs UPM, because synced crafter data only adds. Location:
  `Modules/ExternalSources.lua`.
- **Specs** for the import: home-guild crafters with rank and fetch time,
  `spells` read and `recipes` ignored, no write without a fetch time or with
  an empty profession list, the newest snapshot winning either way, no
  rewrite of the same fetch, a dropped profession pruned with its snapshot
  minted, and a guildmate without the Helper storing the data from the
  importer's sync payload. Location: `Tests/externalsources_spec.lua`.

---

## [v1.12.0] (2026-11-30) - Where and Guide for trainer-taught recipes

### New Features

- **[Where] and [Guide] on trainer-only recipes.** The Missing Recipes tab
  showed "Trainer" for recipes with no pattern (e.g. Nightscape Pants and
  Boots) but no way to find one (operator, WoW Forever, 2026-11-30: "why does
  it not say where? or have a guide to one of the vendors, or all of them?").
  Both buttons were built only on the recipe scroll's item id, and a
  trainer-taught recipe has none. They now take ProfessionDB's trainer npc ids
  and ask LibItemDB (ItemDB v1.14.0, MINOR 51, `BuildNpcWhereRows` /
  `OpenNpcWhereWindow`, feature-detected) for their spawns: [Where] lists every trainer for the
  recipe, filtered by the window's own-faction toggle, and [Guide] hands
  Questbook the one on the current map, else the first placed. A recipe with
  a scroll keeps the scroll's places. The guide message for a trainer drops
  the "stops when the scroll is in your bags" promise, since there is no
  scroll. ProfessionDB lists at most 12 trainers per recipe. Location:
  `GUI/MissingRecipesTab.lua`, `Locale/enUS.lua`.

### Improvements

- **Specs** for the trainer path: offered only when LibItemDB places a
  trainer, absent on an older LibItemDB, the faction filter, the window's
  npc list and title, scroll places winning over trainers, and a guide that
  does not wait for a scroll. `Tests/missingrecipes_spec.lua` now loads
  `Modules/Price.lua` itself: its four On AH specs failed in a single-file run
  because only an earlier spec in the whole-suite run had loaded it. Location:
  `Tests/missingrecipes_spec.lua`.
- **`/togpm opendebug` records the player's state on each WoW Forever
  profession open**: mounted, casting, channelling, on a taxi, and the cloak
  flag. Every blocked and every working open so far logged the same fields, so
  whatever makes the client refuse `C_TradeSkillUI.OpenTradeSkill` is not
  among them; these are the next candidates. The comments that called the
  `ProfessionsFrame_LoadUI` pre-load the fix for that block are corrected: the
  blocks kept coming with the window already loaded (in game 2026-11-21 and
  2026-11-22). Location: `Modules/Crafting/CraftingEngine.lua`,
  `Tests/craftsuppress_spec.lua`.

---

## [v1.11.3] (2026-11-21) - WoW Forever: a blocked Crafting tab says what to do

### Bug Fixes

- **A blocked profession open on WoW Forever left the Crafting tab blank.**
  The client still sometimes refuses `C_TradeSkillUI.OpenTradeSkill` from the
  tab click (`ADDON_ACTION_BLOCKED` "UNKNOWN()", operator's BugSack and taint
  log 2026-11-21: the block is on the call itself, and it happens even on the
  first open after a login). My v1.11.2 note that a first click after a
  `/reload` is safe was wrong. The cause is still not known; another WoW
  Forever addon found the same call blocked from addon code
  (cjber/commissions-forever#194). The tab now says "The game blocked opening
  X this time. Pick it from the menu above, or open it from your spellbook."
  instead of the plain "Open X to view" prompt. `Engine:OpenProfession` returns
  `false, "blocked"` when the block watcher saw a block, and counts a blocked
  call as failed even when it returned `true` -- in game it did exactly that
  (`-> true BLOCKED(BLOCKED)`). Location: `Modules/Crafting/CraftingEngine.lua`,
  `GUI/CraftingTab.lua`, `Locale/enUS.lua` (`CraftOpenBlocked`).
- **One click raised the block error twice.** After the first call, the engine
  asked again when Blizzard's window had just been shown and the wrong
  profession came up; when the first call was blocked, that retry only added a
  second error. It no longer asks again after a block (one BugSack entry per
  click since, in game 2026-11-21). Location:
  `Modules/Crafting/CraftingEngine.lua`.

### Improvements

- **Specs** for the blocked open: no retry after a block, the `"blocked"`
  reason, a blocked call that returned `true`, and no reason when nothing
  opened without a block. Location: `Tests/craftsuppress_spec.lua`.
- **`Locale/enUS.lua`**: two locale lines that had been written on one line
  are split back onto their own lines.

---

## [v1.11.2] (2026-11-20) - WoW Forever: Crafting tab profession open

### Bug Fixes

- **Clicking the Crafting tab on WoW Forever still raised
  `ADDON_ACTION_BLOCKED` ("UNKNOWN()")** (operator's BugSack, 2026-11-13 to
  2026-11-19, 2x per click from both `OpenTradeSkill` calls). My v1.11.0 fix
  blamed combat and added an `InCombatLockdown()` gate; that was the wrong
  cause -- these blocks came from ordinary tab clicks with the gate already in
  place. Blizzard's own caller loads the profession window
  (`ProfessionsFrame_LoadUI`) BEFORE `OpenTradeSkill`
  (`Blizzard_FrameXMLUtil/ProfessionsUtil.lua:84`, forever tree) and ours did
  not, so a first open loaded Blizzard_Professions inside the call. The engine
  now loads it first, in Blizzard's order. This is Peer Review's H4 from
  2026-09-29; the operator's first tab click after a `/reload` raised no
  error with it in place (in game, 2026-11-20). The block watcher also dropped
  every block not named `OpenTradeSkill`/`CastSpell`, so this one never reached
  `/upm opendebug`; while an open is in flight it now records a block under any
  name. Specs in `Tests/craftsuppress_spec.lua`. Location:
  `Modules/Crafting/CraftingEngine.lua`.

---

## [v1.11.1] (2026-11-18) - WoW Forever's new recipes on the Professions tab, shift-click links in the Crafting tab, a full-size minimap icon

### Bug Fixes

- **WoW Forever's own recipes were missing from the Professions and Missing
  Recipes tabs.** Reported in game: Brawler's Leather Gloves showed in the
  Crafting tab but not on the Professions tab. WoW Forever reports Interface
  16001, so `addon.isVanilla` is true there, and the recipe gate treated it as
  Classic Era -- whose "Season of Discovery" rule hides every recipe id at or
  above 200000. Every recipe Forever added (Brawler's is 1255130) has an id far
  above that, so all of them were dropped, along with the other Era-only
  heuristics about the 1.15 client's shared spell tables. The gate now excludes
  WoW Forever from "Era" (`addon.IsForeverClient`, ProfessionDB's own
  detection, now public); Forever's data is built from its own client tables,
  so those heuristics never applied to it. Specs: the "WoW Forever" block in
  `Tests/recipegate_spec.lua`. Location: `Modules/RecipeGate.lua`,
  `TOGProfessionMaster.lua`.
- **Shift-click did nothing on the Crafting tab's reagents or recipe name.**
  The detail panel's reagent list had a hover tooltip but no click handler,
  and the recipe name had none either. Both now go through
  `addon.ItemLink.Click`, the same as the Browser tab: a modified left click
  links the item in chat (or opens the dressing room, depending on your key
  bindings). Specs in `Tests/craftingtab_controls_spec.lua`. Location:
  `GUI/CraftingTab.lua`.
- **The minimap icon was cut flat, then tiny, in Ultimate Tools' square
  button bag.** The crop had been tuned by eye for the round minimap slot,
  where LibDBIcon's ring hides the rim, and cut about 1 px off the right of
  the coin and 2 px off the bottom. Then the bag stopped honouring addon
  crops and draws each icon file whole (TOGTools `BagIconCoord`), and the UPM
  art had its coin in only 44x46 px of the 64x64 file where UGR's and UTr's
  fill 56x58 -- so UPM drew noticeably smaller than its siblings. The art
  (`icons/UPM_MMB_Icon.tga`) is rescaled so the coin fills the same box as
  theirs (x 4..59, y 2..58), and `iconCoords` is re-measured to the 58 px
  square on it for the round minimap. Specs in `Tests/minimap_spec.lua` read
  the TGA and check the crop against it; `Tests/tga_bounds.lua` prints the
  coin box of UPM's art beside its siblings'. Location: `GUI/MinimapButton.lua`,
  `icons/UPM_MMB_Icon.tga`.

---

## [v1.11.0] (2026-11-15) - Talent specs for every guildmate, WoW Forever camp recipes and Merchant's Favor vendors, a Shopping List button

### New Features

- **Talent specs are recorded and synced for every guildmate.** Each
  character's own client reads its talent spec at login and whenever talents
  change -- the main spec and, where the client has dual spec, the off spec --
  and it reaches the guild with the rest of that character's data. Three client
  families, call shapes read from each flavour's Blizzard UI source (not yet
  verified in game on any): talent tabs on Era / TBC Anniversary (the tab with
  the most points, through `C_SpecializationInfo.GetSpecializationInfo` with the
  talent group), specializations on MoP / Retail
  (`C_SpecializationInfo.GetSpecialization`; Retail reports one spec), trait
  trees on WoW Forever (the tree group with the most points spent, through
  `C_Traits`). Stored at `gdb.talents[charKey] = { a, ai, o, oi }` and shipped as
  the `t` key of the owner-minted `professions:<charKey>` snapshot, so a spec
  change re-mints and propagates like a skill-up. Every reader before v1.11.0
  walks that snapshot through `tonumber(key)` and skips `t`, and a character
  with no spec recorded mints exactly the hash it did before. The owner
  re-mints only when it already holds an authoritative profession snapshot,
  with a strictly newer timestamp. KNOWN COST: a relay on an older build
  rebuilds the snapshot without `t` under the owner's token, so a receiver
  keeps the spec it already holds (never erases it) and can be one change
  behind until the owner's next re-mint. A character whose professions have
  never had a reliable read (for example none at all on Era) does not ship its
  spec. Location: `Compat.lua` (ReadPlayerTalentSpec), `Scanner.lua`
  (ScanTalentSpec, the talent events, the professions receive),
  `Modules/HashManager.lua`. Spec: `Tests/talents_api_spec.lua`.
- **Public read API, `TOGPM.API` version 1**, for other addons (asked for by
  Ultimate Guild Roster for its guild notes, so it stops reading
  `TOGPM_GuildDB`): `GetCharacterKey`, `GetCharacters`, `HasData`,
  `GetProfessions(charKey)` (`{ profId, name, skillRank, skillMax, isPrimary }`,
  primaries first), `GetSpec(charKey)` (`{ active, activeId, other, otherId }`)
  and a `CharacterChanged(charKey)` callback that names the CHARACTER whose
  professions or spec changed, from their own scan or from guild sync --
  `GUILD_DATA_UPDATED` names the sender. Every result is a fresh copy. New file
  in all seven TOCs. `Scanner.ProfessionName` gives the client's own profession
  name, else the English one. Location: `Modules/API.lua`, `Scanner.lua`,
  every `.toc`.
- **WoW Forever camp objects: Herbalism, Skinning and Fishing are recipe
  professions there.** Forever's camp system gives each of them craftable
  objects (Greenhouse / Incense Candle / Seed Hybridizer, Camp Chair / Field
  Guide / Trapper's Workbench, Fish Bowl / Fishing Hut / Fishing Rack), which
  ProfessionDB reads from Forever's SkillLineAbility (Herbalism and Skinning
  from ProfessionDB v1.10.0). New `addon.IsRecipeProfession(profId)`: every
  crafting profession, plus those three on Forever only (ProfessionDB's
  `IsGameVersion("Forever")`). The Browse dropdown and the guild-sync
  placeholder padding (so a Forever player pulls a guildmate's camp recipes)
  use it. `CRAFTING_PROFS` is unchanged, because it also shapes the gathering
  `skills:` sync leaf, which stays frozen. Missing Recipes already followed
  ProfessionDB's data and needed no change. The Crafting tab's profession list
  does NOT take them: whether Forever opens a recipe window for these lines
  through `OpenTradeSkill` is not verified in game. Location: `TOGProfessionMaster.lua`,
  `GUI/BrowserTab.lua`, `Modules/HashManager.lua`,
  `Modules/Crafting/CraftingEngine.lua`. Spec:
  `Tests/forevergathering_spec.lua`.
- **WoW Forever Merchant's Favor vendors in the recipe Sources.** ProfessionDB
  MINOR 14 ships the Azeroth Commerce Authority's recipe vendors with each
  recipe's price (a currency, item or copper cost) and the vendor's faction.
  The recipe-detail block now reads "Vendor: Nina Surefire (45 Merchant's
  Favor)" instead of the bare word, names the currency through
  `C_CurrencyInfo.GetCurrencyInfo` (ProfessionDB ships only its id), and leaves
  out a vendor of the other faction. A vendor with no cost, and every vendor on
  an older ProfessionDB, still reads "Vendor". Only the Alliance vendors are
  captured so far. Location: `GUI/SharedWidgets.lua` (FormatVendorCost,
  RecipeDetails). Spec: `Tests/vendorcost_spec.lua`.
- **[List] on Missing Recipes adds the recipe scroll to Personal Shopper's
  shopping list** (asked for by Personal Shopper, which dropped its own
  missing-recipe finder in favour of this tab). Shown only on a row with a
  scroll to buy, and only when Personal Shopper's `PersonalShopperAPI` is
  loaded -- read at click time, since Personal Shopper loads after this addon.
  Calls `AddToShoppingList(scrollItemId, 1, "<Profession> Recipes")` and prints
  whether it worked, with Personal Shopper's own reason on a refusal (Bind on
  Pickup, not yet cached). Location: `GUI/MissingRecipesTab.lua`,
  `Locale/enUS.lua`. Spec: `Tests/shoplist_spec.lua`.

### Bug Fixes

- **Clicking the Crafting tab during a fight raised 3x `ADDON_ACTION_BLOCKED`**
  (operator, in game 2026-11-15, in a dungeon). The tab's automatic
  profession open skipped combat only on `UnitAffectingCombat("player")`, but
  the client gates protected calls on combat lockdown, and the two can
  disagree; so `C_TradeSkillUI.OpenTradeSkill` ran under lockdown. The tab and
  `CraftingEngine:OpenProfession` now also check `InCombatLockdown()`.
  Location: `GUI/CraftingTab.lua`, `Modules/Crafting/CraftingEngine.lua`.
  Spec: `Tests/craftsuppress_spec.lua`.
- **The window forgot its size after a `/reload`** (operator, in game
  2026-11-13). Every tab shares one resizable size profile, which
  LibAceGUIWidgets' `SetWindowProfile` restores from
  `saved.profiles.browse` but writes only on a profile switch or on close, and
  a `/reload` with the window open never closes it. The window's
  `OnSizeChanged` script now writes that entry on every resize, but only with
  a LibAceGUIWidgets older than MINOR 52; MINOR 52 saves on every resize
  itself, through a watcher frame of its own over the window. Location:
  `GUI/MainWindow.lua`. Spec: `Tests/mainwindow_spec.lua`.
- **Most WoW Forever recipes showed "-" in the Skill column** (operator, in
  game 2026-11-13: Embossed Leather Boots, Handstitched Leather Belt and more).
  Forever's ProfessionDB data carries an orange tier of 1 with a borrowed
  `requiredSkill` for them, which is ProfessionDB's UNANCHORED case, and
  `FormatSkillTiers` hid all four numbers. The rule says only the orange tier
  is a placeholder; yellow, green and grey are the build's own thresholds. The
  column (and the recipe tooltip's block) now reads `? 80 95 110`, falling
  back to "-" only when every tier is a placeholder. Location:
  `Modules/Crafting/CraftingEngine.lua`. Specs: `Tests/skilltiers_spec.lua`,
  `Tests/borrowed_spec.lua`.
- **A skill-up did not show in the open window until it was reopened**
  (operator, in game 2026-11-13: the Crafting tab kept "Cooking (22/75)" while
  crafting to 37). Two causes. The Crafting and Missing Recipes tabs redrew
  only for `recipes` changes, not `skills`, though both show a rank (the
  profession dropdown; "Can learn now"). And a window scan usually records the
  new rank before `SKILL_LINES_CHANGED`'s profession scan runs, which then sees
  no change and announced nothing; the scan's caller refreshes only when the
  recipe SET changed. `MergeRecipesIntoGdb` now fires `GUILD_DATA_UPDATED` with
  `{ skills = true }` whenever the rank or cap it records changes, and both
  tabs redraw on `skills`. Location: `Scanner.lua`, `GUI/MainWindow.lua`.
  Specs: `Tests/callbackkeys_spec.lua`, `Tests/scanner_merge_spec.lua`.
- **Cooking (and any profession after an empty slot) was missing from the
  Crafting tab's profession dropdown** on clients with `GetProfessions` (WoW
  Forever, in game 2026-11-13; also TBC-era and later flavours). It returns
  fixed positional slots -- prof1, prof2, archaeology, fishing, cooking,
  first aid -- with nil for an empty one, and three sites walked it with
  `ipairs({ GetProfessions() })`, which stops at the first nil. A character
  with one primary profession therefore saw only that one; Cooking could only
  be opened through the game's own window. The same walk fed
  `ResolveProfessionId` (so the open Cooking window resolved through the
  fallback name map only) and `enumerateHeldProfessions`, which marks its read
  reliable -- and since the gap was the same on every read, the
  two-consecutive-reads guard dropped Cooking (and anything after the gap)
  from the character's profession registry. All three now
  use the new `addon.GetProfessionSlots()`, which walks every slot by count.
  Location: `Compat.lua`, `Modules/Crafting/CraftingEngine.lua`,
  `Scanner.lua`. Spec: `Tests/craftsuppress_spec.lua`.

---

## [v1.10.3] (2026-11-12) - WoW Forever: guild sync works, no combat error, no trainer spam

### Bug Fixes

- **WoW Forever: no guildmate's professions ever showed, on any client**
  (Discord 2026-11-08, with a status screenshot reading sends=24 rcvs=176, so
  data was flowing). Forever names are regionally unique "First Last" with no
  realm, and `UnitName`'s second return there is the SURNAME. The character
  key was `UnitName("player") .. "-" .. realm`, i.e. "First-Realm", while
  LibGuildRoster keys Forever members "First Last" and its `NormalizeName`
  cuts an incoming "First-Realm" down to "First". Every guildmate's data was
  filed under a key no roster entry matched and the roster gate hid it; the
  own-echo check never matched either. `GetCharacterKey()` now returns
  `LibGuildRoster:GetNormalizedPlayer()` when the library's `RegionalNames()`
  is on, so the key matches the roster and the wire; every other client keeps
  "Name-Realm". At login on Forever the old "First-Realm" own key leaves the
  account-character set and goes to the roster-gated pending purge, so it
  does not linger as a phantom alt. A Forever player re-records their recipes
  by opening each profession window once. Location: `TOGProfessionMaster.lua`
  (GetCharacterKey, OnPlayerEnteringWorld). Spec: new
  `Tests/forevernames_spec.lua`.
- **WoW Forever: a search or filter in the Professions window stripped
  recipes from your character.** Forever has no `GetAllRecipeIDs`, only the
  window's filtered list, and the scan treats its list as the whole
  profession, so a filtered window removed the character from every recipe
  it did not show and shared that shortened set as authoritative. The scan
  now skips while any filter is active (the same reads as Blizzard's
  `Professions.IsUsingDefaultFilters`) and re-scans on the next list update.
  Location: `Compat.lua` (ModernRecipeListFiltered,
  GetModernLearnedRecipeIDs). Spec: `Tests/scanner_scan_spec.lua`.
- **WoW Forever / Retail: "attempt to compare local 'start' (a secret number
  value)" from the cooldown scan** (Discord 2026-11-07). `C_Spell.GetSpellCooldown`
  is `SecretWhenCooldownsRestricted`, so in combat its fields are secret.
  `addon.Spell.GetCooldown` now answers nil values plus a fifth `true` for a
  secret read; the scan skips that pass instead of mistaking "unreadable" for
  "ready", and the transmute diagnostic says to try again out of combat.
  Location: `Compat.lua`, `Scanner.lua` (ScanCooldowns),
  `TOGProfessionMaster.lua` (DumpTransmuteDiag). Specs:
  `Tests/compat_spec.lua`, `Tests/scanner_cooldowns_spec.lua`.
- **"Trainer scan: 0 new, 4 updated" printed after every spell learned at a
  class trainer** (Discord 2026-11-07). The trainer scan ran at any trainer
  and re-fired on each `TRAINER_UPDATE`. It now runs only where
  `IsTradeskillTrainer()` is true, and its summary is debug output only.
  Location: `Scanner.lua` (OnTrainerShow). Spec: new
  `Tests/scanner_trainer_spec.lua`.
- **`/togpm status` said every online guildmate had "(no data)" and 0 stored
  members, on every client.** It counted `gdb.guildData`, which nothing
  writes. It now reads the profession registry (`gdb.skills`). Location:
  `Scanner.lua` (PrintStatus).

### Improvements

- **Missing Recipes is ready for ItemDB's WoW Forever vendor locations.** No
  code change was needed: the where-to-get rows, the Vendor only filter and
  [Guide] read the same rows on Forever as on Classic; two comments that said
  Forever has no places were corrected. Location: `GUI/MissingRecipesTab.lua`.

---

## [v1.10.2] (2026-11-05) - Retail: no more error when a system message arrives

### Bug Fixes

- **Retail: "attempt to index local 'message' (a secret string value, while
  execution tainted by 'TOGProfessionMaster')"** (Discord 2026-11-05). Retail
  sometimes hands addons a `CHAT_MSG_SYSTEM` payload as a secret value;
  `type()` still answers "string", so the learned-recipe handler's guard let
  it through and `message:match` raised. `OnLearnMessage` now returns early
  when `issecretvalue(message)` is true, read through `_G` because the global
  exists only on the live client (FrameScriptDocumentation.lua), so every
  Classic flavour skips the check. The "No player named X is currently
  playing" chat filter read the same payload with `message:find` and gets the
  same guard, plus a `type()` check where it only tested for nil. A recipe
  learned while the message is secret is still recorded by the trade-skill
  scan the next time that profession window opens. Location: `Scanner.lua`
  (OnLearnMessage, InstallChatFilter). Specs: `Tests/scanner_learn_spec.lua`,
  new `Tests/scanner_chatfilter_spec.lua` (the filter had no spec before).

### Improvements

- **README rebranded and reorganised** -- a "Works even better with" section
  near the top, Ultimate Bank and Ultimate Questbook integrations as their own
  sections, and the cooldown ready alerts and Missing Recipes' Can learn now
  filter, both shipped features, now described. Location: `README.md`.
- **Dev replication script reaches the new WoW Forever install** --
  `_forever_` added to the target list, and a target is picked when its
  version folder exists rather than its `Interface\AddOns`, so a fresh install
  without an AddOns folder is no longer skipped silently; `-DryRun` no longer
  creates folders. Dev-only, not shipped. Location:
  `wow-version-replication.ps1`.

---

## [v1.10.1] (2026-10-31) - Enchant button clickable again; Guide stops once the scroll is bought

### Bug Fixes

- **The Enchant button on the Crafting tab was dim and took no clicks, on
  every enchant** (Discord 2026-10-30, Classic Hardcore, with a screenshot of
  Agility 7 boots selected and materials for two). The secure button lives
  off the pooled window on a UIParent holder, and the AceGUI Frame is
  Toplevel, so a click on the window Raised it above the button. TOGPM's own
  placement code for that button (holder, strata and level sync, the OnUpdate
  watcher, the placement key, the regen re-sync) broke three times and is
  deleted. The button is now LibAceGUIWidgets'
  `W:CreateSecureOverlayButton` (MINOR 48, LibAceGUIWidgets v0.10.0, inbox
  contract 48ef6be4), which draws it in the strata above the panel, follows
  the panel, hides it for combat and detaches it when the window or tab is
  released. The draw re-attaches it with `SetPanel` after parking the
  session-lifetime detail panel, because the library now detaches on the
  innermost widget's release (a tab switch). Feature-detected: with a
  LibAceGUIWidgets older than MINOR 48 enchants use the plain button, which
  opens the game's Enchanting window. The reagent list and cost line now end
  at `W:ScaledSize(230)`, re-applied on `OnScaleChanged`, because the
  library's button grows with its size slider and would have run over the
  reagent list above a scale of about 1.06 (arithmetic, not seen in game).
  Location: `GUI/CraftingTab.lua` (EnsureCraftButton, AdoptCraftButton,
  HasSecureCraft, SyncCraftButton, ApplyControlsWidth, Draw). Spec:
  `Tests/craftingtab_draw_spec.lua`.
- **[Guide] on Missing Recipes kept guiding to the vendor after the scroll
  was bought** (Discord 2026-10-30: "will not quit after you talk to the
  vendor and buy"). Questbook never clears a place on arrival, so the guide
  is now ended by TOGPM: [Guide] records the scroll's bag count and watches
  `BAG_UPDATE_DELAYED`; when the count rises it stops the guide through
  `WhereStopTracking` and says so. If Questbook is no longer guiding, the
  watch just ends. KNOWN COST: Questbook has no public read of what it is
  guiding, so a track the player started in Questbook after our [Guide] is
  the one this stops. The start message now says the guide stops by itself.
  Location: `GUI/MissingRecipesTab.lua` (Guide, StopGuide,
  OnGuidedBagsChanged), `Locale/enUS.lua`. Spec:
  `Tests/missingrecipes_spec.lua`.

---

## [v1.10.0] (2026-10-26) - Missing Recipes shows Auction House prices and a Vendor only filter; German clients scan professions

### New Features

- **On AH column on Missing Recipes** (Discord 2026-10-24: a player ran an
  ItemDB scan, closed the AH and saw nothing for a listed Pattern: Red Linen
  Robe, because the [AH] button answers from the live AH session only). A
  sortable column shows each scroll's cheapest buyout at the last ItemDB
  scan, read through `Price.GetLastScanListing`, which answers from the live
  session while the AH is open and otherwise from ItemDB's public
  `GetScanRecord` (LibItemDB MINOR 47, inbox contract a583dabb). The row
  tooltip adds the listing count and the scan's age. A scroll the scan did
  not see sorts last in both directions. No read of ItemDB's private price
  store: with an ItemDB older than MINOR 47 the column is blank. Location:
  `GUI/MissingRecipesTab.lua` (AHPrice, BuildRowList, SortList,
  ShowRowTooltip), `Modules/Price.lua`, `Locale/enUS.lua`. Specs:
  `Tests/price_spec.lua`, `Tests/missingrecipes_spec.lua`.
- **Vendor only filter on Missing Recipes** (Discord 2026-10-24: "filter
  missing recipes to just the ones you can run around and buy from a vendor
  and if they are faction vendors, only show if you have the faction to get
  them"). Keeps a scroll when LibItemDB's places for the player's faction
  include a vendor; a scroll only the other faction's vendors sell is
  dropped; with no LibItemDB vendor at all, ProfessionDB's vendor source
  decides. With LibItemDB `GetRequiredReputation` (MINOR 47, inbox contract
  e1313d35), a scroll that needs reputation passes only once the
  character's standing (`C_Reputation.GetFactionDataByID` reaction, else
  `GetFactionInfoByID` standingID) reaches the requirement; a faction the
  character has never met counts as not reached. Location:
  `GUI/MissingRecipesTab.lua` (SoldByVendor, whereRowsFor, FillList,
  DrawScope). Spec: `Tests/missingrecipes_spec.lua`.

### Bug Fixes

- **German (and other non-English) Classic Era clients stored no recipes**
  (Discord 2026-10-24, deDE Era). Era has no `GetProfessions`, so the
  English name map was the only name-to-id path: `GetTradeSkillLine()`
  returned "Schneiderei", the scan bailed and stored nothing. Profession
  names now also resolve through the client's own
  `C_TradeSkillUI.GetTradeSkillDisplayName(skillLineID)`. Removing a dropped
  profession stays English-only, because nothing proves the character panel
  spells every skill line the same as the trade-skill window, and a miss
  there must not delete a profession. Not yet confirmed on a German client.
  Location: `Scanner.lua` (LocalizedProfessionId, ProfessionIdFromName).
  Spec: `Tests/scanner_scan_spec.lua`.

---

## [v1.9.0] (2026-10-24) - Share missing recipes between accounts

### New Features

- **Missing Recipes import and export** (asked for on Discord 2026-10-24 for
  a player with characters on several accounts who wants every character's
  missing recipe scrolls in one place to buy at any Auction House; operator:
  "it needs to be between accounts, so it needs to be exportable, like we did
  with the copy/paste for the shopping list, but we need it for the missing
  recipes"). A **Share List** button on the Missing Recipes tab (My Character
  view) opens a window holding every character this account knows as text:
  its own characters' missing scrolls, computed live with the toolbar at its
  defaults, plus any characters shared in earlier, so a list passes along a
  chain of accounts. Only scrolls travel; a trainer-only recipe is nothing to
  buy. Pasting a list there and pressing **Import** stores each character in
  it account-wide (`TOGPM_Settings` `global.missingShared`), replacing that
  character's earlier share, so a re-import after they learn a recipe drops
  it and importing twice changes nothing. This account's own characters in
  an import are ignored, because their list is live. Shared characters
  appear in the Character dropdown marked "(shared)", with a **Forget**
  button, and **All characters** lists every scroll any character needs, once
  each, with "for Name, Name" after it. The skill, spec, "Can learn now" and
  "Show All" filters do not apply to a shared character, since the other
  account already applied them and no skill is held for them here. The text
  is plain `UPMMR1:<Name-Realm>=<spell>,<spell>,...;...` with no Discord
  markup character; whitespace a chat client adds is ignored; names are
  checked (must hold a realm, at most 64 characters, no `|`) and capped at 50
  characters and 3000 recipes each; a recipe this game version does not have
  is skipped and counted in the window's status line. Kept separate from the
  Recipes-tab shopping list on purpose: that list holds recipes a character
  crafts, with reagents, and a scroll to buy has none. Location:
  `GUI/MissingRecipesTab.lua` (MakeEntry, ExportMissing, ImportMissing,
  ForgetShared, BuildFor, OpenShareDialog), `TOGProfessionMaster.lua`,
  `Locale/enUS.lua`. Spec: `Tests/missingshare_spec.lua`.

### Improvements

- **One share window for both lists.** The copy/paste window the shopping
  list's Share List opened is now `addon.GUI.ShareDialog`, used by the
  Recipes tab and Missing Recipes alike, so the two cannot drift apart.
  Location: `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`.

---

## [v1.8.0] (2026-10-21) - Share the shopping list between accounts and friends

### New Features

- **Shopping list import and export** (asked for on Discord 2026-10-21 by a
  player on three paid accounts who wants one list any of their characters
  can search the AH with). A **Share List** button on the Recipes toolbar
  opens a window holding the list as one block of text, selected and ready to
  copy. Pasting a shared list there and pressing **Import** adds it to the
  current character's list and never replaces it. Each entry remembers which
  other character wants how many: the shopping list shows "for Name" after
  the recipe and its tooltip lists everyone with their counts, so a pattern
  found on the AH can be mailed to the right character. A character's share
  is replaced on import, never added again, so importing the same list twice
  or your own list back changes nothing. Your own counts in an imported list
  are restored (raised to the imported count, never lowered), so a list
  exported, deleted and imported back on one character comes back whole;
  the first build dropped them, which the operator caught in game. A list
  passed through several accounts keeps crediting each item to the character
  who asked for it. Only
  the recipe ids and who wants how many travel (operator, 2026-10-21: "we
  don't need to import/export the recipies, just the items/count on the list.
  everything needed to repopulate it is in the addon"): the text is plain
  `UPMSL1:<recipe>:<Name-Realm>=<count>,...;...`, and the name, icon, crafted
  item and reagents are rebuilt from the addon's own recipe data with the same
  calls and client gate the recipe list uses. A recipe this game version does
  not have is skipped and counted in the window's status line. The text holds
  no Discord markup character, and line breaks a chat client adds are
  ignored. Character names and counts from an import are checked and clamped
  (1-999, at most 64 characters, no `|`), at most 500 entries. Location:
  `GUI/BrowserTab.lua` (ExportShoppingList, ImportShoppingList,
  ShoppingEntryFor, OpenShareDialog), `GUI/SharedWidgets.lua` (new
  `addon.GUI.ToolbarButton`), `Locale/enUS.lua`. Spec:
  `Tests/shoppingshare_spec.lua`.

---

## [v1.7.0] (2026-10-21) - Renamed to Ultimate Profession Master; supply mail sends from the Mail button and is marked Sent; Guild tab + clicks land; Missing Recipes Sources sort no longer stalls

### New Features

- **Renamed to Ultimate Profession Master** (operator, 2026-10-21: "i want
  to rebrand TOGPM as Ultimate Profession Master"). Every name a player sees
  changes: the addon list title in all seven TOCs, the window and sync-log
  titles, the settings page, the minimap button, chat prefixes and the
  "[TOGPM]" tooltip and alert tags (now "[UPM]") in all fifteen locales, and
  the README. `/upm` is added beside `/togpm`, which keeps working. The
  minimap tooltip title, slash-help header, status printouts and the bank
  dialog's "[UPM]" tag now draw in the brand orange instead of the old TOG
  purple (operator, in game: "ensure you check tooltips, like the minimap
  button one that still have old info"). The minimap button and the
  AddOns-list icon (`## IconTexture` in all seven TOCs) use the operator's new
  `icons/UPM_MMB_Icon.tga` instead of the "TOG PM" art. The minimap button
  crops that art with `iconCoords = { 0.135, 0.825, 0.105, 0.795 }` instead of
  LibDBIcon's default 5% trim, so the coin fills the slot and sits centred
  (operator, in game: "the rest of the icons aren't squished like mine"; the
  offsets were nudged to the operator's in-game reports). Location:
  `GUI/MinimapButton.lua`.
  Chat lines start with an orange "UPM:" instead of "TOGProfessionMaster:"
  (operator, in game: "/upm help" printed the internal name on every line):
  `Ace:Print`/`Printf` in `TOGProfessionMaster.lua` replace AceConsole's,
  which prefix with the AceAddon name. The supply-mail messages
  (`GUI/CooldownsTab.lua`) say "UPM:" instead of the full name, and `/upm help`
  lists every command as `/upm`, with one line saying `/togpm` still works.
  The test env now restores the addon object's `Print`/`Printf` on every reset,
  since three specs replaced them without putting them back. Spec:
  `Tests/chatprefix_spec.lua`.
  Deliberately unchanged, because changing them would lose data or split the
  guild: the folder and file names (the game keys each player's saved data by
  folder), the internal addon, locale, options, LibDataBroker and DeltaSync
  names (guild sync derives its message prefix from the namespace, so a
  renamed one would not talk to players on older versions), frame global
  names and the CurseForge slug. The release tag prefix DOES change, to
  `UltimateProfessionMaster-vX.Y.Z` from this release on (operator,
  2026-10-21: "we need to change the tags to align with the brand"); older
  `TOGProfessionMaster-vX.Y.Z` tags stay. The tag becomes the addon's version
  string, and VersionCheck-1.0 compares only its digit groups, so guild
  version checks across the two prefixes still order correctly.

- **A Sent column on the Cooldowns tab** (operator, 2026-10-21: "add a column
  using the same frameworks as the other columns to annotate who we've sent
  mats to"). Once a supply mail goes, the row shows how long ago ("5m ago",
  "3h ago", "2d ago"), with the date and time on hover. It clears by itself
  when that crafter uses the cooldown, because the record keeps the cooldown's
  expiry from the moment of sending and drops itself once the expiry jumps
  forward into the future. A minute of slack keeps it through a resync, since
  cooldowns travel as time remaining and come back a few seconds off.
  Every transmute shares one record per crafter, since they share one
  cooldown. Kept per character in the sender's own saved settings. A mail
  sent with the mailbox's own Send button counts too. Location:
  `GUI/CooldownsTab.lua` (the `sent` column, `CooldownsTab:SentInfo`).

- **Click Mail again to send the supply mail** (operator, same day: "we need
  to be able to keep clicking the button to also send the mail"). Once the
  mail is attached and addressed, the next click on the same row's Mail
  button sends it through the mailbox's own Send handler, which clears any
  money or COD and sends exactly as the Send button does. A click on another
  row's Mail still refuses while the mail holds items, and a failed send can
  be clicked again. The send call is marked restricted in Blizzard's
  documentation; the operator confirmed in game on 2026-10-21 that the click
  on our button sends the mail and the Sent column marks the row. If the game
  ever blocks it (`ADDON_ACTION_FORBIDDEN` or `_BLOCKED` naming
  `SendMail`), or the mailbox's handler errors, the mail goes back to ready,
  the mailbox's Send is re-enabled and chat says to use it. The Sent record
  is only written when, at the moment of sending, the mail is still addressed
  to the supply mail's recipient and still carries items (a post-hook on
  `SendMailFrame_SendMail`, which both Send paths reach), so a different mail
  sent from the same mailbox does not mark the row. Peer Review on the
  self-audit. Location: `GUI/CooldownsTab.lua`.

### Bug Fixes

- **A supply mail sometimes carried two of a reagent it needed one of**
  (operator, in game 2026-10-21: a Salt Shaker mail with 2 Deeprock Salt). A
  second click while the first click's split was still landing split again
  into the same empty bag slot, which stacked the two pieces before the attach
  picked the slot up. A click while a mail is being built is now ignored, with
  a "still preparing" line in chat; the operator confirmed the splitting in
  game the same day. Six specs in `Tests/cooldownmail_spec.lua`
  cover the double click, the send on the next click, another row's click, the
  Send button not ready, a failed send retried, and a mail emptied by hand.
  The same file could not load on its own, because the Cooldowns tab needs the
  shared widgets file first, as the addon's load order has it; it now loads it.
  Location: `GUI/CooldownsTab.lua`.

- **Known By names were cut off in the Professions detail panel** (operator,
  in game 2026-10-21: "you're truncating the names here when we have a lot of
  space in the row left"). Crafter rows share the reagent rows' columns, so a
  name stopped where the empty count, [Bank] and [AH] cells began. The name
  column now spans every following cell that draws nothing for its row, using
  the column span LibAceGUIWidgets added for this at MINOR 46. The reagent
  count moved to the last column, so a reagent name ("Refreshing Spring
  Water", which drew as "Refreshing..." in the same screenshot) also runs over
  a hidden [Bank]/[AH] and stops at its count. The operator confirmed both
  the crafter names and the reagent names in game the same day. A row with
  only one button still cut its name ("Raw Brillian..." before [Bank], with
  the empty [AH] slot after it), so both buttons now collapse when hidden
  (RowList `col.collapse`, also MINOR 46): the visible one sits beside the
  count and the name spans the rest. With an older LibAceGUIWidgets the names
  truncate as before.
  Spec in `Tests/browserdetail_spec.lua`. Location: `GUI/BrowserTab.lua`
  (`BrowserTab:BuildDetailList`).
  On a LibAceGUIWidgets below MINOR 46 the list keeps v1.6.1's column order
  (name, count, [Bank], [AH]), because that RowList ignores span and collapse
  and the count-last order would have parked the count behind two
  always-reserved button slots on every reagent row: a visible regression on
  any released library, not merely no improvement (Peer Review F1 on
  self-audit 3ea3379a). `addon.W_LOADED_MINOR` now records the loaded MINOR
  for features newer than `W_MINOR`, which stays 36 so an older library still
  runs the GUI. Two specs pin both orders by handing the list each MINOR; the
  RowList loaded offline is the working copy at 46, so the older library's own
  drawing is not exercised. The span spec now reads the public
  `RowList:RowPlan` that LibAceGUIWidgets added at MINOR 47 for it, instead
  of the private `_rowPlan`, which had already been renamed once under it
  (Peer Review F4). Location: `TOGProfessionMaster.lua`,
  `GUI/BrowserTab.lua` (`BrowserTab.DETAIL_SPAN_MINOR`).

- **`/upm settings` printed the command list instead of opening the
  settings.** The settings tooltip in every locale has named this command,
  but it was never in the dispatcher's table, so it fell through to help. It
  now opens the settings panel and is listed in `/upm help` (new
  `SlashHelpSettings` string in all fifteen locales). Found while switching
  the hints to `/upm`. Spec in `Tests/slash_spec.lua`. Location:
  `TOGProfessionMaster.lua`.

- **Hints and usage lines still named `/togpm`** after the rebrand: the
  cross-guild pull description, the minimap-hidden message (which also drew
  the command in the old TOG purple, now the brand orange) and the settings
  tooltip in every locale, and the usage lines for `pullroster`,
  `dumprecipe`, `dumpprice`, `itemgaps`, `whyvisible` and the blocked
  profession-open message. All say `/upm` now (Peer Review F3). Location:
  `Locale/*.lua`, `TOGProfessionMaster.lua`,
  `Modules/Crafting/CraftingEngine.lua`.

- **Hiding the minimap button gave no hint how to bring it back.** The
  "Minimap button hidden. Use /upm minimap to restore." line was translated in
  every locale but no code printed it. The Settings toggle now prints it when
  the button is hidden, and not when it is shown. Spec in
  `Tests/settings_spec.lua`. That file's Settings re-layout spec also failed
  when run on its own (6 timers where it expects 2): Ace3's Slider constructor
  schedules its own font workaround for each slider it builds new
  (`Ace3/AceGUI-3.0/widgets/AceGUIWidget-Slider.lua:276`), and a lone run has
  no pooled sliders yet. It now counts only timers scheduled from
  `GUI/Settings.lua`. Location: `GUI/Settings.lua`.

- **Clicking + on a Guild tab profession often did nothing** (operator, in
  game 2026-10-21: "the click isn't working"). The Guild tab renders every
  kind of data a guild sync carries, so the window tore it down and rebuilt
  it every few seconds. Each teardown hides the list frame and shows it again,
  and a hide between the mouse-down and the mouse-up cancels the click. A
  guild-data refresh now recounts and re-hands the tree to the list in place,
  the same path a filter change already took. The full redraw remains for the
  one change that needs it, the empty-guild message giving way to the list.
  The cause is read from the code and has not been confirmed in game (not
  verified): if a click still fails, it is not this. Three specs in
  `Tests/guildtab_spec.lua`, one of which watches the list frame for a hide.
  The same file's scale-change spec only passed in a whole-suite run, because
  an earlier file had created the main window table; it now supplies its own.
  Location: `GUI/GuildTab.lua` (`GuildTab:RefreshInPlace`),
  `GUI/MainWindow.lua`.

- **Sorting Missing Recipes by Sources looked up every row's places in one
  frame.** A row with no recipe-database sources gets its Sources text from
  the item library's place list for the scroll, which decodes every spawn and
  names each zone. On Retail that is nearly every row, and the sort asked for
  all of them at once (self-audit cd8c79f4, item 1). The sort now spends at
  most 4 ms on those lookups, sorts with what is ready, and finishes the rest
  one slice per frame, re-sorting and redrawing once when every key is known.
  The continuation drops itself if the list is rebuilt or the player sorts by
  another column. Not measured against Retail data: the fix bounds the work per
  frame regardless of its size. The place rows are also cached per scroll for
  the session (keyed by the item library object and the faction), because the
  rows are rebuilt on every search keystroke and sync, and without the cache
  every later sort redid every lookup (Peer Review). Five specs in
  `Tests/missingrecipes_spec.lua` pin the slice, the single redraw, the single
  continuation, the give-up and the cache. Location: `GUI/MissingRecipesTab.lua`.

- **The Professions tab offered the classic trainer-rank tier filter on
  Retail, where it cannot classify anything.** Retail measures each expansion
  line on its own scale (Khaz Algar Blacksmithing runs 1-100), while the bands
  are the classic 75-point ranks up to Zen Master's 600, so most bands matched
  no Retail recipe (self-audit cd8c79f4, item 5). Retail now draws no tier
  filter; every classic flavour keeps it unchanged. Traced on the way: the
  recipe gate's expansion number is harmless on Retail, because the only field
  it compares against is absent from every flavour's data, not only Retail's
  (Peer Review). That check is now marked defensive in the code, and two stale
  comments that called it the primary gate, and the skill cap a gate, are
  rewritten. Location:
  `GUI/BrowserTab.lua` (the filter moved into `BrowserTab:AddTierFilter`),
  `Tests/toolbar_spec.lua`.

- **Three places showed an item as a number or "?" while the item library knew
  its name.** The Missing Recipes tooltip for an uncached scroll and the name
  the [Bank] dialog opens with went straight to `Item #<id>`, and the Crafting
  tab's reagent list drew "?" for a reagent the modern trade-skill API handed
  over without a name. A new `addon:ItemDisplayName` gives the one bare-id
  chain (client name, then the item library, then the placeholder), and the
  Crafting reagent column now goes through `addon:ResolveReagentName`. The
  Crafting reagent hover, [Bank] and [AH] read the healed name and link too:
  the heal writes `itemLink` while the trade-skill reagent tables say `link`,
  so the healed link was never read (Peer Review). The guild bank request
  dialog's own placeholder now comes from the same helper. Filed in
  self-audit b37931c3 on 2026-09-11 and not done until now. Location:
  `TOGProfessionMaster.lua`, `GUI/MissingRecipesTab.lua`, `GUI/CraftingTab.lua`,
  `Compat.lua`, `Tests/reagentname_spec.lua`, `Tests/craftingtab_controls_spec.lua`.

---

## [v1.6.1] (2026-10-20) - Every tab is the same size; the Craft button is a plain button for trade skills; the close path runs once

### Bug Fixes

- **The Cooldowns and Guild tabs were smaller than the rest, so switching to
  or from them made the window jump** (operator, in game 2026-10-20). Those two
  tabs were locked at 720x500, while Crafting and the Profit Planner need at
  least 820 and 920 wide, and the other tabs shared a resizable size of their
  own. Every tab now uses one shared size, resizable, whose floor is the
  largest minimum any tab declares (920x540 today), so a tab switch never moves
  the window. Pinned by a new spec in `Tests/mainwindow_spec.lua`. Two
  existing size specs there were moved to the new floor, because the change
  made them fail (run 20261020-223619.605, red) rather than because they were
  wrong: the "restores a saved size that fits" case now saves 960 wide instead
  of 800 (below the new floor), with a new spec that a smaller saved size is
  raised to the floor; and the uncapped shopping-list control uses ten recipes
  instead of six, since 30 rows now fit in the taller tab. Green after the
  edit on run 20261020-223845.589. Location:
  `GUI/MainWindow.lua`, `GUI/CooldownsTab.lua`, `GUI/GuildTab.lua`.

- **Clicking the main window's title bar closed the window** (operator, in
  game 2026-10-19). The temporary chat trace never caught it: the one trace
  captured (on WoW Forever) was an ordinary Close-button click. No cause was
  identified. The operator reports it no longer happens in Classic Era
  (2026-10-20). The temporary trace is removed. Location: `GUI/MainWindow.lua`,
  `Modules/Crafting/CraftingEngine.lua`.

- **Closing the window from code ran its close-down twice.** `Close()` releases
  the AceGUI frame, and AceGUI hides it before clearing its callbacks, so the
  frame's own close callback re-entered the release mid-way and the bottom-row
  cleanup, the clamp restore, the Craft button re-check and the Crafting
  engine's window-closed handler all ran a second time. On a close from code the
  second run also undid the clamp restore, so the pooled frame always went back
  to AceGUI unclamped whatever its earlier setting (the X button ran the
  cleanup once and restored it correctly). The release path now returns at
  once when AceGUI is already releasing the widget. Found by Peer Review by
  reading. In `Tests/mainwindow_spec.lua`, two specs reproduce the bug and were
  seen failing before the fix (one close for `Close()`; a frame clamped before
  opening is still clamped after `Close()`), and one is a regression guard that
  already passed (one close for a direct hide). Location: `GUI/MainWindow.lua`.

- **The Craft button showed greyed and took no clicks for a trade skill**
  (in game 2026-10-18), while the debug line reported it enabled and above the
  window. The cause in the secure button was not found. Trade skills no longer
  use it: Craft is now a plain button inside the detail panel, built like
  Craft Max (which kept working), and crafts the selected recipe at the
  stepper's quantity through the same engine call. A trade-skill craft needs
  only the click, so nothing secure is required. The secure button now shows
  for Enchanting alone, where the enchant goes through a secure `/cast`
  (whether `DoCraft` itself is protected is not verified), and lost the
  trade-skill crafting it no longer used. An enchant with no name to cast,
  which got no button at all, now gets the plain button labelled Enchant, which
  opens Blizzard's Craft window. Craft, Craft Max and the queue's Craft Next
  and Craft All are disabled in combat, matching the Enchant button, which is
  hidden then. An enchant picked during combat is what the Enchant button casts
  once combat ends; it used to keep the one picked before. Craft Next and Craft
  All also come back after combat when the selected recipe left the list during
  it; they used to stay greyed until the queue next changed. Not yet seen in
  game. Location: `GUI/CraftingTab.lua`, `Modules/Crafting/CraftingEngine.lua`.

- **The Craft button stayed on screen after TOGPM's window closed, and looked
  dimmed behind the window while it was open** (in game 2026-10-18). The button
  is a secure frame kept outside the window on purpose, so it has to be told
  when to hide. It now shows only while the window is open on the Crafting
  tab, and closing the window re-checks it. Why the panel's own hide did not
  already hide it was not found; the window check is a guard, not the
  diagnosis. The placement watcher now also re-places the button when the
  panel changes strata. Whether that caused the dimmed look is not
  established: the button is disabled when nothing can be made, which looks
  much the same. The window's own level is part of the placement check as well,
  and the button is lifted above whichever of the panel and the window is
  higher. Each placement now prints its strata, level, enabled state, alpha and
  mouse state under `/togpm debug`. Uses only `GetFrameStrata`, a base frame method; checked
  against the Classic Era client source, not the other flavours' trees.
  Location: `GUI/CraftingTab.lua`, `GUI/MainWindow.lua`.

### Improvements

- **One recipe-id mapping instead of four copies.** Turning a recipe id read
  from the client (the crafted item's id on Vanilla) into the spell id the
  shipped data and the guild data key on was written out separately in the
  scanner's merge, the crafter-set receive, the crafting engine and the
  Crafting tab's Profit Planner jump, with slightly different guards and
  nothing checking they agreed. All four now call `addon:CanonicalRecipeId`,
  pinned by `Tests/canonicalrecipeid_spec.lua`. The Crafting tab's copy used
  to try the crafted-item map even for a profession with no shipped data; that
  map is built from the shipped data, so it was always empty there and nothing
  a player sees changes. Location: `TOGProfessionMaster.lua`, `Scanner.lua`,
  `Modules/Crafting/CraftingEngine.lua`, `GUI/CraftingTab.lua`.

---

## [v1.6.0] (2026-10-17) - Allied guild tags; Reagent Tracker scale, opacity and background; cross-realm supply mail

### New Features

- **Allied guild members carry a short guild tag after their name**, like
  `Ahmbrai <Other>`, so it is clear at a glance who is in which guild
  (operator, 2026-10-17: "The Old Gods (TOG) and The Other Gods (TOG) show
  you the problem"). The tag is worked out automatically from the first word
  that tells the guild names apart once filler words ("the", "of") are dropped,
  cut to five letters, and never shared by two guilds -- so The Old Gods and
  The Other Gods read `<Old>` and `<Other>`. Settings -> Cross-Guild has an
  "Allied guild tags" box (`Guild Name = Tag`, one per line) to pick your own,
  and lists the tags in use. Home-guild members carry no tag. The tags are
  LibGuildRoster's (MINOR 35, GuildRoster 1.4.0), at the operator's direction
  ("it should feed that to every addon that consumes a sister guild"; inbox
  49703e36): the library derives them and stores your own tags account-wide
  under the home guild, so every TOG addon shows one guild under one tag.
  TOGPM's readers (`GetGuildAbbrev`, `GetCharGuildAbbrev`, the Settings box)
  are thin wrappers over `GetGuildTag` / `GetCharGuildTag` / `SetGuildTag`,
  the name columns repaint on the library's `OnGuildTagsChanged`, and
  `MigrateGuildTagsToLibrary` (from `OnRosterReady`) moves any tags a working
  copy kept in `profile.guildAbbrevs` into the library once and deletes them.
  Under an older GuildRoster there are no tags and the Settings box is greyed
  out. Typing a tag another allied guild already shows keeps it (your choice)
  but says so in chat, naming that guild, from `SetGuildTag`'s second return
  (Peer Review G1, inbox 2899de7d) -- once, when that tag is changed, not on
  every later save, and in the form the library stored (trimmed, at most 12
  characters). TOGPM's own derivation is gone; its spec fixtures now run against the
  library's. Specs in `Tests/sisterguild_spec.lua`. Location:
  `TOGProfessionMaster.lua`, `GUI/Settings.lua`, `Locale/enUS.lua`.
- **A supply mail the game refuses now says why in chat.** After the Cooldowns
  tab fills in a mail, the game's own mail error (and a failed send) is
  repeated in chat with the recipient's name and the error's `ERR_MAIL_` name
  until the mail goes or the mailbox closes. Only mail errors are repeated --
  the first cut also blamed unrelated ones such as "Out of range." on the mail
  (Peer Review F1, inbox 60941923). Added for the operator's report of a mail to an allied-guild member
  that loops on the "might be someone you don't know" confirm (cause not yet
  known; GuildRoster asked to check its mailbox autocomplete, inbox 9aa8c30f).
  Spec in `Tests/cooldownmail_spec.lua`. Location: `GUI/CooldownsTab.lua`.
- **Scale and opacity sliders for the Reagent Tracker** (the shopping-list
  window opened by right-clicking the minimap button). Settings -> Display now
  has "Reagent Tracker scale" (50-150%) and "Reagent Tracker opacity"
  (0-100%) right below the main window's pair, and both apply live. Changing
  the scale keeps the window's top-left corner on the same spot on screen.
  Saved per profile as `trackerScale` / `trackerOpacity`. Specs in
  `Tests/reagenttracker_spec.lua`. Scale checked in game on Classic Era.
- **The Reagent Tracker has a dark background, and the opacity slider sets
  only that.** It had none, so the list read as see-through over bright ground.
  A black panel (50% at 100% opacity) now sits behind the rows; the slider
  fades just the panel, never the text, icons or buttons, and 0% removes it,
  matching the old look. The first cut faded the whole window, text included.
  Not yet checked in game.
  Location: `GUI/ReagentTracker.lua`, `GUI/Settings.lua`, `Locale/enUS.lua`.

### Bug Fixes

- **The Professions tab kept showing the recipe list from login until a
  /reload** -- a guildmate learning a recipe, or someone leaving the guild,
  never reached it. CallbackHandler keeps one handler per (event, `self`) and a
  second registration under the same `self` replaces the first (Ace3
  `CallbackHandler-1.0.lua:126-129`). BrowserTab registered its
  `GUILD_DATA_UPDATED` re-warm as `addon:RegisterCallback(...)` at load, and
  MainWindow registered its refresh the same way at OnEnable, so MainWindow's
  replaced BrowserTab's and the cache built 8 s after login was served all
  session (Peer Review H1, inbox 95fc14a4). Every addon-event subscription now
  registers as its own module (`BrowserTab`, `MainWindow`, `CooldownsTab`,
  `addon.GUI`, `SyncLog`, the Sync Log window's listener), and TOGPM's seven
  LibGuildRoster subscriptions register as the addon rather than as the
  library, a slot another addon making the same mistake would have shared
  (Peer Review M1). Specs in `Tests/callbackkeys_spec.lua`. Its first seven
  cases (the GUILD_DATA_UPDATED one and the six AH / SYNC key checks) were red
  against the old code (run 20261017-173040.786-2899038007, 0 of 7 passing);
  the seven LibGuildRoster key cases were added after the fix and have only
  been run green. All 14 pass (run 20261017-174130.037-3435744109). Location: `GUI/BrowserTab.lua`,
  `GUI/MainWindow.lua`, `GUI/CooldownsTab.lua`, `GUI/SharedWidgets.lua`,
  `GUI/Settings.lua`, `Modules/SyncLog.lua`, `TOGProfessionMaster.lua`.
- **The crafter-online alert named the two characters the wrong way round.**
  When an alt of a shopping-list crafter logged in, chat read "Crafter is
  online (alt of Alt)" instead of "Alt is online (alt of Crafter)" -- the two
  names were passed to the message in swapped order. Specs (the first for this
  alert) in `Tests/crafteralert_spec.lua`. Location: `TOGProfessionMaster.lua`.
- **Right-clicking a crafter on the Professions tab whispered the display text,
  not the character** -- the crafter list carried no character key, so the
  whisper fell back to the shown name, which can read "Alt (Main)". Each entry
  now carries its key -- the online alt's when an alt stands in for an offline
  crafter, so the whisper reaches someone who is on. Typing in the search box
  also no longer matches the allied-guild tag's colour code ("cff", "9d").
  Specs in `Tests/browserlist_spec.lua`. Location: `GUI/BrowserTab.lua`.
- **Cooldown supply mail to a crafter on another realm went to the wrong
  person** (operator, 2026-10-16). The mail button cut the realm off the stored
  `Name-Realm` key before filling the To: box, and a bare name is delivered to
  that name on the sender's own realm. The recipient now keeps the realm when it
  is not the sender's, and stays a bare name on the same realm; the greeting
  still uses the bare name. Spec in `Tests/cooldownmail_spec.lua`. Not yet
  checked in game. Location: `GUI/CooldownsTab.lua`.
- **The Reagent Tracker showed a scroll bar and one row too few** (operator,
  2026-10-15: "why did you add a scroll bar to the tracker?"). The list sizes
  its host to exactly the rows it holds, then counts the rows that fit by
  flooring the host's height; a height returned a hair short (likeliest at a
  tracker scale other than 100%, not verified in game) floored to one row
  fewer. The host now carries one unit of slack, and the window is sized from
  the list's own height so the slack never shows. LibAceGUIWidgets is told
  (inbox 62eb5c52) and RowList tolerates it itself from MINOR 44, so the slack
  is applied only under an older LibAceGUIWidgets. Spec in
  `Tests/reagenttracker_spec.lua`. Location: `GUI/ReagentTracker.lua`.
- **Clicking a recipe on the Professions tab did nothing while
  TradeSkillMaster's Crafting window was open** -- the recipe went into TSM's
  search box and our detail panel stayed on "Select a recipe" (operator,
  2026-10-15, with a screenshot of TSM's search reading the clicked recipe).
  TSM replaces `HandleModifiedItemClick` with `orig(link) or hookFunc(link)`
  (LibTSMWoW `Source/API/Item.lua:158-166`), so its hook runs on every click
  and answers "consumed" whenever its search box takes the link, modifier or
  not. `ItemLink.Click` handed every click to that router, so a plain left
  click looked consumed and `ClickRow` returned before drawing. It now asks the
  router only when a modifier Blizzard's own router acts on is held (CHATLINK
  and DRESSUP everywhere, plus EXPANDITEM, which on Retail opens the profession
  window for profession gear), so nothing changes without TSM. Every item
  link click in the addon goes through this one function, so all of them are
  fixed. Specs in `Tests/itemlink_spec.lua`. Not yet checked in game.
  Location: `GUI/SharedWidgets.lua`.
- **The shopping list on the Professions tab could still draw as an empty box
  with a scrollbar** (Discord, 2026-10-13, one recipe on the list). v1.3.1 gave
  the section 2 px of slack against the client's whole-pixel snapping. That
  figure was a guess and was never confirmed in game, and at a large UI scale
  several snapped edges can take more than 2 px off. The list then floored one
  row to zero. The slack is now half a scale-1.0 row (`SL_SLACK = 7`), which is
  well past what pixel snapping should cost and still less than a row at scale
  0.5 or above. That snapping is the whole cause is read from the code, not
  measured in the client. A new spec in `Tests/browserdetail_spec.lua` takes 4 px
  off the content and requires the row to draw. It was run with 2 px and fails,
  and only that spec fails. Verified in game on WoW Forever with one item
  (operator, 2026-10-13: "it looks good in forever with 1 item"). Not seen on
  the other flavours or with the scale change, and the poster's addon version
  is not known. Location: `GUI/BrowserTab.lua`.
- **The shopping list did not re-fit when the shared text scale changed** (Peer
  Review on the above). The section was sized once, at draw time. Another
  addon's Text Size slider (TOG Bank's) raising the LibAceGUIWidgets scale
  grew each row but not the section, so one item could floor to zero rows
  again until the tab was redrawn. The tab now registers a scale listener and
  refits the section while it is showing. The listener takes the tab as its
  owner argument, so the weak-keyed listener table does not keep a reloaded
  tab alive. The section's row height now comes from the scale itself rather
  than the list, so it does not depend on which listener runs first. The
  unused first `SetHeight` in `Draw`, a second formula for the same height, is
  removed. Spec in `Tests/mainwindow_spec.lua` (scale 1.0 to 2.0). Location:
  `GUI/BrowserTab.lua`.
- **TOGPM handed three kinds of damaged widget back to the shared AceGUI pool**
  (operator, 2026-10-13: "i think we may have some tabs not recycling widgets
  properly, and they are getting corrupted widgets from teh pool"). A read of
  every GUI file found three.
  - Every tab draw set the main TabGroup's `LayoutFinished` to nil. TabGroup
    copies that method onto each instance, so this deleted it from the pooled
    widget. Once the window closed, the next addon to get that TabGroup could
    not auto-size it. It is now `SetAutoAdjustHeight(false)` at creation, and
    AceGUI's Release clears that.
  - The shopping-list section's reference outlived the widget. The TOG Bank
    watcher's timer could refill a section already back in the pool, parking
    our list inside another addon's box. That box's release would later hide
    our list while it was showing in our window. The reference is now cleared
    by a release hook, which also covers the scale refit above.
  - Column headers turned word wrap off on a pooled label and never turned it
    back on. AceGUI's Label does not reset that, so the next owner's text was
    cut to one line. That included our own Missing Recipes empty-state
    message. A release hook turns it back on.
  - Also: the Professions tab's three next-frame redraws and the shopping-list
    refresh only checked that the tab had ever been drawn. They now check that
    the window is open on that tab (`BrowserTab:IsShowing`), so a close in the
    same frame cannot draw the tab into a TabGroup already back in the pool.

  Three specs in `Tests/mainwindow_spec.lua`. Each would fail against the old
  code (read, not run). `CLAUDE.md` said the TabGroup is not pool-recycled. That
  was wrong, and the rule now says how to undo raw changes. Whether these
  caused the Discord empty box is not shown. Location: `GUI/MainWindow.lua`,
  `GUI/BrowserTab.lua`, `GUI/SharedWidgets.lua`.

### Improvements

- **Removed: the Scan AH buttons on the Professions, Cooldowns, Missing
  Recipes and Crafting tabs** (operator on Discord, 2026-10-17: "remove the
  scan AH button from TOGPM."; inbox 546bcca7). ItemDB's own button on the
  Auction House scans the whole house in one pass, and every [AH] button and
  price in TOGPM already reads that scan. The per-tab button looked items up by
  name in the game's item cache and silently skipped any it had not seen, which
  is why Missing Recipes missed patterns that were listed (Discord, GUNNEY,
  inbox efaad501). `addon.GUI.MakeScanAHButton` and `CraftingTab:ScanAHItems`
  are gone. What the button's callbacks also did -- repaint the visible tab's
  [AH] buttons when the AH opens, closes or a scan lands -- is now
  `addon.GUI.SetAHRefresh(tab, fn)`, registered once per tab and run only for
  the active tab of an open window. The Crafting list is a row taller without
  the button, so `craftscroll_spec` scrolls to 35 rather than the list's end.
  Specs in `Tests/sharedwidgets_spec.lua`. The 12 specs that tested only the
  button are deleted (operator approval, 2026-10-17: "yes, delete the old
  tests and leftover test strings"), and so are the button's 11 locale keys
  (`BrowserScanAH*`, `CooldownsScanAHDesc`, `MissingScanAH*`, `CraftScanAH*`)
  from all 15 locale files. The six `addon.AH` scan functions only the button
  called (`StartScan`, `StartFullScan`, `CancelScan`, `IsScanning`,
  `IsFullScanning`, `GetScanProgress`) are deleted with their five specs in
  `Tests/pricefacade_spec.lua`, on Peer Review's finding (inbox 0b5694c8)
  that they had no production caller left. Location: `GUI/SharedWidgets.lua`,
  `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`, `GUI/MissingRecipesTab.lua`,
  `GUI/CraftingTab.lua`, `Modules/AHScanner.lua`, `Locale/*.lua`.
- **Less empty space above the shopping list** — the shopping-list box is an
  AceGUI InlineGroup with no title, but an InlineGroup draws its border 17 px
  below its top for a title regardless. The Professions tab now lifts the
  border to the top of the group and puts AceGUI's own anchor back when the
  pooled group is released (a keyed `OnWidgetRelease` hook). The section's
  height sum drops the strip with it: the chrome is now `SL_CHROME` (23 px),
  one exported constant the specs read instead of a hard-coded 40. A spec in
  `Tests/mainwindow_spec.lua` checks the border is lifted while showing and
  back at -17 after the window closes. Location: `GUI/BrowserTab.lua`.
- **A click spec through the row's real mouse handler** — the recipe-list
  click spec called `onRowClick` directly, skipping the library's dispatch.
  A new spec drives the row frame's own `OnMouseDown` and checks the detail
  panel shows the recipe, not the placeholder. Location:
  `Tests/browservirtual_spec.lua`.
- **The settings file is fully covered by the offline suite** (Peer Review
  thread bf2313d2, item F4). New specs drive the purge buttons and their
  confirm dialogs, the alert options, the cross-guild options and the sync-log
  window, which no spec reached before. `GUI/Settings.lua` is at 881/881
  executable lines, and the whole suite passes (1907, 0 failed). Location:
  `Tests/settings_spec.lua`.
- **A report line for the toolbar "anchor family connection" error** (seen in
  game when opening the main window from the minimap; cause not yet found,
  Peer Review thread 329b6368). Before a toolbar control's slot is laid out,
  the toolbar now checks whether that slot is already reachable through the
  toolbar's own anchors. The first time it is, it prints the chain of widgets
  once per session, so the next report names the stale widget. A loop is only
  one candidate: warcraft.wiki.gg names anchoring to the screen after a frame
  is gone instead. So if a control comes out of AceGUI's layout anchored to
  nothing, the toolbar also prints (once) every point of that control, of the
  toolbar's first control and of the toolbar, with each target and parent.
  AceGUI already runs its layout under its own error catcher, which hands the
  error to BugSack and carries on, so this changes nothing about what is drawn
  or logged; it only adds the chat line. Specs in `Tests/toolbar_spec.lua`
  drive the real AceGUI layout with a SetPoint that raises and one that does
  nothing. The test harness is pinned at `baca63c`, whose frames refuse an
  anchor loop with the client's message, so the loop spec now checks that
  AceGUI's layout hit that error and that both report lines print once. A
  control AceGUI leaves unplaced on purpose is skipped: any but the first
  child of a Fill layout, and one added after a full-height child in a Flow
  layout. Every other toolbar case now fails
  if it prints either report, so an ordinary draw can never show a player a
  false "please report this line". Location: `GUI/SharedWidgets.lua`.
- **Spec files no longer leave Settings open or stubbed timers behind.**
  `Tests/settingsbleed_spec.lua` closed Settings by calling the toggle, which
  opened it for every example that had not; it now closes through the dialog
  and moves the clock. `Tests/browserlink_spec.lua`,
  `Tests/craftsuppress_spec.lua` and `Tests/pettraining_spec.lua` now reinstall
  the base globals in `teardown`, so the next file does not load against their
  `C_Timer` / `GetTime` stubs.

---

## [v1.5.0] (2026-10-13) - Guild tab: search and filter by crafting skill; the Reagent Tracker stays open and minimises

### New Features

- **Guild tab filter strip, built from LibAceGUIWidgets.** The library's
  search box and two of its number steppers (Min skill / Max skill) sit
  above the list in toolbar slots.
  - The search matches every label on the page: a profession whose name
    matches keeps everyone in it, a specialization whose name matches keeps
    all its members, and otherwise only characters whose name matches are
    kept (case-insensitive, realm ignored; "You" finds your own characters;
    an account-mate's name finds its main, whose row reads "Alt (Main)").
    It is applied in `GuildTab:BuildTree`, which recounts from what it
    keeps. Branches open when a search starts and close when it is cleared,
    never on a refresh in between.
  - The skill steppers filter on CRAFTING skill in the profession being
    counted, and run from 1 to `addon.SKILL_CAP` (300 Classic Era, 375 TBC,
    450 Wrath, 525 Cata, 600 MoP; on Retail the highest recorded skillMax,
    else 100). The full range is no limit, and a bound filters only once
    moved off its end. A character with no recorded skill in a profession
    is hidden from it while the range is narrowed. The range is applied per
    profession in `BuildCounts`, so headcounts read "how many matching".
    Empty rows are left out while filtering.
  - The list re-lays its rows when its scroll box changes size. Before, the
    library re-laid only on its outer frame's resize; in game every row was
    40px wide and the profession names drew as ".." while the scrollbar sat
    at full width, so the last layout read the scroll box before it had its
    width (inferred from the screenshot, not instrumented). LibAceGUIWidgets
    MINOR 42 fixes it in the library (contract 0f350cea), so the hook is
    installed only on an older copy (`GuildTab:NeedsRelayoutHook`).
  - The character counts form one 80px column, centred under the
    "Characters" header, which is itself centred over that column; the space
    right of it is left free for later columns. The list's `valueColumn`
    option is LibAceGUIWidgets MINOR 42 (contract a79b0269); an older copy
    ignores it and keeps the counts at the row's right edge. The library
    scales that column by its shared scale (another addon can set it), so
    the headers are sized through `GuildTab:ColumnWidths` with
    `W:ScaledSize`, and a scale change redraws the window while the Guild
    tab shows.
  - The steppers are parked across draws by the new
    `addon.GUI.ToolbarStepper` (`GUI/SharedWidgets.lua`), like the other
    toolbar controls, so a guild sync redrawing the tab mid-typing keeps
    the box and its number.
  - A debounced search that fires after a tab switch is dropped (per-draw
    token cleared on release), so it cannot write the Guild count into
    another tab's status bar. The tab's help tooltip describes the strip.
  Location: `GUI/GuildTab.lua`, `GUI/SharedWidgets.lua`, specs in
  `Tests/guildtab_spec.lua`.
- **The Reagent Tracker stays up like Questie's tracker, and minimises.**
  It is no longer in `UISpecialFrames`, so Escape does not close it. Whether
  it is open and whether it is minimised are saved per character beside its
  position (`RT:State()`, `db.char.frames.reagentTracker`), and
  `PLAYER_ENTERING_WORLD` reopens it (`RT:Restore`) after a logout or
  /reload. A new -/+ button left of the close button folds it to its title
  bar. Dragging now writes the position fields into that record instead of
  replacing it, so the flags survive a move. The window is always anchored
  by its top-left corner (`RT:PinTop`, on build and after every drag):
  anchored by its centre, as the default spot and the game's own drag anchor
  could be, minimising pulled the title bar down toward that centre. A
  position saved as a centre anchor by an older build moves its top once,
  by half the difference between the old height and 200, on the first
  open. `SetDontSavePosition(true)` keeps the client's own layout cache
  from competing with that saved anchor, and the window is clamped to the
  screen. Location:
  `GUI/ReagentTracker.lua`, specs in `Tests/reagenttracker_spec.lua`.

### Bug Fixes

- **Every icon in the Reagent Tracker was greyed out.** The icon column
  returned `select(10, GetItemInfo(id))`, which is the icon AND every value
  after it; the RowList reads a second return as "desaturate", and the sell
  price came second. `RT:IconFor` now returns one value. The other icon
  columns were checked: each cuts to one value with `and ... or` or a plain
  field. Location: `GUI/ReagentTracker.lua`.

- **The Guild tab's column headers were drawn over the first rows of the
  list.** The list's group was added to the tab's Flow layout while the
  header group above it was still empty, so it was placed at the very top
  with the full height; filling the headers afterwards never moved it.
  `Draw` now lays the tab out again once the top group has its real height.
  Location: `GUI/GuildTab.lua`.

---

Older versions (v0.0.1 to v1.4.0) are in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md).
