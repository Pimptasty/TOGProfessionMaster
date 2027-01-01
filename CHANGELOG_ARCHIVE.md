<!-- charset-ok: this file is never drawn by the WoW client -- it is read on GitHub
     and in an editor. Its entire contents are release notes MOVED VERBATIM out of
     CHANGELOG.md, every one of them already published as a GitHub release body
     under its own tag. Rewriting their punctuation would make the archive
     disagree with what was published, which defeats the point of archiving
     rather than deleting. Same declaration, same reason, as CHANGELOG.md.
     Added 2026-08-19 when v1.0.1-v1.0.3 were moved here. -->
# TOG Profession Master Changelog - Archive

Older releases moved out of CHANGELOG.md to keep the live file under the GitHub release-body size limit (the BigWigs packager publishes CHANGELOG.md as the release body). Entries are unchanged; see CHANGELOG.md for current releases.

## [v1.4.0] (2026-10-11) - Item tooltips: an on/off setting for every line, no duplicate sell price, no doubled crafter names

### New Features

- **Every line TOGPM adds to an item tooltip has its own on/off setting.**
  Settings > Item tooltip gains five toggles: recipe difficulty, recipe
  sources, your characters who haven't learned the recipe, vendor buy price
  and vendor sell price. Crafters and IDs already had one each. The vendor
  rows had no setting at all; they were driven by one hidden key,
  `tooltipVendorPrices`, which `addon:MigrateVendorPriceToggles` carries onto
  both new keys once (off stays off) and then deletes -- at login and again on
  every profile switch or copy, since a login only reaches the active profile.
  A row switched off is not priced at all. The recipe-details
  mode still decides whether the recipe block may appear at all, so its three
  part toggles are greyed out under "Never". A part switched off is dropped
  before the block's "is there anything to show" test, so a block left with
  nothing still writes no heading. Location: `GUI/Settings.lua`,
  `GUI/SharedWidgets.lua`, `TOGProfessionMaster.lua`, `Locale/enUS.lua`.

### Bug Fixes

- **The crafters line and the IDs checkbox read a missing setting the opposite
  way from each other.** Tooltip.lua treated a missing `tooltipShowCrafters`
  as off although crafters has shipped on since v1.0.7 and its checkbox read
  it as on; the IDs checkbox read a missing `tooltipShowIds` as on although
  IDs ship off. Every reader now takes the shipped default. A spec that
  asserted the old silent default was rewritten to the shipped one. Location:
  `Tooltip.lua`, `GUI/Settings.lua`.
- **The Item tooltip header shared order 19.5 with the cooldown reminder
  field**, a tie between the two. The header is now
  19.505. Location: `GUI/Settings.lua`.

- **The vendor block repeated the game's own sell price.** Classic's client
  prints "Sell Price:" on item tooltips while a vendor window is open (its
  `OnTooltipAddMoney` script, classic_era `GameTooltip.lua:297`), and Retail's
  tooltip data has a `SellPrice` line type for the same thing
  (`TooltipInfoSharedDocumentation.lua:45`; when Retail emits it was not
  checked). Our "Vendor Sell" row then showed the same number a second time. The hooks now notice the game's line and our
  sell row stands down; the buy row, which the game never shows, stays. Whether
  the Classic `OnTooltipAddMoney` script fires before or after our item hook
  on every client has not been checked in game: where it fires after, the
  duplicate remains as before. Location: `Tooltip.lua`, `GUI/SharedWidgets.lua`.
- **A crafter who makes an item through two professions was listed twice**
  ("Bob, Bob"). The crafters line deduplicated per character AND profession,
  and seven Vanilla items come from two (Gold Bar is Mining's Smelt Gold and
  Alchemy's Transmute Iron to Gold). Deduplicated per character now. Location:
  `Tooltip.lua`.
- **The crafters line and the IDs line scanned every shipped recipe on every
  item hover** (~1,565 on Vanilla, twice with the IDs line on). They read the
  cached item-to-recipe index the recipe block already used, filtered to
  crafted items so a teaching scroll is never credited to the recipe's crafters.
  Each item's recipes are sorted, so "the first recipe" the recipe block and
  the IDs line describe no longer depends on table layout; the sort falls back
  to comparing as text, so a non-numeric key cannot make it raise. Location:
  `Tooltip.lua`.
- **The legacy `OnTooltipSetItem` hook skipped any item while the previous
  item's flag was still set.** It tested the flag for truthiness instead of
  comparing it to the hovered item, the same defect the Show fallback had
  already fixed for itself. The vendor block's per-hover guard had the same
  shape and now compares to the item too. Location: `Tooltip.lua`,
  `GUI/SharedWidgets.lua`.
- **A tooltip could carry two TOGPM labels.** The crafters and IDs lines open
  with "[TOGPM]" and the recipe and vendor blocks with their own "TOGPM"
  heading; the vendor block checked only whether the recipe block had written
  one. A crafted reagent with a guild crafter and a vendor price showed both.
  One flag now records that a label was written, and every later block
  continues under it. Location: `Tooltip.lua`, `GUI/SharedWidgets.lua`.
- **Per-hover flags could outlive their item** where `OnTooltipCleared` does
  not run between two hovers, which the Show fallback's own comment says can
  happen. The recipe block and the brand heading then stayed suppressed for the
  rest of the session, and the new game-sell flag could hide the sell row on
  every later item. When a different item arrives while the last one's flag is
  still set, those flags are now reset as Cleared would have; the game-sell
  flag holds the item it was set for, and the modern post-call assigns it per
  item rather than only ever setting it. Raised by Peer Review on the self-audit
  thread (245309dd). Location: `Tooltip.lua`, `GUI/SharedWidgets.lua`.
- **The IDs line's crafter count could disagree with the crafters line.** It
  counted the first recipe's raw crafters, including ones the visibility gate
  hides, so it could read "crafters=1" over an empty crafters line. It now
  counts the same list the crafters line draws. The two IDs-line builders are
  one function. Location: `Tooltip.lua`.
- **`Tooltip.lua` disabled every tooltip hook if AceHook-3.0 was missing**,
  a library the file never calls (its hooks are the frames' own `HookScript`
  and `hooksecurefunc`). The guard is gone. The crafters header's fallback
  colour was also a stale purple rather than the brand orange.
  Location: `Tooltip.lua`.

### Improvements

- **Tests:** specs for each fix above, plus the crafters sort (online first,
  then name) and the WoW Forever `TooltipUtil` path, neither of which any spec
  reached before. `Tooltip.lua` and `GUI/SharedWidgets.lua` are at 100% line
  coverage. Location: `Tests/tooltip_spec.lua`, `Tests/tooltiphooks_spec.lua`,
  `Tests/vendorprices_spec.lua`, `Tests/sharedwidgets_spec.lua`.

---

## [v1.3.1] (2026-10-07) - The CurseForge app installs LibDBIcon again; Missing Recipes shows recipe names

### Bug Fixes

- **The CurseForge app stopped installing LibDBIcon on every client except WoW
  Forever.** The copy of LibDBIcon bundled for the Forever TOC still had the
  packager's `@curseforge-project-slug: libdbicon-1-0@` marker on line 1. The
  BigWigs packager scans every packaged `.lua` for that marker and lists the
  slug as an embedded library for the whole upload, which overrides
  `.pkgmeta`'s `required-dependencies` (release.sh 1880-1890). So the upload told
  CurseForge LibDBIcon was embedded, and the app did not install the standalone
  addon that the Era, TBC, Wrath, Cata, Mists and Retail TOCs need before they
  can load. The marker is removed, and `Tests/loadorder_spec.lua` (PKG-EMBED-001)
  now fails if either Forever-embedded file carries one. Found by
  TOGBankClassic's and Peer Review's audits (inbox 5503f91c, 5d7eaf86). Whether
  the v1.3.0 file on CurseForge shows LibDBIcon as embedded was not checked on
  the site. Location: `Libs/LibDBIcon-1.0/LibDBIcon-1.0.lua`.
- **Missing Recipes cut recipe names to about ten characters and the window
  could not be widened** (Discord, 2026-10-07: "I cannot read what the recipe is
  without scrolling over it and there is no way to move columns to the right to
  read it"). The tab was locked at 720x500 to match Cooldowns, and Sources took
  a fixed 180 px for a word like "Drop". Recipe is the list's auto-width column,
  so it got only what was left over. The tab is now resizable and shares the
  saved size of Professions, Crafting and Profit Planner, and Sources sizes to
  its widest text (`autoFit`, minimum 60), so the space goes to Recipe. Three
  specs in `Tests/missingrecipes_spec.lua`. Verified in game (operator,
  2026-10-07: "the rows are indeed much wider"). Location:
  `GUI/MissingRecipesTab.lua`, `GUI/MainWindow.lua` (comments).
- **The shopping list on the Professions tab could draw as an empty box with a
  scrollbar** (operator, 2026-10-07: "i can't see the stuff on my shopping list
  anymore", one recipe on the list). Since the move to the LibAceGUIWidgets
  RowList in v1.2.0, the section was sized to exactly its rows plus the
  InlineGroup's 40 px of chrome. The client snaps anchors to whole pixels, so the
  row area could come out a fraction short. The RowList floors height / row
  height, so one row became zero, and a longer list lost its last row. The
  section now gets 2 px of slack (`SL_SLACK`). A new spec in
  `Tests/browserdetail_spec.lua` takes half a pixel off the content and
  requires the one row to still draw; it fails without the slack. The diagnosis
  is read from the code and fits the screenshot, but not yet confirmed in game.
  Location: `GUI/BrowserTab.lua`.

---

## [v1.3.0] (2026-10-04) - Retail support; WoW Forever's borrowed ProfessionDB values are shown as unconfirmed

### New Features

- **Retail (operator, 2026-10-04: "lets add retail support, i belive PDB was
  updated enough for that").** A new `TOGProfessionMaster_Mainline.toc`
  (Interface 120005 / 120007 / 120100) loads the same files with the same
  dependencies as every other TOC; each required library already lists those
  interfaces, and LibProfessionDB MINOR 13 ships its own Retail data tree.
  Retail runs the C_TradeSkillUI scan and craft path built for WoW Forever.
  `addon.isRetail` (Interface 100000+, the bound LibProfessionDB uses) makes
  Jewelcrafting, Inscription and Archaeology available and hides First Aid.
  Retail has no single expansion skill cap, so `addon.SKILL_CAP` is nil there
  and the Guild tab shows the scanned max. Retail recipes carry a per-expansion
  `skillLine`, and their skill numbers are on that line's scale: the new
  `addon:GetRecipeSkillRank` reads the local character's rank for that line
  live (`C_TradeSkillUI.GetProfessionInfoBySkillLineID`) for "Can learn now" and
  the scroll tooltip's Requires line, and answers "unknown" (no gate) for
  another character, whose per-line ranks are not synced yet. The profession
  registry refresh no longer requires `GetNumSkillLines`, which Retail lacks;
  `GetProfessions` serves. `wow-version-replication.ps1` now also replicates to
  `_retail_`. Loads and scans in game (operator, 2026-10-04: "retail opens now
  without errors, i was able to populate my retail data in"). Location: `TOGProfessionMaster_Mainline.toc`,
  `Compat.lua`, `TOGProfessionMaster.lua`, `Scanner.lua`, `GUI/GuildTab.lua`,
  `GUI/MissingRecipesTab.lua`, `GUI/SharedWidgets.lua`, `Modules/CommTest.lua`,
  `Tests/compat_spec.lua`, `Tests/loadorder_spec.lua`.
- **Retail: every character's per-expansion skill syncs, so alts are gated too.**
  A profession record may carry `lines` (`[skillLine] = { skillRank, skillMax }`),
  recorded by the owner's window scan from `C_TradeSkillUI.GetChildProfessionInfos`
  and sent as an optional `l` field on the owner's existing `professions:` leaf,
  re-minted by the owner only (peers adopt the hash as before). Only a Retail
  scan writes `lines`, so a Classic client's payload and minted hash are
  unchanged, and the v1.2.0 reader ignores `l`. `GetRecipeSkillRank` answers
  another character's synced line rank. Four writers that rebuilt a profession
  record from scratch now keep its `lines`. On Retail the profession-level rank
  has one writer, the profession registry (`GetProfessionInfo`); the window scan
  no longer overwrites it with the open line's rank, which would have flipped
  the record and re-minted the leaf whenever the two differed. Location: `Scanner.lua`,
  `Modules/HashManager.lua`, `Compat.lua`, `Tests/retaillines_spec.lua`.

### Bug Fixes

- **Retail: recipe names had no quality colour, and "Can learn now" could hide
  every recipe (operator, in game 2026-10-04).** Newer Retail recipes ship from
  ProfessionDB with only their plans' `itemId` and no `craftedItemId` (1229652
  Blood Knight's Mercy), so the row had no crafted item to colour by;
  `GetRecipeCraftedItemId` now falls back to the client's
  `C_TradeSkillUI.GetRecipeSchematic(id, false).outputItemID`, cached per recipe
  (ProfessionDB asked for the field). `ItemLink.QualityHex` also reads Retail's
  `|cnIQ<n>:` link colour and a quality string with or without its `|c`. And with
  no profession window open, Retail's `GetProfessionInfoBySkillLineID` answers
  skill 0 for a line the character has (`/run` in game printed 0), which "Can
  learn now" read as a rank; `GetRecipeSkillRank` now treats 0 as unknown and
  falls back to the rank recorded at the last scan. Location:
  `TOGProfessionMaster.lua`, `GUI/SharedWidgets.lua`, `Compat.lua`,
  `Tests/compat_spec.lua`.
- **Retail: a scan of one expansion could strip the others' recipes.** The
  merge removed the character from EVERY recipe of the profession before
  re-adding what the scan listed, and whether Retail's recipe list covers every
  expansion line or only the open one is not verified. A Retail scan now removes
  the character only from recipes on the lines it actually covered (the recipe
  DB's `skillLine`, else `GetTradeSkillLineForRecipe`); an unlearned recipe on a
  scanned line is still removed. A re-scan listing a recipe whose line cannot be
  placed no longer reports a change and redraws every time. Classic and Forever
  are unchanged. Location: `Scanner.lua`, `Tests/retaillines_spec.lua`.

- **WoW Forever: a skill value ProfessionDB borrowed from Vanilla anchored the
  orange skill-up tier (LibProfessionDB MINOR 13 notice, thread 9ac3ba2a).** The
  tiers are unanchored when `difficulty[1] == 1` and `requiredSkill` is absent
  OR borrowed (`IsBorrowed(id, "requiredSkill")`), feature-detected so older
  ProfessionDB builds behave as before. The recipe id now reaches every
  `FormatSkillTiers` call. The Missing Recipes skill sort used the raw first
  tier, so placeholder tiers sorted as skill 1; it now uses the same learn-skill
  rule as the "Can learn now" gate. Location: `TOGProfessionMaster.lua`,
  `Modules/Crafting/CraftingEngine.lua`, `GUI/CraftingTab.lua`,
  `GUI/MissingRecipesTab.lua`, `GUI/SharedWidgets.lua`, `Tests/borrowed_spec.lua`.

- **Missing Recipes said "Unknown" for recipes ItemDB knows where to get
  (operator, 2026-10-04: "itemdb has a lot of the drop info, and you're showing
  it as unkown").** The Sources cell read only ProfessionDB's sources, and Retail
  ships none, so a row whose [Where] listed a quest and a vendor said "Unknown".
  When ProfessionDB has no sources for a recipe, the cell now names the kinds of
  place LibItemDB knows for its scroll -- the same rows [Where] opens, with the
  same faction filter -- mapped to the usual labels (Drop and Boss as Drop,
  Vendor, Quest, Crafted, Object as Container), and the Sources sort uses the
  same text. Worked out once per row. Location: `GUI/MissingRecipesTab.lua`,
  `Tests/missingrecipes_spec.lua`.

### Improvements

- **Borrowed values are shown and marked unconfirmed (operator's direction via
  ProfessionDB).** The Requires line reads "(85, unconfirmed)", and the recipe
  Sources heading and Missing Recipes source text say "unconfirmed" when
  ProfessionDB borrowed them. A recipe hidden only by a borrowed "never
  implemented" flag is no longer hidden. Location: `GUI/SharedWidgets.lua`,
  `GUI/MissingRecipesTab.lua`, `Modules/RecipeGate.lua`, `Locale/enUS.lua`,
  `Tests/recipegate_spec.lua`.
- **A recipe shown only on a borrowed "never implemented" flag says so.** Its
  Professions and Missing Recipes rows and the detail panel header read
  "Name (unconfirmed)", and its tooltip adds "Unconfirmed: this recipe may not
  exist in this version of the game." -- outside the recipe-detail block, so the
  "never" setting cannot hide it. `RecipeGate:IsUnconfirmed` and the gate read
  the flag through one helper, so a recipe the gate let through on a borrowed
  flag is always the one marked. Location: `Modules/RecipeGate.lua`,
  `GUI/BrowserTab.lua`, `GUI/MissingRecipesTab.lua`, `GUI/SharedWidgets.lua`,
  `Locale/enUS.lua`, `Tests/borrowed_spec.lua`, `Tests/browserdetail_spec.lua`.
- **The Professions and Guild tabs build their lists with less work.** Three
  `openperf_spec` budgets failed in the 2026-10-04 run (the All-professions
  list build 349 ms, the Browser cold draw up to 526 ms, both against 250 ms).
  Profiled, not guessed: the guild-tag hash ran 541 times per build and is now
  cached per guild key (registration still runs every call); each crafter's
  display name and online state is resolved once per build instead of once per
  recipe; the crafter sorts no longer build a comparator per recipe; the search
  text is one `table.concat`; and the Guild tab's counts ask the guild-scope
  check once per character instead of once per recipe-crafter pair (~37k calls
  for ~700 characters). Same output, specs unchanged. Location:
  `TOGProfessionMaster.lua`, `GUI/BrowserTab.lua`, `GUI/GuildTab.lua`.
- **The perf budgets measure TOGPM, not the machine.** On Windows `os.clock` is
  wall time (Microsoft's CRT `clock()` "doesn't strictly conform to ISO C"), so
  one sample includes whatever else the box is doing: across 2026-10-04's runs
  the same Profit Planner draw read 27 to 1089 ms. `Tests/wowapi` moves from
  `515873b` to `99111aa` (WoWAPITesting `953768d`: `bit` 5-12x faster, and
  `wow.bestTime`, inbox 0822420a). Every repeatable budget now gates on the
  fastest of five runs; `RebuildOnFirstLoad`, which works only on its first call,
  is timed five times on a fresh copy of the tables it writes. The other login
  stages mutate the database and still run once. The wire budget times every
  crafters leaf once and re-times only the worst five times: five passes over
  every leaf ran the file past the runner's 60 s limit under load. Even best of
  five cannot beat a machine pinned for the whole run (the Professions draw read
  402 ms at 100% CPU, 72 ms on a quieter run), so the budgets moved out of the
  default suite: `Tests/openperf_spec.lua` is now `Tests/perf/openperf.lua`,
  outside the runner's `*_spec.lua` pattern, and `.writ-suites.json` declares it
  as its own suite to run on purpose (WoWAPITesting's answer, inbox d53bb661).
  The same file suppresses `.busted`, which must never be run directly. Location:
  `Tests/openperf_spec.lua`, `Tests/wowapi`.

## [v1.2.0] (2026-10-01) - Every window and list moves to LibAceGUIWidgets; WoW Forever: the Crafting tab works, and Forever characters' recipes sync

### New Features

- **[Where] on Missing Recipes rows: where to buy or farm the pattern
  (Discord request 2026-09-29, "add integration with questbook to lead you to
  where patterns are sold/dropped").** A [Where] button on each row whose
  recipe scroll LibItemDB knows a source for opens ItemDB's "Where to get it"
  window on that scroll: every vendor, drop and zone, with coordinates. With
  Questbook installed, clicking a place there guides the player to it -- ItemDB
  hands the waypoint to Questbook (`LibItemDB:WhereTrack`), so TOGPM never
  talks to Questbook and works the same without it. No button for a
  trainer-taught recipe (no scroll), for a scroll with no known source (WoW
  Forever's ItemDB ships no places data), or with a LibItemDB older than the
  window. Whether a row has sources is asked once per row, not on every
  paint. The Professions tab has no [Where] yet: its rows are recipes someone
  already knows. Not yet tried in game. Location: `GUI/MissingRecipesTab.lua`,
  `Locale/enUS.lua`, `Tests/missingrecipes_spec.lua`.
- **[Guide] on the Missing Recipes tab and a stop icon on the window: start
  and cancel Questbook's route from TOGPM (operator, 2026-10-01: "give us the guide
  route/cancel route inside TOGPM too").** With Questbook installed, a [Guide]
  button on each row hands the best place for the recipe scroll straight to
  Questbook -- one in the player's current zone first, then a vendor, then the
  highest drop chance -- and says in chat where it is guiding to; [Where] still
  opens the full list to pick another. The window's bottom row carries
  Questbook's own stop control beside the gear, on every tab (operator: "use
  the same button/function from questbook"): its red X
  (`ReadyCheck-NotReady`), dimmed to 0.4 while Questbook guides to nothing
  (Questbook's public `IsTracking`, re-checked four times a second while the
  window is open, since guiding can start from Questbook itself), with its
  tooltip, and Questbook's universal stop. A first cut put a "Stop Guide"
  button on the Missing Recipes toolbar, where it wrapped onto a row of its own
  and existed on that one tab (in game, 2026-10-01); removed. The route and the
  stop go through LibItemDB (`WhereTrack` / `WhereStopTracking`); TOGPM only
  checks that Questbook is installed, with the same test LibItemDB makes, and
  reads `IsTracking` for the dim. Without Questbook neither control is drawn:
  the route is Questbook's, and ItemDB's data alone gives the places and
  coordinates but no arrow. Questbook is added to `## OptionalDeps` in all six
  TOCs. The route was confirmed working in game by the operator (2026-10-01);
  the stop icon is not yet tried there. Location:
  `GUI/MissingRecipesTab.lua`, `GUI/MainWindow.lua`, `Locale/enUS.lua`, all six
  TOCs, `.luacheckrc`, `.luarc.json`, `Tests/missingrecipes_spec.lua`,
  `Tests/toolbar_spec.lua`.

### Bug Fixes

- **The Crafting tab's Enchant button stayed greyed out and could not be
  clicked, even with the materials in the bags (Discord, 2026-09-29, Classic
  Hardcore, v1.1.2).** Since v1.1.2 the secure Craft/Enchant button lives on
  its own holder outside the window, placed over the detail panel at the
  panel's frame level + 10. The window is Toplevel
  (`AceGUIContainer-Frame.lua:194`), so any click on it Raises it within
  FULLSCREEN_DIALOG -- above the button, which is not its descendant. The
  watcher that keeps the button over the panel compared only position and
  scale, so it never noticed: the button sat under the panel's backdrop
  (dimmed) and the panel took its clicks. The watcher's key now includes the
  panel's frame level, and the button is stacked 100 levels above the panel
  (the Cooldowns popup's margin) so it also clears the panel's own children.
  It affected the Craft button for every profession, not only Enchanting.
  Spec: the button stays above the panel after it is raised. Not yet tried in
  game. Location: `GUI/CraftingTab.lua`, `Tests/craftingtab_draw_spec.lua`.
- **The Cooldowns tab's [Bank] button raised "attempt to index local
  'anchorBelow' (a number value)" (in game, 2026-09-30).** Its click passed
  `select(2, addon.Item.GetInfo(id))` as the LAST argument to
  `addon.Bank.ShowRequestDialog`, so every return after the link spilled
  into the dialog's fourth parameter, `anchorBelow`, and the dialog indexed a
  number. The group popup's [Bank] carried the same call. Both now wrap the
  `select` in parentheses, which keeps it to one value, and the dialog anchors
  only to a frame, so a stray value can no longer stop it opening. Spec:
  the popup's [Bank] hands the dialog exactly three arguments. Location:
  `GUI/CooldownsTab.lua`, `Compat.lua`, `Tests/cooldowndraw_spec.lua`.
- **WoW Forever: clicking the Crafting tab raised ADDON_ACTION_BLOCKED for
  `CastSpellByName()` (in-game report, 2026-09-28), and the tab could not read
  or craft anything there.** `Engine:OpenProfession` opened a profession by
  casting it; the report's stack is the tab click, a hardware event, so Forever
  blocks that cast from addon code even on a click, where Classic Era allows it.
  And every read and craft went through the classic trade-skill globals
  (`GetTradeSkillLine` / `GetNumTradeSkills` / `GetTradeSkillInfo` /
  `DoTradeSkill`), which Forever does not have at all -- not in its source tree,
  not even as deprecation fallbacks. The engine now has a second path on
  `C_TradeSkillUI`, the API Forever's own Professions UI uses, taken only where
  the classic globals are absent (`addon:HasModernTradeSkillAPI()`):
  - **Open:** `C_TradeSkillUI.OpenTradeSkill(skillLineID)` on the profession's
    skill line, from the tab click, the dropdown and a Profit Planner jump.
    warcraft.wiki.gg marks it restricted with the hwevent tag only, so a click
    may call it. No Open button on Forever (operator, 2026-09-29: "you should
    not have added the button"). **UNRESOLVED:** a tab click still raised
    ADDON_ACTION_BLOCKED for `OpenTradeSkill()` on some clicks only (in game,
    2026-09-29). A secure button and a "use your profession book" prompt were
    both tried and removed the same day. Every attempt is now recorded
    (`Engine:_LogOpenAttempt`: trigger, skill line, the open base and child
    profession, first call of the session, calls in the same frame, combat,
    mouse button, whether Blizzard_Professions is loaded, the result, a stack)
    and paired with any `ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN`, which is announced
    in chat. `/togpm opendebug` prints the record. Peer Review's leading
    hypothesis (thread 4d8158c1): Blizzard's own callers skip OpenTradeSkill
    when that profession is already open, and the tab does not.
  - **Switching professions from the dropdown drew the old one** (in game,
    2026-09-29: the K window "pops up briefly, a flicker, then closes, and it
    doesn't change to the tradeskill i select"). A switch while a profession is
    open lands on `TRADE_SKILL_LIST_UPDATE` once the new data source is built,
    not on `TRADE_SKILL_SHOW` -- which is where Blizzard's own window switches,
    yielding while `IsDataSourceChanging()` (`Blizzard_ProfessionsFrame.lua`
    :138-161). The engine treated that update as a light refresh, so the tab
    kept the old profession. It now redraws the whole tab when the update shows
    a profession other than the one last drawn (`Engine._drawnProf`), and also
    listens for `TRADE_SKILL_DATA_SOURCE_CHANGED`. Every event is logged for
    `/togpm opendebug`.
  - **The K key could not open Blizzard's window after the tab had opened a
    profession** (in game, 2026-09-29). The tab's claim on the session hid that
    window on every show. On Forever a show of `ProfessionsFrame` that does not
    follow the tab's own open within `OWN_OPEN_WINDOW` (2 seconds: a margin I
    chose, not measured; the event log records the real gap) is now the player's
    choice: the window stays and the claim is dropped, as the WoW UI button
    does. Classic's frames keep the old rule. `Tests/pettraining_spec.lua` now
    loads the real `Compat.lua`, which the engine asks on every event.
  - **The dropdown always landed on the last profession tab** (in game,
    2026-09-29; the debug log showed every pick ending on Fishing, "Bait and
    Tackle"). When `ProfessionsFrame` goes from hidden to shown, each of its
    profession tabs that is not the open profession casts its own profession
    spell (`Blizzard_ProfessionsTemplates.lua:963-971`), each cast opening that
    profession, so the last tab wins. The takeover HID the frame, so every open
    from the tab re-showed it and set this off. On Forever the frame is now
    CLOAKED instead -- alpha 0 with mouse input off on it and every frame
    inside it, restored on reveal -- and stays shown, so a switch does not
    re-fire it. Its size is never touched: a first build also scaled it to 1%,
    and the revealed window came up far narrower than Blizzard's normal one
    with its Create bar off the edge (in game, compared against an untouched
    window), and a relayout call to correct that made it worse. The first open,
    which has to show it, asks for the profession a second time once the
    cascade is over. Operator's conditions (2026-09-29): K must show Blizzard's
    window -- the `TOGGLEPROFESSIONBOOK` keys are override-bound to reveal it
    while cloaked, since `ToggleProfessionsBook` would toggle the shown frame
    closed -- and both windows may be up at once: revealing it (K, or the WoW
    UI button) leaves TOGPM open. Closing TOGPM while cloaked closes Blizzard's
    window through its own `HideUIPanel`, ending the session. Not verified in
    game: all of it, including whether the second ask goes through inside the
    same click, and what Escape does with a cloaked frame.
  - **Read:** the open profession from `GetChildProfessionInfo`, falling back to
    `GetBaseProfessionInfo` when the child id is 0, as
    `Blizzard_Professions.lua:1665` does; learned recipes from `GetAllRecipeIDs`
    (falling back to `GetFilteredRecipeIDs`) plus `GetRecipeInfo`, grouped under
    `GetCategoryInfo` names; difficulty from `relativeDifficulty`; reagents from
    `GetRecipeSchematic`'s basic reagent slots with bag counts.
  - **Craft:** `C_TradeSkillUI.CraftRecipe(recipeID, count)`, as
    `Blizzard_ProfessionsTransaction.lua:352` does. The row index on this path
    is the recipe id.
  - **Other windows:** Forever's `ProfessionsFrame` joins `TradeSkillFrame` /
    `CraftFrame` in the foreign-window suppression and the TOGPM toggle button.
  Classic Era, TBC, Wrath, Cata and MoP have the classic globals and never take
  this path. Not verified in game: the cause of the intermittent block,
  whether Forever has `GetAllRecipeIDs`, and whether hiding
  `ProfessionsFrame` keeps the session open. Location:
  `Modules/Crafting/CraftingEngine.lua`, `Compat.lua`, `GUI/CraftingTab.lua`.
- **WoW Forever: a character's own recipes were never recorded or synced to the
  guild (known gap since v1.1.2).** `Scanner:OnTradeSkillEvent` returned early
  without the classic API. New `Scanner:ScanModernTradeSkillInto` records the
  learned recipe ids (spell ids, the key `addon.recipeDB` uses) through the same
  `MergeRecipesIntoGdb`, skill rank and cap included. It skips a linked or
  NPC-crafting session, and it never merges an empty list, which would strip
  every recipe from the character's crafter set while the data is still
  loading. Location: `Scanner.lua`, `Compat.lua`.
- **WoW Forever: switching professions stored one profession's recipes under
  the others.** In game (2026-09-29, debug log) every profession switched to
  scanned "16 recipes", the Blacksmithing count, and the result was broadcast:
  the list the client handed back did not follow the open profession.
  `Scanner:ScanModernTradeSkillInto` now skips while
  `C_TradeSkillUI.IsDataSourceChanging()` (as `Blizzard_ProfessionsFrame.lua`
  :142 does) and keeps only recipes that `GetTradeSkillLineForRecipe` places in
  the open base profession (`ProfessionsUtil.lua:79-82`); a recipe it cannot
  place is kept, as before. A character's wrongly stored recipes are replaced
  the next time each profession is opened and scanned, since a scan rewrites
  that character's whole set for the profession. Specs in
  `Tests/scanner_scan_spec.lua`. Location: `Scanner.lua`.
- **New specs** in `Tests/craftsuppress_spec.lua` for the Forever path: never
  opens through `OpenTradeSkill` and never casts, drops the claim when
  nothing opens, records each attempt (including one that raises), the list,
  the reagents, the craft
  call, and the classic path winning wherever both exist. The spec now loads
  the real `Compat.lua` rather than a copy of its check. `C_TradeSkillUI` is
  added to `.luacheckrc` and `.luarc.json`. The new `CraftUnsupportedClient`
  note (English only) is now shown only on a client with neither trade-skill
  API. The Scanner's Forever scan has no spec yet. Location:
  `Tests/craftsuppress_spec.lua`, `Locale/enUS.lua`.
- **Re-ticking every skill tier on the Professions tab never went back to
  "all tiers".** The toggle ended `self._selectedTiers = all and nil or sel`;
  in Lua `true and nil` is nil, so the expression always yields `sel`, and a
  player who unticked a tier and ticked it again was left on an explicit set
  that no longer grew with the client's tiers and persisted that way. Now an
  `if`. The same idiom in `Modules/CommTest.lua` stored the string "nil" as the
  send error on every successful probe (read only on failure, so never shown);
  fixed the same way. Found by the new `Tests/toolbar_spec.lua`. Location:
  `GUI/BrowserTab.lua`, `Modules/CommTest.lua`.
- **The Professions tab's crafter column re-joined the whole name list for
  every name it tried.** `fitCrafterText` now extends the string one name at a
  time. The cold draw on the reporter-scale database had gone from ~140 ms to
  676 ms against a 250 ms budget; it is 197 ms again. Location:
  `GUI/BrowserTab.lua`.

### Improvements

- **The spell helpers now use the namespaced API first on every client.**
  `addon.Spell.GetInfo` / `GetTexture` / `GetLink` tried the bare global first,
  for a test-only reason: the offline harness had no `C_Spell`. WoWAPITesting
  delivered it (a7675ce, with a WoW Forever build), and `C_Spell.GetSpellInfo`
  / `GetSpellTexture` / `GetSpellLink` / `GetSpellCooldown` are documented on
  Classic Era and Classic (Cata/MoP) as well as Forever, so every client now
  takes the same branch; the bare name is the fallback. `GetInfo`'s second
  return (rank) is nil on this path; no caller reads it. `addon.Spell.IsKnown`
  now asks `C_SpellBook.IsSpellInSpellBook` first too, and its comment was
  wrong: the bare `IsSpellKnown` is a deprecation fallback on Classic Era as
  well, not only on Forever (`Deprecated_SpellBook.lua:16` in the classic_era
  tree). The specs feed spells through the harness's `wow.spells` /
  `wow.knownSpells` instead of stubbing bare globals, and `Tests/compat_spec.lua`
  drops its hand-built `C_Spell` / `C_SpellBook` for the harness's, with a
  Forever case. `Tests/wowapi` moved to 0e90e7d. Location: `Compat.lua`,
  `Tests/compat_spec.lua`, `Tests/scanner_scan_spec.lua`,
  `Tests/scanner_cooldowns_spec.lua`, `Tests/scanner_names_spec.lua`,
  `Tests/recipedetails_spec.lua`.
- **The Professions tab's recipe list and shopping list are LibAceGUIWidgets
  RowLists (LAGW adoption step 5b).** The last two hand-built row pools in the
  addon. The recipe list was 35 raw frames over an AceGUI ScrollFrame, with its
  own header bar, index arithmetic and a container `LayoutFinished` hook that
  anchored the scroll to that header bar and the detail panel -- the hook
  behind v1.0.6's "the list is drawn over the game world after opening
  Settings". It is now a RowList on a host the tab owns for the session
  (`addon.GUI.ParkList`), anchored inside its own group only, with the header,
  hover highlight, selection tint (matched by recipe id, so it survives a
  guild-data rewarm), scroll memory (`ListScroll` key `browser`) and a [Bank]
  button column. The crafter column is fitted with the list's own cell width
  and measure (`fitCrafterText`, now pure), so the `WINDOW_RESIZED` repaint
  nudge is gone. The shopping list is a second RowList: a +/- expander per
  recipe with reagents, reagent rows indented under it, [Bank] / [AH] / "!" /
  [-] qty [+] / [x] as button columns, capped at its share of the tab in whole
  rows and scrolling inside. The tab lays out with Flow so the list and detail
  panel take the rest of its height. Removed: `BuildPool`, `DestroyPool`,
  `UpdateVirtualRows`, `EnsureHeaderBar`, `EnsureShoppingListScroll`,
  `DetachShoppingListPool` and the shopping list's `OnRelease` callback on the
  pooled InlineGroup. The row tooltip is unchanged, now
  `BrowserTab:ShowRowTooltip`. Not yet tried in game. Location:
  `GUI/BrowserTab.lua`, `Tests/browservirtual_spec.lua`,
  `Tests/browserdetail_spec.lua`, `Tests/mainwindow_spec.lua`,
  `Tests/tooltipwrapflag_spec.lua`.
- **The [Bank] request dialog is a LibAceGUIWidgets form dialog (LAGW adoption
  step 6, first part).** `addon.Bank.ShowRequestDialog` built its own frame,
  backdrop, close button, UIDropDownMenu banker picker and fixed heights (165,
  or 205 with the shop line). It is now `W:CreateFormDialog` (MINOR 36, TOGPM
  contract 6cf3b4e4): an item row, the library's dropdown box for the banker, a
  digits-only quantity; the stock line is the hint, "/ max N" a note under the
  quantity, TOGBank's shop line the body, and the dialog sizes itself to what
  shows. It opens where it did (below a given anchor, else beside the main
  window, else centred) through the dialog's own `SetAnchor`. The allowance,
  view-only, shop-order and Send logic is unchanged, and so are the field names
  the rest of the file reads. Not yet tried in game. Location: `Compat.lua`,
  `Tests/compat_spec.lua`.
- **Every tab's toolbar uses LibAceGUIWidgets controls, and the window's
  "don't redraw under the player's hands" check is the library's (LAGW
  adoption step 6).** The Professions, Cooldowns, Missing Recipes, Profit
  Planner and Crafting toolbars had 14 AceGUI Dropdowns, 4 AceGUI EditBoxes
  styled as search fields and 6 AceGUI CheckBoxes. They are now the library's
  dropdown box (single choice, or a tick-box menu that stays open with Select
  All / Clear All rows that act and close it), `LAGW-SearchBox` and
  `CreateCheckbox`, through three shared helpers in `GUI/SharedWidgets.lua`
  (`ToolbarDropdown`, `ToolbarSearch`, `ToolbarCheckbox`, plus `MenuItems`). The
  raw dropdown and check-box frames are built once per tab and parked in each
  draw's slot, so the redraw every guild sync causes creates none. A labelled
  control and its unlabelled neighbours share one height, so a row of them
  lines up. `MainWindow:Refresh` now asks `W:IsMenuOpenFor` (and redraws once,
  through `W:OnMenuClosed`, when the menu closes) and `W:IsInputFocusedIn`
  instead of walking AceGUI's global `AceGUI30Pullout<N>` frames -- which every
  AceGUI addon shares, and which once held this window's redraws forever on
  another addon's leaked pullout. Removed: `addon.GUI.IsAnyDropdownPulloutOpen`,
  `OffsetInputLabel`, `StyleSearchBox`, `IsAnySearchFocused`. Not yet tried in
  game. Location: `GUI/SharedWidgets.lua`, `GUI/MainWindow.lua`,
  `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`, `GUI/MissingRecipesTab.lua`,
  `GUI/AHProfitTab.lua`, `GUI/CraftingTab.lua`.
- **The hand-rolled list and pool helpers are gone (LAGW adoption step 7).**
  With every list a library RowList and every toolbar control the library's,
  nothing called them any more. Removed from `GUI/SharedWidgets.lua`:
  `addon.GUI.DetachPool`, `PersistentScroll` (`Acquire` / `Restore` / `Reset`
  and its LayoutFinished repair), `RowStripe` / `ApplyRowStripe`, the whole
  `addon.GUI.Sort` table (`SetIndicator`, `Indicator`, `Next`, `NextOrNone`,
  `ConfigureHeaderIcon`, `ConfigureCenteredHeaderIcon`), `LiftAboveSizers`,
  `MakeHeaderHoverGlow`, and `MakeColumnHeader`'s `justifyH` / `onClick` /
  `hoverGlow` options (its only caller, the Guild tab, passes none of them).
  The new `Tests/sharedwidgets_spec.lua` (16 cases) covers the paths nothing
  else drove, bringing `GUI/SharedWidgets.lua` to 100% line coverage (661/661).
  The Cooldowns group popup, the last `DetachPool` caller, is parented to
  UIParent for its whole life, so its release now just hides it and its
  click-outside overlay. `addon.GUI.ListScroll` keeps its store in the same
  `db.char.frames.scrollTabs` table. The specs for the removed helpers
  (`gui_pool_spec`, `gui_scroll_spec`, `bottomrow_spec`) are rewritten or
  dropped; `gui_scroll_spec` now specs `ListScroll`. Location:
  `GUI/SharedWidgets.lua`, `GUI/CooldownsTab.lua`.
- **The last hand-built row lists are library RowLists (finishing the
  LibAceGUIWidgets adoption).** Three panels still drew their rows from
  their own frame pools, and each is now a RowList, like every other list in
  the addon:
  - **Professions tab, recipe details:** the panel's own ScrollFrame, slider,
    reagent-row pool and crafter-row pool are gone. Reagents and Known By are
    one list under the header and shopping controls, with the two headings as
    the library's group-heading rows. The list scrolls itself. Reagent counts
    read the shopping-list quantity when drawn, so +/- restates them with a
    refresh. The crafter right-click whisper goes through the list's click
    handler.
  - **Crafting tab, reagents:** the fixed pool of 12 reagent rows and the
    hand-placed "Reagents" / "Cost" labels are replaced by a list whose own
    header carries both headings and their tooltips. The list sizes itself to
    its rows (`fitContent`), and the panel's auto-height reads that. The
    header bar moves the first reagent row down 2 px.
  - **Cooldowns, the group popup:** its pooled rows (name, reagent, [AH],
    [Bank], mail) are a list whose columns switch with `SetColumns` between a
    transmute group and a plain one. The reagent's white/grey is now a colour
    code in the cell rather than a font colour. The popup moves from TOOLTIP
    strata to the main window's FULLSCREEN_DIALOG, with a frame level 100 above
    the window's set on every open, so tooltips draw above it without the old
    frame-level bump. (A first cut set the strata alone and the popup opened
    behind the window, in game 2026-10-01.) The Crafting tab's "Missing
    Materials" label sits inside the reagent list's header bar, right-aligned
    and centred on it (in game it floated above the bar and ran past its end).
  None of it has been tried in game. New specs: the Crafting reagent list
  (7 cases in `craftingtab_draw_spec`), the popup's colours and mail icon, and
  the Known By whisper. Four `browserdetail_spec` and three
  `cooldowndraw_spec` cases that read the old frames now read the list's rows
  and cells instead (test changes approved by the operator 2026-09-30).
  Location: `GUI/BrowserTab.lua`,
  `GUI/CraftingTab.lua`, `GUI/CooldownsTab.lua`,
  `Tests/browserdetail_spec.lua`, `Tests/craftingtab_draw_spec.lua`,
  `Tests/cooldowndraw_spec.lua`.
- **The [Bank] dialog's item keeps hold-to-compare and the chat-link click.**
  Moving the dialog onto the library's form dialog lost both: the library's
  item row drew its own tooltip and click. LibAceGUIWidgets MINOR 39 (TOGPM
  contract 1d7a76ba) lets the row take the consumer's `onEnter` / `onLeave` /
  `onClick`, and the dialog now passes TOGPM's own `ItemLink.SetItem` /
  `EndHover` / `Click`. Against an older library the fields are ignored and
  the built-in hover and click stay. Not yet tried in game. Location:
  `Compat.lua`, `Tests/compat_spec.lua`.
- **A spec corrupted AceGUI's shared widget pool for every file after it.**
  `settingsbleed_spec`'s "never re-anchors" case released the Professions list
  section while it was still listed in its TabGroup's children, so the window's
  later close released that pooled widget a second time. A TabGroup went back
  to the pool with a nil child, and every later spec file's Professions draw
  died in `ReleaseChildren` -- the seven `toolbar_spec` failures that appeared
  only in a full run. The case now takes the section out of the list, as
  AceGUI's own `ReleaseChildren` does. No production code releases a child on
  its own (only `MainWindow` releases, and only the root window).
  `toolbar_spec` now names the error when the Professions draw fails, instead
  of failing on a missing toolbar. Location: `Tests/settingsbleed_spec.lua`,
  `Tests/toolbar_spec.lua`.
- **The offline suite no longer keeps every reload of every tab alive
  (WoWAPITesting thread 83f92459).** Its heap climbed to 377-720 MB and ~85%
  of a 321 s median run was garbage collection. The new
  `Tests/reloadleak_spec.lua` reloads each tab and asserts the old copy is
  collected, printing the reference chain when it is not; five of six were
  held. Two holders, both in the test env: containers `env.drawTab` drew were
  never released, so AceGUI's `_G`-named frames kept the tabs' callbacks; and
  each module reload re-registered on the addon's, AceEvent's and
  LibGuildRoster's callback registries under its own (new) owner key. The env
  now releases drawn containers at each install (collecting every failure and
  raising them together at the end), re-shows a pooled container before
  drawing into it, and drops a replaced module's registrations. Full suite
  1676/0 in 219 s; the heap still ended near 334 MB. A second pass extended
  the spec to every module and found the third holder: Scanner,
  CraftingEngine, MainWindow and MinimapButton `hooksecurefunc` the addon's
  `OnEnable` (Scanner also `OnPlayerEnteringWorld`) at load -- once per
  session in game -- and each spec file's reload wrapped the previous wrapper,
  keeping every older copy alive down the chain. Fixed first with a layer in
  the env, then moved into the harness on TOGPM's request (pin 515873b: a hook
  re-made from the same source line after a reset replaces the earlier one)
  and the env layer deleted; the leak spec now resets between its two loads,
  as between two spec files. 16 module cases added, all collected. Two more found by the full run: AHScanner's
  LibItemDB callback (the env's reload cleanup now covers LibItemDB's
  registry, and the leak spec loads the real LibItemDB), and a reloaded
  `GUI/MinimapButton.lua` got nil from `LDB:NewDataObject` for its own,
  already-held name, so the next `OnEnable` handed LibDBIcon nothing; the file
  now reuses the existing object (in game it loads once, so nothing a player
  sees changes). Full suite 1700/0.
  A spec use of a container after the env released it is NOT guarded: AceGUI's
  pool is private to the library, so a released widget cannot be marked
  without breaking its next owner. `tooltipwrapflag_spec`'s floor comments now
  list each file's remaining tooltip calls. Harness pin 0e90e7d -> 515873b.
  `docs/AUDIT.md` and `Tests/HARNESS_CONTRACT.md` are deleted; findings and
  requests travel through writ's inbox, and git history keeps both boards.
  Location: `Tests/env_togpm.lua`, `Tests/reloadleak_spec.lua`,
  `Tests/tooltipwrapflag_spec.lua`, `CLAUDE.md`.
- **The offline suite runs one full garbage collection per spec file, not per
  example (WoWAPITesting thread 48754b3d).** Its telemetry put the suite at a
  251 s median, the slowest in the fleet, with 89% of example time inside the
  reset's full collections. The harness reset already ran exactly one per
  example, after the env's own release, so its opt-in deferral alone would
  save nothing; the env now turns it on (`wow.deferCollection(true)`) and calls
  `wow.collect()` the first time each spec file installs. Known cost, the
  harness's: inside one spec file, a frame an earlier example discarded is
  still alive and still hears events until the next file. `reloadleak_spec`
  collects for itself and is unaffected. Full suite 1712/0; the whole
  background run, agent overhead included, took 64 s against 206-331 s for
  the day's earlier runs. Location: `Tests/env_togpm.lua`.

## [v1.1.2] (2026-09-27) - WoW Forever support, Craft All stops tripping a blocked action, the Craft button no longer protects the whole window, and LibDBIcon becomes a dependency

### Bug Fixes

- **The shopping-list "Ready to craft" alert fired only for cooldown crafts,
  and it rewrote the player's crafter-online choices.** `CheckAlerts` read the
  reagent from `addon:GetCooldownData()`, so a normal recipe on the list never
  alerted, although every entry the Professions tab adds carries the recipe's
  full reagent list (the one the Reagent Tracker sums). It also latched into
  `db.char.shoppingAlerts`, which is the per-recipe opt-in for the
  crafter-online alert (the "!" on a shopping-list row, read by
  `OnCrafterCameOnline`): a ready alert, or logging in with the reagents
  already in the bags, switched that recipe's crafter alert on, and running
  out switched a real opt-in off. The alert now checks every reagent on the
  entry (falling back to the cooldown catalogue for an entry with none), and
  its latch is a module-local table re-armed at login. A multi-reagent recipe
  prints the new `AlertReadyAllFormat` (English only; other clients fall back
  to it). New specs in `Tests/reagentwatch_spec.lua`; the opt-in spec was not
  run against the old code. Location: `Modules/ReagentWatch.lua`,
  `Locale/enUS.lua`.
- **WoW Forever: opening a profession would have scanned into a nil call.**
  Forever reaches profession data through `C_TradeSkillUI`, and whether it
  keeps `GetTradeSkillLine` / `GetNumTradeSkills` / `GetTradeSkillInfo` is not
  verified. New `addon:HasClassicTradeSkillAPI()` checks for all three at call
  time; the Scanner's and the Crafting engine's trade-skill handlers return
  early without them, so on Forever the Crafting tab shows its "open a
  profession" prompt instead of erroring. Known gap: no Forever recipe scan is
  built, so Forever characters contribute no recipes yet (the cooldown scan is
  separate and runs). Location: `Compat.lua`, `Scanner.lua`,
  `Modules/Crafting/CraftingEngine.lua`.
- **The Crafting quantity box overwrote what the player was typing on every bag
  update.** `RefreshDetail` set the stepper's value on every refresh; it now
  sets it only when the quantity actually changed and otherwise uses the
  library's non-forcing `Refresh`. Location: `GUI/CraftingTab.lua`.
- **A right-click on a Crafting queue row's [x] removed the entry.** The
  RowList button column fires on any button; the remove handler now acts only
  on a left click, as the hand-built queue did. Location: `GUI/CraftingTab.lua`.
- **The addon's name in the game's AddOns list used a broken grey colour code
  in every TOC.** All six titles now read
  `|cffFF8000TOG Profession Master|r |cff999999<version>|r` (brand orange,
  grey version tag), and the Cataclysm TOC's tag is spelled out (DeltaSync's
  fleet request). Not checked in the AddOns list. Location: all six TOCs.

- **WoW Forever: an error at login, and the scanner never finished starting
  (in-game report).** `Scanner:Init` registered `TRADE_SKILL_UPDATE`, which
  Forever does not have (its `TradeSkillUIDocumentation.lua` declares
  `TRADE_SKILL_LIST_UPDATE` instead). `RegisterEvent` raises on an unknown
  name, so everything after it in Init -- the login scans, the broadcast
  timers, the trainer and learned-recipe events -- was never set up. The
  events a client may lack (`TRADE_SKILL_UPDATE`, `TRADE_SKILL_LIST_UPDATE`,
  `CRAFT_SHOW`, `CRAFT_UPDATE`, `NEW_RECIPE_LEARNED`) now go through one
  `tryRegister` that skips an unknown name, and `TRADE_SKILL_LIST_UPDATE` is
  registered where it exists. Every other event Init registers is declared in
  Forever's API docs. `CraftingEngine:Init` had the same fault on its own event
  frame (`TRADE_SKILL_UPDATE`, and the `CRAFT_*` trio, none in Forever's docs)
  and now registers them the same way; `TRADE_SKILL_LIST_UPDATE` is handled as
  an update there too. Every other event the addon registers by name is
  declared in Forever's API docs. Not verified in a Forever client; whether the
  classic-style profession scan itself works on Forever is also not verified.
  Location: `Scanner.lua`, `Modules/Crafting/CraftingEngine.lua`.
- **WoW Forever: "bad argument #2 to HookScript" at every login (in-game
  report).** Forever's tooltips have no `OnTooltipSetItem` script (the modern
  engine replaced it with `TooltipDataProcessor`, which the same function
  already registers), and `HookScript` raises on a script a frame lacks. The
  tooltip hooks now go on only where `HasScript` says the frame has them.
  `Tests/tooltiphooks_spec.lua`'s fake tooltip now raises exactly as a real
  frame does and a new spec covers a tooltip with no `OnTooltipSetItem`.
  Location:
  `Tooltip.lua`.
- **WoW Forever: hovering a quest reward raised "attempt to call a nil value"
  from the tooltip (in-game report).** Forever's `GetItem` comes from
  `GameTooltipDataMixin`, which not every tooltip handed to the
  `TooltipDataProcessor` post-call carries. All four link reads now go
  through `TooltipLink`, which uses `GetItem` where it exists and
  `TooltipUtil.GetDisplayedItem` (that mixin's own implementation) otherwise.
  `tooltip_spec` and `tooltiphooks_spec` pass (33/0); not verified in a
  Forever client. Location: `Tooltip.lua`.
- **WoW Forever: the cooldown scan failed at every login with "attempt to call a
  nil value" (in-game report).** Forever has no bare `GetSpellCooldown`
  (`11_0_0_SpellBookAPITransitionGuide.lua:53` maps it to
  `C_Spell.GetSpellCooldown`, which answers one table), and its `IsSpellKnown`
  is only an off-by-default deprecation fallback. New `addon.Spell.GetCooldown`
  answers the classic `start, duration, enabled, modRate` from either API, and
  `addon.Spell.IsKnown` falls back to `C_SpellBook.IsSpellInSpellBook` exactly
  as Forever's own fallback does. All seven call sites use them (the cooldown
  scan, specialization detection, `/togpm transmutedebug`). Specs in
  `Tests/compat_spec.lua`. Location: `Compat.lua`, `Scanner.lua`,
  `TOGProfessionMaster.lua`.
- **WoW Forever: the Guild tab failed to open with "attempt to call a nil value"
  (in-game report).** Forever has no bare `GetSpellInfo` either, and its
  transition guide also drops the bare `GetSpellTexture` and `GetSpellLink`.
  New `addon.Spell.GetInfo` / `GetTexture` / `GetLink` use the bare function
  where it exists (the real one on the classic clients) and otherwise
  `C_Spell`'s, with `GetInfo` unpacking its `SpellInfo` table into the classic
  `name, rank, icon, castTime, minRange, maxRange, spellID` list. Every call in
  the addon now goes through them -- the Guild, Cooldowns, Missing Recipes,
  Crafting, Profit Planner, Professions and shopping-list code, the scanner,
  the recipe gate and reagent alerts -- so no other tab hits the same error.
  Specs in `Tests/compat_spec.lua`. After these five Forever fixes the operator
  reported no further errors in a Forever client (2026-09-27); nothing beyond
  logging in and opening the tabs has been exercised there. Known gap: `GetSpellBookItemInfo` / `GetNumSpellTabs` are also gone on
  Forever; the spellbook name cache is guarded and simply stays empty there.
- **A recipe learned from a pattern stayed on the Missing Recipes tab until the
  profession window was opened (player report).** Only the trade-skill and craft
  scans write the character's own crafter set, and they run only while that
  window is open. A pattern, plan or formula read from the bag learned the recipe
  with the window closed, so nothing recorded it. Two new listeners now do:
  `NEW_RECIPE_LEARNED(recipeID)`, which Classic Era's API docs declare but which
  is not confirmed to fire for profession recipes, and the
  `ERR_LEARN_RECIPE_S` system message ("You have learned how to create a new
  item: %s."). The message is matched against the client's own localised string
  and the name is looked up only in the character's own professions. Both go
  through the new `Scanner:RecordLearnedRecipe`, which adds the one recipe,
  stamps the scan time, invalidates the profession hash, refreshes the tabs and
  schedules the broadcast. A spell-known check was ruled out because
  `IsSpellKnown` answers false for trade-skill spells on Classic Era (DATA-004).
  Fixed for recipes whose learn message names them; Enchanting formulas (the
  Craft window) are not verified, and neither is whether the message's name is
  the recipe's or the crafted item's. Peer Review (thread dd630106) found
  Blizzard's own Era UI registers `NEW_RECIPE_LEARNED` only for Engraving, so
  the chat message is the real path and the event is a bonus. Not yet seen in
  game. Location: `Scanner.lua`, `Tests/scanner_learn_spec.lua`.
- **Craft All raised ADDON_ACTION_BLOCKED "DoTradeSkill()" as soon as the
  first recipe finished.** `_OnCraftSuccess` chained `CraftNext` through a
  `C_Timer` from `UNIT_SPELLCAST_SUCCEEDED`, but `DoTradeSkill` only runs from
  a hardware event, so the client blocked the second recipe. Craft All now
  crafts the top eligible entry's full batch and ends the run. When the batch
  finishes and more is craftable, it prints `CraftAllNextNeedsClick` telling the
  player to click again. `CraftAll` also clears `_craftAll` when no batch
  started (nothing eligible, or the Enchanting hand-off). Before, a later
  unrelated batch would finish "inside" the run and print the prompt. The
  tooltip (`CraftCraftAllDesc`) says a click is needed per recipe. Location:
  `Modules/Crafting/CraftQueue.lua`, `Locale/enUS.lua`.
- **Closing the window in combat raised ADDON_ACTION_BLOCKED "Frame:Hide()"
  (blamed on Ace3).** The secure `TOGPMCraftButton` was a child of the
  Crafting detail panel. A frame with a secure child is protected, and so is
  every ancestor, so the whole AceGUI window became protected. The pooled frame
  could also carry that protection to the next addon given it. The button now
  lives on `TOGPMCraftButtonHolder`, which is parented to `UIParent` and not
  anchored to the panel either. Peer Review (thread 008cd6d5) quoted the wiki:
  protection also carries to frames a secure frame is anchored to.
  `RegisterStateDriver(holder, "visibility", "[combat] hide; show")` hides it
  for combat. New `CraftingTab:SyncCraftButton` places it at the panel's
  screen position, strata and scale, out of combat only, and re-runs on panel
  show/hide, on `PLAYER_REGEN_ENABLED`, and from an `OnUpdate` watcher that
  runs only while the button is wanted and follows window drags and scale
  changes. The stepper row (-, MAX, +) is anchored to the panel instead of the
  button. The button stays secure because Enchanting's `DoCraft` is protected.
  Location: `GUI/CraftingTab.lua`.
- **Sister-guild data pulls were refused for every legitimate member once a
  sister roster was held.** The anti-spoof check called
  `IsInGuildScoped(name, guildKey)`, but the library's signature is
  `(guildKey, name)`, so identity always came back false. The gate moved into
  `Scanner:SisterPullGate(sender, baseline)`, which returns
  `(consentOk, identityOk)` and passes the arguments in the right order.
  Location: `Scanner.lua`.
- **Placeholder skill tiers were shown and filtered on as real thresholds.**
  ProfessionDB's rule: when `requiredSkill` is absent and `difficulty[1] == 1`,
  the tiers are unanchored placeholders. New `addon.IsUnanchoredDifficulty` and
  `addon.RecipeLearnSkill` apply that rule. `FormatSkillTiers` shows "-" for
  those recipes. The Browser tier filter and the Missing Recipes "Can learn
  now" gate treat them as unknown and keep the row. Location:
  `TOGProfessionMaster.lua`, `Modules/Crafting/CraftingEngine.lua`,
  `GUI/BrowserTab.lua`, `GUI/MissingRecipesTab.lua`.
- **The Missing Reagents [Bank] button sent requests with no item name.** It
  passed `entry.name` / `entry.link`, but `BuildReagentList` entries carry
  `itemName` and no link, so the dialog always got `nil` for both. The name and
  link are now resolved with `addon.Item.GetInfo(itemId)` at click time.
  Location: `GUI/ShoppingListTab.lua`. NOTE, found later the same day: nothing
  in the shipped addon draws `ShoppingListTab` -- `MainWindow:DrawTab` has no
  branch for it and `getTabDefs` lists no such tab -- so this fix, and the
  Reagent Watch panel in the same file, cannot be reached in game. The player
  notes no longer list it.
- **The Professions tab leaked three frames on every redraw.** `Draw` created a
  new column-header bar and two tooltip hit frames each time and dropped them on
  release. WoW never frees a frame, and `Draw` re-runs on every
  `GUILD_DATA_UPDATED`. New `BrowserTab:EnsureHeaderBar` creates them once, and
  `Draw` re-parents and re-anchors them, like `_detailOuter`. Location:
  `GUI/BrowserTab.lua`.
- **The Cooldowns tab leaked frames on every refresh and every popup open.**
  `DrawRow` created up to 11 raw frames per row, plus their textures and font
  strings, and dropped them on release. The transmute popup built a new shell,
  click-outside overlay and ~6 frames per row on every open. WoW frees neither
  frames nor regions. Each row now takes a kit (`NewRowKit`: every frame and
  region a row can use, built once) from a free list and returns it on release.
  Each element keeps its role, and whatever a row sets conditionally (the spec
  icon and its hover, the group row's click) is reset. `ReleaseRowKit` drops
  the reagent label's entry from `reagentTints`, so a kit sitting in the free
  list is no longer recoloured on every `BAG_UPDATE`. The popup keeps one shell
  (`_popupShell`) and one row slot per line (`NewPopupRow`), with unused slots
  hidden. A per-kit / per-open generation stops a late item-load callback
  writing into a kit or row that has moved on. Location: `GUI/CooldownsTab.lua`.
  Later in this release the rows themselves moved to a RowList (see
  Improvements), which retired the kits; the popup's shell and row-slot reuse
  stands.
- **The Scan AH button's tooltip never appeared while it was disabled**, which
  is whenever the Auction House is closed. A disabled Button fires no OnEnter
  unless `SetMotionScriptsWhileDisabled(true)` is set; Blizzard's own
  `UIButtonMixin:SetDisabledTooltip` does the same. `MakeScanAHButton` now sets
  it, and resets it in its `OnRelease` because the AceGUI frame is pooled.
  Location: `GUI/SharedWidgets.lua`.

### Improvements

- **The never-shown Shopping List tab and its Reagent Watch list are deleted as
  dead code.** `MainWindow` has no tab for `GUI/ShoppingListTab.lua` and has
  not drawn it since the shopping list moved into the Professions tab (v0.0.15
  era), so its Reagent Watch panel -- the only way to add an item to
  `db.char.reagentWatch` -- could not be reached in game. Removed: the file
  (from all six TOCs), `ReagentWatch`'s `Watch` / `Unwatch` / `IsWatching` /
  `GetWatchedItems`, the `reagentWatch` default, and
  `Tests/shoppinglist_spec.lua`; `PLAYER_LOGIN` drops any saved
  `reagentWatch` table once. Kept: the bag/bank/mail counts, the
  `REAGENT_WATCH_UPDATED` refresh the Cooldowns and Crafting tabs listen for,
  and the shopping-list alert. `Tests/shoppingbank_spec.lua` keeps only its
  `addon.Bank.ShowRequestDialog` cases; the specs that loaded or listed the
  file no longer do. The watch panel's locale strings are left in the 15
  locale files, unused. Suite 1615/0. Also stripped four leftover
  `writ-cannot:` gate markers from spec comments. Location:
  `Modules/ReagentWatch.lua`, `TOGProfessionMaster.lua`, all six TOCs, `Tests/`.
- **The Missing Recipes help told players to click a "+" that does not
  exist.** Its "Row actions" line said "+" adds the scroll to your Reagent
  Watch; the tab has no such button (and the watch list is gone, above). It
  now describes the row's real [Bank] and [AH] buttons. Location:
  `GUI/MainWindow.lua`.
- **LibDBIcon-1.0 is a required dependency; the embedded copies are gone.**
  `libs/LibDBIcon-1.0.lua` and `libs/LibDataBroker-1.1.lua` are deleted, all
  five TOCs list `LibDBIcon-1.0` in `## Dependencies`, and `.pkgmeta` adds
  `libdbicon-1-0` to `required-dependencies`.
- **WoW Forever support, with LibDBIcon embedded there only (temporary).** New
  `TOGProfessionMaster_Camelot.toc` (Interface 16001). LibDBIcon-1.0 is not
  yet published for Forever, so that TOC alone loads
  `Libs/LibDataBroker-1.1/LibDataBroker-1.1.lua` then
  `Libs/LibDBIcon-1.0/LibDBIcon-1.0.lua` (byte-for-byte copies of the
  standalone v12.0.3: MINOR 4 and 56) before any addon code, and lists
  LibDBIcon-1.0 under `## OptionalDeps` instead of `## Dependencies`, so a
  standalone copy still wins when a player has one. The other five TOCs are
  unchanged. `Tests/loadorder_spec.lua` pins it. To undo once LibDBIcon ships
  for Forever: delete the two TOC lines and both `Libs` folders, move
  LibDBIcon-1.0 back into `_Camelot`'s `## Dependencies`, and empty
  `FOREVER_EMBEDS` in that spec. Not tested in a Forever client.
- **Specs.** New `Tests/skilltiers_spec.lua` covers the unanchored-tier rule.
  `Tests/craftingtab_draw_spec.lua` checks that the Craft button's only anchor
  is the holder, that it lands at the panel's spot, and that it follows the
  panel when the panel moves. `Tests/craftqueue_spec.lua` checks the Craft All
  run end and prompt. `Tests/sisterguild_spec.lua` checks the pull gate's
  argument order. `Tests/shoppingbank_spec.lua` clicks the Missing Reagents
  [Bank] button and checks the dialog's name and link. `Tests/gui_draw_spec.lua`
  checks that the Professions header bar is the same frame across redraws, and
  that the disabled Scan AH button shows its tooltip and releases a clean frame
  (red with the flag removed); that a Cooldowns redraw creates no frames and
  returns every kit (red with the free list bypassed); and that a reused kit
  keeps no click, reagent column, mail button or bank item from its previous
  row. `Tests/cooldowndraw_spec.lua` checks that reopening the popup builds no
  frames, and its one-mail-button spec now counts SHOWN buttons, since pooled
  row slots own hidden ones. `Tests/tooltiphooks_spec.lua` now counts only `Show` hooks,
  because the Ace lifecycle's own `hooksecurefunc` calls at `PLAYER_LOGIN` were
  inflating the count. The harness pin moved from 82eb99e to 7008976 in its own
  commit, then to f7742d1: on 7008976 the full suite ran past ten minutes
  without finishing while every spec file passed alone. The harness named
  d77ed4f (its reset now drops the old UIParent's children, a ~5x slowdown
  in one process) as the likely cause; the commits were not bisected.
  Whole suite 1639/0 on f7742d1.
- **LibAceGUIWidgets-1.0 is a required dependency (MINOR 36), and the window
  code it replaces is gone (adoption in progress).** All five TOCs and
  `.pkgmeta` list it; `addon.W` holds it when MINOR >= 36. Moved to the library
  so far:
  - `addon.GUI.AttachTooltip` and `addon.AceGUIFrameScripts` are pass-throughs
    to `AttachWidgetTooltip` / `WidgetFrameScripts`. The old tooltip helper
    enabled the mouse on a pooled Dropdown/EditBox frame and never turned it
    off; the library restores it. The label-offset, search-box, header-glow and
    sort-icon cleanups ride `W:OnWidgetRelease`, so none of them takes the
    widget's one `OnRelease` callback; the sort-icon cleanup that was copied into
    the AH Profit and Cooldowns tabs now lives once in the icon helper.
  - Main window: `PersistWindow` + `SetWindowProfile` (the resizable tabs share
    one profile; the old `browserWidth`/`browserHeight` move into it once),
    `SetWindowScale`, `SetWindowOpacity` (re-applied after each tab draw, and
    now reaching the tab panes too), `DressBottomRow` for the help and gear
    icons (help tooltip `tipMinWidth` 280), and `EscapeLayer` for Escape
    (popup first, then the window). Behaviour change: closing the window now
    also closes the [Bank] request dialog and the Cooldowns popup; the dialog
    used to outlive the window it came from. The window stays clamped to the
    screen while open (`PersistWindow` clamps only on restore), and the pooled
    frame's own clamp setting is put back on release. The `OnSizeChanged` resize hook was a
    `HookScript` on the pooled frame, added again on every open and never
    removable; it is now a `WidgetFrameScripts` script restored on Release.
    The gear's proxy-clearing workaround is gone: the options panel is an
    AceConfigDialog window, and the start of its `Open` wraps
    `CloseSpecialWindows` rather than calling it (Ace3
    `AceConfigDialog-3.0.lua:1853-1860`; the rest of `Open` not read, and not
    yet tried in game). A resizable profile's size is saved on Release by the
    library itself since MINOR 36 (LibAceGUIWidgets thread 7481d3a5); the
    `MainWindow:_SaveResizableSize` stand-in written earlier in this release
    is removed.
  - The Cooldowns group popup is placed by `AnchorPopup`;
    `addon.Tooltip.AnchorFrame` and its four specs are removed.
  - The crafter-online edge flash is `W:FlashScreen` (four flat edge bars in
    place of the low-health texture). New `Tests/crafteralert_spec.lua`.
  - The Reagent Tracker is a RowList: cropped icons, `hoverHighlight`, a
    `[Bank]` button column (`show`/`text`/`tip`, with the per-banker lines from
    the new `addon.Bank.StatusText`), and `fitContent` sizing the window. New
    specs in `Tests/reagenttracker_spec.lua`.
  - The Guild tab's profession -> specialisation -> member tree is
    `CreateExpandableList`, built once per session and parked in each draw's
    fill-height group (`AttachRawFrames` hands it back on release). A toggle
    re-lays the list instead of redrawing the tab, and the expand state now
    survives a guild-data refresh. The tab's scroll position is no longer saved
    across a /reload (the list scrolls itself; it was `PersistentScroll`).
    `BuildTree` specs in `Tests/guildtab_spec.lua`.
  - The Profit Planner's rows are a RowList, built once per session on a host
    the tab owns and parked in each draw's group (new `addon.GUI.ParkList`,
    because `RowList:New` hooks its parent's scripts for good and must never be
    given a pooled AceGUI frame). The list draws the headers, sort arrow,
    banding, hover highlight and scrollbar; it is `externalSort`, so `SortRows`
    still orders the rows (source by its label, ties by recipe). The raw
    36-row pool, the hand-built header bar, the scrollbar `OnValueChanged`
    swap and a `scroll.LayoutFinished` override on a pooled ScrollFrame are
    gone. Each subtab's scroll position is kept in rows by the new
    `addon.GUI.ListScroll`. The row tooltip now goes through
    `addon.Tooltip.Owner`, so it opens above a row in the lower half of the
    screen instead of always below. Specs in `Tests/gui_draw_spec.lua`;
    `env.drawTab` now anchors its container, since nothing inside an
    unanchored one had a real height.
  - Missing Recipes is a RowList the same way: `externalSort` over the
    existing `SortList`, `[Bank]` and `[AH]` as button columns (`show` /
    `text` / `tip`; the scan's `onRefresh` just repaints the list), and a row
    tooltip that also names the selected profession for the recipe block in a
    single-profession view (it passed nil before). Gone: the 35-row pool,
    `UpdateVirtualRows`, the hand-built header, `AnchorAll`, and two
    overrides on pooled AceGUI widgets -- the result ScrollFrame's
    `LayoutFinished` and the sub-tab TabGroup's, which is now AceGUI's own
    `SetAutoAdjustHeight(false)` (reset by AceGUI on release). Behaviour
    change: the "12 Missing Recipes" count moved from the first column's
    header to the window's status bar, as the Profit Planner's row count
    already is, because a header whose text changes on every search would
    rebuild the list's header and every row's cells. Specs in
    `Tests/gui_draw_spec.lua`, including the row tooltip driven for real.
  - Cooldowns is a RowList too, which replaces the row kits added earlier in
    this release (`NewRowKit` / `AcquireRowKit` / `DrawRow`), the
    `ComputeCol2InnerWidths` width budget and its specs, the hand-built
    headers, the ScrollFrame and the per-row AceGUI SimpleGroups. Each part of
    the old row is a column: the TBC/Wrath spec-bonus icon, the character
    (right-click anywhere on a row still whispers), the cooldown icon, the name
    as a button cell (`[+]` on a group row, a left click opens the popup under
    it), the reagent (white or grey by bag stock, repainted on
    `REAGENT_WATCH_UPDATED`, left click links it), then `[AH]`, `[Bank]`, mail
    and the "!" alarm as button columns, and the time. The reagent-tint
    registry is gone; a cold reagent name or icon asks the client once and
    repaints the list when it answers. The group popup is unchanged. The
    Cooldowns cold draw on the reporter's saved database fell from 266-407 ms
    (over its 250 ms budget on this machine) to 25 ms. `cooldowndraw_spec`'s
    27 specs, which assert on the drawn text, colours and the popup click,
    pass against the new list unchanged; the two kit specs in
    `gui_draw_spec` are now a no-new-frames-on-redraw spec and a pooled-row
    spec, and the name column's 80 px floor is pinned from the declared
    widths. `env.drawTab` now gives its container `SetAutoAdjustHeight(false)`
    before its size, as the window's all-sides-anchored TabGroup behaves:
    the harness fires `OnSizeChanged` synchronously and an empty auto-height
    SimpleGroup shrank itself back to 0.
  - Crafting: the recipe list is a RowList with the profession's category
    rows as group headers (`sortCycle = "three"` gives the third header click
    back to the tree), the queue is a reorderable RowList handing drops to
    `CraftQueue:Move`, the panels sit in a `NewDockLayout` the tab owns for
    the session (no more `container.LayoutFinished` or scroll `LayoutFinished`
    overrides, no `DetachPool`), the quantity box is `CreateStepper`, and the
    Craft button is `CreateSecureActionButton`, built lazily because the
    factory refuses in combat. The Profit Planner jump now uses
    `ScrollToEntry(..., { context = 2, ifNeeded = true })`, and
    `Tests/craftscroll_spec.lua` drives it end to end instead of pinning the
    retired `ScrollToRow` arithmetic. Suite 1624/0 at that point; not run in
    game.
  - The Professions list, the Bank dialog and the toolbars are still
    hand-rolled.

  Location: `TOGProfessionMaster.lua`, `Compat.lua`, `GUI/MainWindow.lua`,
  `GUI/SharedWidgets.lua`, `GUI/CooldownsTab.lua`, `GUI/AHProfitTab.lua`,
  `GUI/ReagentTracker.lua`, all five TOCs, `.pkgmeta`, `Tests/env_togpm.lua`.
- **26 weak spec assertions fixed** (Writ's peer review, thread feed68df):
  `is_nil` on a literal key now names its key once, shared by the setup and the
  assertion, with a positive assertion first where the key could have been
  absent. `Tests/pricefacade_spec.lua` now seeds the orphaned `ahPrices` store,
  so its removal is exercised.

---

## [v1.1.1] (2026-09-16) - The [Bank] request dialog follows TOGBank's enforced request limit and places shop orders

### Bug Fixes

- **The [Bank] dialog offered more than TOGBank would accept, then blamed
  syncing.** TOGBank's `Guild:AddRequest` now ENFORCES the officer's maximum
  request % (its SETTINGS-CANON-001, peer-review thread 17a1f2c9): per bank,
  less the requester's OPEN orders of that item from that bank. Our dialog
  capped at that percent of the WHOLE GUILD's stock and ignored open orders, so
  with Abe holding 10 and Zed 30 at 50% it offered 20 from Abe, where TOGBank
  allows 5 (fewer with orders open), and Send printed "Request failed. Check
  that TOGBankClassic is synced." in place of the reason. The ceiling is now
  `TOGBankClassic_Guild:RequestAllowance` for the selected banker, recomputed
  when the banker dropdown changes; an order over it is refused in the dialog
  with TOGBank's own `RequestLimitText` sentence; and any refusal from
  `AddRequest` (limit, ordering closed, not for sale) prints the sentence it
  returned. At 100% the ceiling is that banker's stock. Against a TOGBank
  without `RequestAllowance` the old whole-guild percent is kept, since nothing
  there enforces one. New `addon.Bank.RequestAllowance`. Location: `Compat.lua`.
- **Every [Bank] order was refused while TOGBank's shop was selling.**
  `AddRequest` refuses an order not marked `shopOrder = true` while the shop
  sells (TOGBank SHOP-NOFREE-001), and this dialog never marked one. It now
  merges `TOGBankClassic_Guild:ShopOrderFields(itemId)` (TOGBank's
  SHOP-ORDER-API-001, built for this button) into the request -- the mark and
  the estimate -- and shows its `prompt` line in the dialog, which grows to fit.
  The fields are taken when the dialog opens, so the estimate written is the one
  the player was shown. Found by an independent review of the change above.
  Location: `Compat.lua`.
- **Three smaller dialog defects from the same review.** (a) The allowance was
  computed only at open; an order filled while the dialog sat open raised it,
  and the stale figure refused an order TOGBank would take -- it is re-checked
  at Send now, keeping the typed quantity. (b) The stock line read "Bank stock:
  40 | Max requestable: 5 (50%)", pairing the whole guild's stock with one
  banker's cap; it shows the stock the percent is of. (c) A view-only banker
  (visible, not requestable -- TOGBank VIEWBANK-001) could be the pre-selected
  banker and every Send refused; view-only bankers are no longer offered, and
  when only they hold the item the dialog says so instead of opening.
  Location: `Compat.lua`.
- Sixteen specs in `Tests/compat_spec.lua` drive the real dialog (open, pick a
  banker, type, Send, read chat). Mutation runs: with the allowance and the
  reason switched off 6 go red; with the four review fixes switched off 6 go
  red; the rest pin behaviour that was already right and stay green by design.

## [v1.1.0] (2026-09-14) - Prices and the Auction House scan move to ItemDB; one mail per cooldown, every reagent split and attached from one click

### New Features

- **Every [Bank] button carries TOGBank's staleness dot.** The user, of the
  green dots beside each banker in TOGBank's own Browse list: *"i would like
  to add those dots next to the items in TOGPM as well if they have the bank
  button available, so folks can tell at a glance if it's stale or not."* The
  dot in front of [Bank] is TOGBank's own per-banker verdict
  (`TOGBankClassic_Guild:GetAltStaleness`, the accessor its Browse and Bankers
  lists read): green when our copy of that bank is current, red when a newer
  copy is published and being fetched (or the copy is in the old format),
  yellow when a peer has offered a newer copy, grey when the only newer copy
  is on a client that cannot send it. One button stands for every banker
  holding the item, so its dot is the WORST of theirs -- a red among greens
  is what the glance is for -- and hovering the button lists each banker with
  its count and status word. The colours are read from TOGBank's
  `TOGBankClassic_UI_Browse.STATE_COLOR` / `STATE_TEXT` when that window is
  present, so a palette change there reaches these dots without an edit here;
  against a TOGBank that predates the accessor the button reads exactly as
  before, with no dot. Every site that used to hard-code the green `[Bank]`
  label now goes through one `addon.Bank.Decorate` (the Professions detail and
  recipe rows, the shopping-list reagent rows, the Cooldowns main row and its
  transmute popup, the Crafting tab's reagents, the Missing Recipes scrolls,
  the Reagent Tracker, and the Shopping List's two AceGUI buttons); the
  buttons are ~10px wider for the bullet. Location: `Compat.lua`
  (`GetBanksWithItem` now carries `state`; `ItemState`, `StateColor`,
  `StateText`, `ButtonText`, `Decorate`, `AddStatusLines`), the eight GUI
  files above. Specs: `Tests/compat_spec.lua` ("the staleness dot on [Bank]",
  nine examples -- worst-wins, the palette read-through and its fallback, the
  no-dot degrade, that an AceGUI widget is never left carrying the item id,
  and the tooltip rows).

### Improvements

- **The Cooldowns tab's mail button sends ONE mail per cooldown per character,
  with every reagent of that cooldown on it.** The user's report: an Arcanite
  transmute (Thorium Bar + Arcane Crystal) cost the sender two mails, because
  the transmute popup drew a mail button on every reagent row and each one
  mailed its own reagent. The reagent rows stay -- each keeps its own [AH] and
  [Bank] request, which is what the rows are for -- but the mail button now
  sits on the first row of each cooldown only and carries the whole reagent
  list; the main (single-reagent) rows go through the same path with a
  one-item list. In the user's words: *"split ALL the components for the
  cooldown and attach ALL the components to the mail ... ONE mail/order
  fulfill button"*, then *"it's the one shot button, but per character"*.

  **One click does the whole thing.** The click plans every reagent against
  the bags first and touches nothing until the plan is whole: a reagent that
  cannot be covered blocks the send and EVERY shortfall is printed together
  (not just the first), and a plan needing more stacks than a mail's twelve
  slots is refused up front. Then every stack that needs splitting is split
  from that click -- 0.25s apart, each piece placed into an empty bag slot
  chosen before the first split (a placed piece is invisible to the container
  API until its deferred pickup fires, so choosing per split would hand every
  piece the same slot), 0.1s after its split so the cursor has cleared before
  the next split loads it. The attach step runs after the last placement,
  waits a few ticks for any piece that has not committed to its slot, and
  then attaches the pieces and the whole stacks in order. The confirmation
  popup ("Split N from stack of M?") and its "click Mail again" second click
  are gone. The sequence is TOGBankClassic's fulfil path (MULTIFILL-002),
  which is in players' hands.

  **All-or-nothing at the attach too.** A stack the plan counted on that is no
  longer where it was (moved between the click and the attach) fails its
  pickup; rather than send the rest under a summary naming the whole plan,
  everything already attached is taken back off the mail (the client's
  right-click detach) and the click is reported as failed, so the next click
  re-plans against the bags as they are. The occupancy test is
  `HasSendMailItem` over every slot -- the client's own (Classic Era
  `MailFrame.lua:881`); the old `if GetSendMailItem(1)` read the item NAME,
  which is nil for an item the client has not cached, and read slot 1 only.
  Locations: `GUI/CooldownsTab.lua` (`CdMail_PlanSupplyMail`,
  `CdMail_PrepareSupplyMail`, `CdMail_AttachSupplyMail`, `ShowGroupPopup`),
  `Locale/enUS.lua`, `docs/FEATURES.md`. Specs: `Tests/cooldownmail_spec.lua`
  (new, 23 examples over the harness's real bags, cursor and send-mail
  slots), `Tests/cooldowndraw_spec.lua` (a two-reagent transmute draws two
  reagent rows and ONE mail button, and clicking it puts both on one mail).

### Bug Fixes

- **The mail body from the transmute popup named the spell where the product
  belongs.** The user's first in-game mail read "Please use these materials to
  make Transmute: Arcanite. Please send me the Transmute: Arcanite" -- the
  popup handed the row's display name (the spell) to the body. It now resolves
  the recipe's crafted item first ("Arcanite Bar") and falls back to the old
  chain only for an entry with no recipe. Pinned in `Tests/cooldowndraw_spec.lua`.
  Location: `GUI/CooldownsTab.lua` (`ShowGroupPopup`).
- **The [Bank] button counted stock held by EX-bankers.** `addon.Bank.GetStock`
  walked every record in TOGBankClassic's `Info.alts`, which keeps a
  character's stored inventory after their bank note is removed -- so a
  retired banker still holding 20 Linen Cloth lit the button and reported 20
  in stock against a request nobody could fill. `GetBanksWithItem` already
  walked `GetBanks()` (the current bankers); `GetStock` is now the sum of it,
  one implementation. TOGBankClassic's peer review (thread 5eef0788, F2);
  its F1 -- read through `GetAltItemTotal` rather than the legacy rows -- was
  already in place since v1.0.10. Location: `Compat.lua`, `Tests/compat_spec.lua`.
- **The planner's "nothing fits, split the largest" branch was dead, and
  nothing pinned the property the split call depends on.** The branch before
  it already returns for every case it handled (any stack larger than the
  need qualifies there), so it could never run; removed. The split call
  refuses `amount >= count`, and the mail path now leans on the planner never
  asking for that -- so a spec walks every layout of up to four stacks of
  1..6 against every need up to 12 (10,000+ cases) and asserts the split, when
  there is one, is strictly inside its stack and the fulfilled total is exact.
  Location: `GUI/CooldownsTab.lua` (`CdMail_CalculateFulfillmentPlan`),
  `Tests/cooldownrows_spec.lua`.
- **The "Attached ..." chat line was erroring on the zhTW, zhCN and koKR
  clients.** Those three translations had the `%s` and `%dx %s` arguments in
  the other order, so `string.format` was handed a name where it expected a
  number. The line is now one list string ("Attached 1x Thorium Bar, 1x Arcane
  Crystal for Bob.") under a new key that every locale falls back to enUS
  for; the old key and the unused "no empty bag slot" key are removed from
  all 13 locale files. Location: `Locale/*.lua`.

- **The Crafting tab's "AH price" line for the crafted item ignored Auctioneer
  and TSM.** It read `Price.Get` and then accepted the answer only when its
  source id was Auctionator's or the own scan's, so a player whose only price
  source was Auctioneer or TSM never saw a sale price or a profit there, while
  the Profit Planner (which reads `GetSaleLive`) showed both. Found while
  porting the ladder; the line now reads `GetSaleLive` like the planner does.
  Location: `GUI/CraftingTab.lua` (`RefreshDetail`).

### Price sources move to ItemDB

- **Pricing, the AH scanner and every third-party price bridge now live in
  ItemDB (LibItemDB-1.0 MINOR 25), and this addon reads them from there.**
  The user's directive: *"we need to move those 3rd party integrations into
  itemDB now"*, then, once ItemDB was tested in game (its scan priced 524
  items; `/itemdb price` answered "Item 8952: 20 (TradeSkillMaster, Market
  value)" on Old Blanchy), *"i think you can get the pricing data from ItemDB
  now. also, the [AH] button funcitonality needs to tie into that for pricing
  and seaching as well"*. One copy of the Auctionator / Auctioneer / TSM
  adapters, one realm+faction scan store and one set of source toggles now
  serve every TOG addon; TOGBankClassic's storefront reads the same numbers.
  What this addon keeps is its POLICY over those numbers, which the library
  deliberately does not carry: a vendor-sold reagent is costed at the vendor
  price whatever the AH says (the 2026-09-11 directive), the crafting-cost
  sum with its BoP exclusion and lower-bound / stale flags, the vendor SELL
  row, and the source labels and colours every tab paints provenance with.
  - `Modules/Price.lua` is a facade: `Get` / `GetSaleLive` /
    `GetSaleHistorical` read `DB:GetPrice(id, "best" | "historical")`,
    `GetVendorBuy` reads `DB:GetVendorBuyPrice`, `Money` uses
    `DB:FormatMoney`. The three-return shape (copper, source, age) is
    unchanged, so the ~20 call sites across the tabs did not move. Everything
    is feature-gated on the METHOD, never a MINOR: against an older ItemDB the
    AH tiers answer nil, the static vendor tier still answers through
    `GetVendorBasePrice`, and nothing raises.
  - `Modules/AHScanner.lua` is the `addon.AH` facade over ItemDB's scanner --
    `IsOpen`, `SearchFor`, `StartScan`, `StartFullScan`, `CancelScan`, the
    progress reads and `GetListingsFor` -- installed only when the ItemDB in
    play carries `StartTargetedScan`, which is what every tab's `if addon.AH`
    degrade was written for. **The per-row [AH] buttons therefore gate on
    ItemDB's scan results and search through ItemDB**, and the shared Scan AH
    button drives ItemDB's targeted scan. The two addon events the tabs
    subscribe to (`AH_OPEN_STATE_CHANGED`, `AH_SCAN_COMPLETE`) are re-fired
    from the library's `LibItemDB_AuctionHouse` / `LibItemDB_ScanComplete`
    callbacks in one place. The "TOGPM Scan" button on the AH frame is gone
    (ItemDB draws its own at the same anchor; the two had rendered on top of
    each other in the user's screenshot). Two defects ItemDB's suite found
    while porting went with the code: a cancelled targeted scan left its
    next-item timer armed, and the Auctionator "historical" read reached for
    an API that does not exist and silently fell back to the live price.
  - **Settings: the nine price-source toggles and the scan delay are one
    button, "Price sources (ItemDB)...", which opens ItemDB's own window
    (`/itemdb`)** -- sources, precedence and statistic are set there once for
    every TOG addon. **A player's earlier choices carry over on first login**:
    `addon:MigratePriceSettingsToItemDB` writes each profile value that
    differs from ItemDB's default into `DB:SetPriceSetting` (parents before
    their fallbacks, since ItemDB turns a fallback off with its parent; never
    a `false` for the TSM App Helper toggle, whose ItemDB default is ON and
    which gates TSM's region-wide figures -- this addon's old default was
    OFF, so a stored false was the default, not a choice), ONCE PER ACCOUNT
    (stamped in `db.global`; ItemDB's settings are per account and ours were
    per profile, so the first character to log in after the update is the
    one whose choices carry), then clears the profile's copies and drops the
    orphaned `factionrealm.ahPrices` / `vendorPrices` scan store. Scanned
    prices are not migrated -- one scan refills ItemDB's store.
  - The Profit Planner's source filter reads `DB:GetPriceSources()` -- the
    library's registry, detection and enablement -- instead of probing the
    third-party globals itself; the Historical subtab offers only sources that
    carry a `historical` statistic. A filter saved by an older build folds its
    per-statistic keys onto ItemDB's provider ids (`togpm-ah` -> `scan`,
    `auctioneer-live` / `-cached` / `-app` -> `auctioneer`, `tsm-live` /
    `-history` -> `tsm`, `auctionator-history` -> `auctionator`).
    `addon.PriceSourceLabels` / `PriceSourceColors`, the Crafting tab's
    `[SCAN]` / `[AUC]` / `[AUCN]` / `[TSM]` badges and the help-panel legend are
    keyed by the same ids.
  - Locations: `Modules/Price.lua`, `Modules/AHScanner.lua`,
    `TOGProfessionMaster.lua` (source tables, `dumpprice`,
    `MigratePriceSettingsToItemDB`), `GUI/Settings.lua`, `GUI/AHProfitTab.lua`,
    `GUI/CraftingTab.lua`, `GUI/MainWindow.lua`, `Locale/*.lua` (sixteen
    settings keys retired, two added), `docs/FEATURES.md`. Specs:
    `Tests/price_spec.lua` (rewritten over the REAL ItemDB price files via the
    new `env.priceDB()`; the bridge, store and merchant-capture cases moved to
    ItemDB's `Tests/price_spec.lua` with the code), `Tests/pricefacade_spec.lua`
    (new: the `addon.AH` facade, the migration, the Profit Planner's filter, the
    Settings button), `Tests/craftingtab_spec.lua`; `Tests/ahfullscan_spec.lua`
    and `Tests/ahscanner_spec.lua` deleted (65 examples in ItemDB's
    `Tests/pricescan_spec.lua`). 100% line coverage on both modules.
  - Requires ItemDB carrying LibItemDB-1.0 MINOR 25 for any auction price;
    the [AH] buttons and the Scan AH button do not appear against an older
    one. Contract threads with ItemDB: 6b52f51f (the trigger, quoting the
    user's in-game test), 5bb73440 (the per-account stamp).

### Test harness

- **`Tests/wowapi` moves from `813f3d2` to `82eb99e`** (a month of Adoption
  log). What it cost here: the harness now dispatches `OnSizeChanged`, so
  `craftscroll_spec.lua`'s fixture -- which set a content height by hand on
  an AceGUI ScrollFrame with no children -- had AceGUI's own layout reset the
  height to 0 and four examples went red. The fixture now installs the no-op
  `LayoutFinished` exactly as `CraftingTab:Draw` does before `FillList`; the
  addon code was already right. The pin is what makes the cursor and send-mail
  slots above available offline. Location: `Tests/craftscroll_spec.lua`.

## [v1.0.10] (2026-09-14) - The allied-guild list and rosters move into GuildRoster, and the pause came back intermittently; /togpm perf now says whose it is

### Improvements

- **The allied ("sister") guild list and the allied rosters live in GuildRoster
  now, once, for every TOG addon.** The user's direction, 2026-09-13, on the
  same names being wanted in TOGTools' mail autocomplete and in TOGBankClassic:
  *"i need that and i need it to not step on each other"* / *"probably best
  to do it in the library"*. Since v0.10.1 TOGPM kept the list in its own
  settings, gossiped it to the guild on its own prefix, pulled an allied
  roster over a DeltaSync RosterSync host, persisted the roster in its own
  guild database and relayed it on a second prefix -- and every other addon
  wanting the same rosters would have needed all of that too, three lists
  that could disagree and three feeders doing wipe-and-replace into one
  store. LibGuildRoster-1.0 MINOR 18 (GuildRoster 0.7.0) owns every one of
  those now: the list in `LibGuildRosterDB` keyed by home guild, the officer
  gate, the gossip, the pull (its own two messages over WHISPER -- no
  DeltaSync needed on either end), the persistence, the login re-feed and the
  relay. TOGPM is a reader: `GetSisterGuilds` / `GetSisterGuildKeys` /
  `IsSisterGuildKey` resolve against the library, the Settings input edits
  through `SetSisterGuildNames` (the library refuses a non-officer itself),
  and the guild-scoped views refresh on the library's `OnSisterConfigChanged`
  and `OnSisterRosterUpdated`. `/togpm pullroster <Name>` is
  `lib:PullSisterRoster` plus TOGPM's own profession-data request to the same
  peer, which stays: recipes, cooldowns and skills are TOGPM's data and still
  travel over DeltaSync with the consent proof both sides check, gated on the
  library's list.

  **An older build's list and rosters are imported once.** On the first
  roster-ready after upgrading, `profile.sisterGuilds` (with its stamp) and
  `guild.sisterRosters` move into the library's store and the TOGPM copies
  are deleted, so nobody re-types a list an officer already typed and TOGPM
  can never feed the store again. Written directly rather than through the
  officer-gated setter, because the importing character is usually a member
  who held the list by gossip; the library's last-writer rule is kept, so a
  list the library already holds with a newer stamp wins. The library gossips
  whatever it holds on its own timer.

  **What is gone from TOGPM:** the `TOGPMxgc` / `TOGPMxgr` prefixes, the
  12-minute config timer, the 5-minute roster timer, the hash-suppressed
  relay, the RosterSync host, `PersistSisterRoster` / `RefeedSisterRosters` /
  `DropSisterGuildData`, and the delivery-verdict callback on those sends --
  TOGPM no longer makes any AceComm send of its own. The two AceDB defaults
  are removed too (a re-created empty table would have hidden "moved" from
  "never had one"). Under a GuildRoster older than 0.7.0 cross-guild is
  simply off -- every reader answers "nothing configured" and the Settings
  input says which version is needed -- rather than half-working from a list
  only TOGPM could see. Locations: `TOGProfessionMaster.lua` (the
  cross-guild configuration section, `MigrateSisterGuildsToLibrary`,
  `PullSisterRoster`, `OnEnable`), `Scanner.lua` (`InitDeltaSync`),
  `GUI/Settings.lua`, `Locale/enUS.lua`.

  **Tests:** `Tests/sisterguild_spec.lua` (25 specs) drives the real
  library: the readers answer from `LibGuildRosterDB` and TOGPM's settings
  stay empty; the import moves a list and its rosters, keeps a newer list the
  library holds, drops an unlisted roster, never overwrites a roster the
  library persisted, is idempotent, and leaves the copies alone under an old
  library; the library's callbacks reach `GUILD_DATA_UPDATED`; the removed
  feeders are pinned absent. Mutation-checked: with the list move disabled,
  four specs go red. The 29 specs that pinned the removed feeders
  (`purge_spec`, `scanner_broadcast_spec`) are gone with them.
  `Tests/env_guild.lua` adopts three MINOR-18 resets from GuildRoster's copy
  (the library's SavedVariables, ChatThrottleLib's queue, stale AceComm
  registrations) so one spec's roster cannot be re-fed into the next.
  Whole suite 1538/1538. **Not run in a client.** What proves it in game: an
  upgraded client whose officer had a list sees it under `/guildroster
  sisters` after the first login, and `/togpm pullroster <Name>` on a member
  of that guild prints "sister roster updated" and the Cross-Guild
  diagnostics list the roster under "Persisted allied rosters
  (LibGuildRoster)".

- **`/togpm perf` reads the client's own addon profiler.** The 4-5 s pause
  from v1.0.9 returned, intermittently. The marks added then covered only
  the sections this addon chose to time -- the window open, the tab draws,
  the synchronous list build -- so a pause with no window open recorded
  nothing, and no mark of ours could say whether another addon's frame was
  the one that stalled. The client keeps that record itself: `C_AddOnProfiler`
  (present on Classic Era, per `AddOnProfilerDocumentation.lua`) tracks every
  loaded addon's worst single frame since login and how many of its frames
  ran over 100 / 500 / 1000 ms. `/togpm perf` now prints the whole-client
  peak, the all-addons peak, this addon's own peak and hitch counts, and the
  five addons with the highest peaks. A 4 s frame is on that list against
  whoever owned it -- and a large whole-client peak beside small addon
  peaks means no addon's Lua was running during the pause at all. Location:
  `TOGProfessionMaster.lua` (`PrintPerf`).

  **One thing the profiler cannot do, found from its own rules:** an
  `OnEvent` script is charged to the addon that created the frame, and
  AceEvent / AceAddon / AceTimer each own one frame -- so for every addon
  that loads Ace3 from the standalone folder (this one included), its
  login work, its events and its timers are all charged to "Ace3", pooled
  with every other such addon's. The operator's first paste showed exactly
  that: TOGProfessionMaster 38 ms worst frame, "Ace3" 995 ms, and no way to
  split the second number. So the login path times itself (next entry).

- **The login path measured, and timed in game.** The operator: *"it
  'glitched' on login. i told you, this happens ON LOGIN"*. Every
  synchronous stage of TOGPM's login -- the three `OnInitialize`
  migrations, `RebuildAltGroups`, the first-load hash rebuild, the name
  scrub, the +2 s scans and hash broadcast, both backfills -- now runs in
  order against the operator's real database in `Tests/openperf_spec.lua`
  ("the login path"), with a 100 ms per-stage budget: **11 ms of Lua in
  total**, the largest stage the hash rebuild at 8 ms. The wire cost of
  every crafters leaf as a peer would send it -- `BuildLeafPayload`, then
  DeltaSync's `SerializeWithChecksum` (AceSerializer plus a byte-by-byte
  Lua checksum) and `DeserializeWithChecksum` -- is measured the same way:
  the largest, Cooking at 4,878 pairs / 158 KB, costs 10 ms to receive.
  Nothing in this addon's login accounts for seconds. What the suite still
  cannot run is the client's item-cache work inside the +3 s / +4 s
  backfills and the +2 s scans, so those timers, and the entering-world
  stage, now record a mark past 50 ms. Locations: `Scanner.lua`
  (`timedLogin`, the PEW hook), `Tests/openperf_spec.lua`,
  `Tests/perf_spec.lua`.

- **The profiler is now watched, not only read, so a stall gets a clock
  time.** The first paste after a 5 s pause (2026-09-12) answered WHOSE:
  this addon's worst frame 21 ms with no frame over 100 ms; AllTheThings'
  7,675 ms; the whole client's 7,718 ms, so the frame was addon Lua and
  almost all of it one addon's. It could not answer WHEN, which is the half
  a pause report needs: `PeakTime` is a high-water mark, so once one
  addon's login frame sets it a later 5 s frame by anyone smaller never
  moves it, and the hitch counts are cumulative with no clock. From
  `PLAYER_ENTERING_WORLD`, once a second, the all-addon count of frames
  over 500 ms is compared to its last read; a rise is a stall that happened
  in that second and leaves a "Client stall" mark with the wall-clock time,
  the new all-addon peak when it set one, and the addons whose own counts
  moved -- each with its peak. Counts baseline at zero, so the first tick
  puts the login load itself on the clock. Every mark now prints its clock
  time, and the printout carries the attribution rule beside the addon
  list so an "Ace3 1028 ms" line is never read as Ace3's own doing. One
  C call per quiet second. Location: `TOGProfessionMaster.lua`
  (`Perf.WatchStalls`, `PrintPerf`).

- **The two sections that run with nothing open are now timed.** The
  background warm tick and the sync merge were the untimed candidates for
  an intermittent pause; each now records a mark when it runs past 50 ms
  (`Perf.SLOW_MS`), with the resume count or the leaf count and byte size.
  Quiet ones record nothing, so the 40-entry ring keeps the marks that
  matter. Locations: `TOGProfessionMaster.lua` (Warmer), `Scanner.lua`
  (`OnGuildDataReceived`).

### Bug Fixes

- **Four presence guards vetoed the item calls they were guarding, and on a
  client with deprecation fallbacks off one of them hid every untagged
  high-ID Era recipe.** Audit findings 29-33, the deprecation-fallback sweep
  that v1.0.8 started. The v1.0.8 sweep routed the item calls through
  `addon.Item` (which prefers `C_Item.*` and answers nil itself) but left
  `if GetItemInfo then`-shaped guards above four of them, testing the BARE
  name -- a deprecation-fallback alias that is nil when the
  `loadDeprecationFallbacks` CVar is off. On that client the guard was
  false, the resolver would have answered through `C_Item`, and the branch
  was skipped anyway: `Modules/RecipeGate.lua` returned "untagged" for every
  untagged post-Vanilla recipe (gone from the UI, silently);
  `Scanner:BackfillReagentItemIds` aborted its whole pass printing
  "GetItemInfoInstant unavailable", which was false on the client printing
  it; the Missing Recipes tooltip and crafted-item icon degraded quietly. The
  four guards are gone (the backfill one now tests EITHER spelling), and the
  rule that stops it recurring is written where the resolver lives
  (`Compat.lua`, THE GUARD RULE): a bare global gets a presence guard if and
  only if it is a deprecation fallback, and a name routed through the
  resolver never does. Each site is pinned with the bare alias absent and
  `C_Item` present.

  **`ScanSaltShaker` never tried `C_Item.GetItemCooldown`.** Its ladder
  reached `C_Container.GetItemCooldown` and the bare `GetItemCooldown` --
  which is on the deprecated list (`Deprecated_ItemScript.lua:52`) -- so on
  a client where the container copy is absent or answers nothing AND the
  fallbacks are off, both tiers missed and the Salt Shaker seeded Ready:
  verbatim the bug the comment beside it claimed was covered. It was also
  the one bare, unguarded item-API call left in the addon.
  `addon.Item.GetCooldown` joins the resolver and is the second tier;
  mutation-checked (old ladder back: the finding-31 spec goes red).

  **The `GetSpellInfo and GetSpellInfo(id)` idiom is gone from all thirteen
  sites** that carried it, because it taught a false rule: `GetSpellInfo` is
  in no `Deprecated_*` file in either Classic tree and Blizzard's own UI
  calls it bare, so a guard on it can never be false -- and the same idiom
  applied by name shape rather than by family is exactly where the four
  wrong item guards came from. **Three `Compat.lua` shims with no production
  caller are deleted** -- `addon.GetAddOnMetadata`, `addon:GetSpellInfo`,
  `addon:GetItemInfo` -- along with the three spec cases that vouched for
  them; `addon.Version` (the copy that actually runs, resolved in the main
  file because it loads before Compat) is now asserted instead. Locations:
  `Compat.lua`, `Scanner.lua` (`BackfillReagentItemIds`, `ScanSaltShaker`),
  `Modules/RecipeGate.lua`, `GUI/MissingRecipesTab.lua`, and the twelve
  one-line guard removals. Suite 1543/1543.

- **The background warm's frame budget could stop working if any addon
  reset the shared profiler timer.** The Warmer bounded each tick with
  `debugprofilestop()`, which is one global timer that `debugprofilestart()`
  -- callable by any addon at any moment -- resets to zero. A reset between
  the tick's two reads makes the difference hugely negative and the budget
  never trips, so the whole warm queue (every profession's list build,
  tooltip scrapes included) drains in one frame. No addon on the
  development machine calls it, so this is not the operator's pause, but
  it is exactly the shape of one and any player's addon set could trigger
  it. `Perf.now` now prefers `GetTimePreciseSec()`, which has no shared
  state -- the same clock Blizzard's own console uses to budget its
  coroutine -- and the Warmer budgets on `Perf.now`. Spec pinned with the
  shared timer stubbed at zero: one resume per tick with the fix, all five
  queued tasks drained without it. Location: `TOGProfessionMaster.lua`.

- **Test env:** a reference `C_AddOnProfiler` model in `Tests/env_togpm.lua`
  (the harness ships none) with the Classic Era enum values; `Tests/perf_spec.lua`
  covers the clock preference, the budget, both slow-section marks, the
  login-path marks, the profiler read-out and the stall watch, 18 specs.
  Suite 1539/1539 at the time (1538/1538 after the allied-guild move above);
  `TOGProfessionMaster.lua` at 100% line coverage.

---

## [v1.0.9] (2026-09-11) - Background opacity, vendor reagents cost the vendor price, hunters get their pet-training window back, a reagent named "Item #15417", a shopping list that spilled out of the window, and a slow open measured

### New Features

- **Background opacity slider** (Settings -> Display -> "Background opacity",
  20-100%). Fades the window's two fills -- the frame's black backdrop and
  the tab pane's grey one -- and nothing else, so text, borders, icons and
  rows stay fully readable over the world behind the window. Frame alpha
  would have faded the contents too, which is not the ask. Applies live while
  the window is open. The stock AceGUI colours are put back before the
  widgets return to the pool, because both the Frame and the TabGroup are
  recycled across addons and neither resets its backdrop colour on release --
  a faded fill would otherwise surface in the next addon to acquire them.
  Six specs, mutation-checked: disabling the apply turns three red, skipping
  the restore turns the pool guard red. Locations: `GUI/MainWindow.lua`,
  `GUI/Settings.lua`, `Locale/enUS.lua`.

### Bug Fixes

- **Crafting cost and profit priced a vendor-sold reagent at whatever
  someone had listed it for on the Auction House.** Reported on Discord
  2026-08-23: *"it seems togpm uses the auction house price for easy to
  obtain vendor items like vials"* -- and the follow-up, *"when calculating
  profit margins, it should use the vendor price of reagents when
  applicable, not the ah price"*. Every reagent cost went through
  `Price.Get`, whose ladder is auction sources first and vendor last,
  because it answers "what is this worth" -- the right question for the item
  you are about to sell and the wrong one for a Crystal Vial, which nobody
  buys off the AH. One player listing vials at 5g made every alchemy
  recipe's cost, and its profit, wrong for everyone who scanned.

  New `Price.GetReagentCost`: vendor buy price first (Auctionator's vendor
  cache, our captured merchant prices, ItemDB's static table -- the existing
  `GetVendorBuy` ladder, unchanged), and the AH ladder only for a reagent no
  vendor sells. Both crafting-cost functions and the Crafting tab's
  per-reagent line use it, so the line and the total agree. `Price.Get` is
  untouched -- the crafted item's sale price still comes from the AH. Eight
  specs in `Tests/price_spec.lua`, including one that reproduces the report
  through `Price.Get`; with the vendor tier removed, five go red. The
  "Crafting Cost" header tooltip says which price a reagent gets, and the
  thirteen untranslated English copies of that tooltip in the other locale
  files are gone -- they fall back to enUS, so the text lives once.
  Locations: `Modules/Price.lua`, `GUI/CraftingTab.lua`, `Locale/`.

- **Scan AH on the Crafting tab never looked up the crafted item.** Same
  Discord thread: *"when I select a recipe in the crafting tab and hit scan
  AH, it does not search and update the value of the actual crafted item,
  only the mats"*. The scan list was built from the reagents alone, so the
  detail panel's AH price and Profit line -- which read the crafted item's
  price -- had nothing to show unless another addon had it. The list now
  starts with the crafted item, resolved from the recipe's item link exactly
  as the profit line resolves it; an enchant has no crafted item and scans
  its reagents as before. `CraftingTab:ScanAHItems` is the one place the
  list is built; four specs in `Tests/craftingtab_draw_spec.lua`. Location:
  `GUI/CraftingTab.lua`.

- **The shopping list in the Professions tab spilled out of the window.**
  Reported on Discord 2026-08-28 with a screenshot, and reproduced with
  ElvUI switched off: six Shadoweave recipes on the list, all expanded --
  about 28 rows -- and the section drew every one at full height. It had no
  height cap: an InlineGroup sized to its rows, so past a dozen or so it was
  taller than the tab, and the column headers and the recipe list (which
  anchor below it) were pushed out through the bottom of the frame.

  The section is now capped at 40% of the tab's height (never fewer than
  four rows, ten before the first layout) and the rows scroll inside it --
  a native ScrollFrame with a slider on the right and mouse-wheel support,
  the same pattern the detail panel has used since v0.9. The scroll frame
  is owned by the tab and re-parented on every fill, so it is detached
  from the pooled InlineGroup on release like the rows already were. A
  list that fits gets no slider and no reserved margin; one that shrinks
  under the cap snaps its scroll offset back so rows are never left
  scrolled out of view. Five specs in `Tests/browserdetail_spec.lua`,
  including one that reproduces the report's row count; the clamp case
  goes red with the clamp removed. Location: `GUI/BrowserTab.lua`.

- **The window's title bar could sit above the top of the screen, out of
  reach.** Same Discord thread, 2026-08-30; the reporter's workaround was
  dropping UI scale to 65%. The saved position (top/left) is restored
  verbatim, and one saved under a different UI scale or resolution -- the
  coordinate space is 768/uiScale units tall -- can land outside the
  screen the player has now, where the title bar cannot be dragged. The
  frame is now clamped to the screen, which the client applies to restored
  positions as well as drags (Blizzard's own `FrameUtil.lua` has to switch
  it off to animate a frame out of view). And a saved Browser/Crafting
  size is capped at the screen in the frame's scaled units, so clamping
  cannot trade an off-screen top for an off-screen bottom. Three specs in
  `Tests/mainwindow_spec.lua`. Location: `GUI/MainWindow.lua`.

- **On TBC, Wrath, Cataclysm and Mists, guild sync could silently stay off
  for a whole session.** Audit finding 34, from GuildRoster's review of
  2026-08-26, confirmed on the release vet: `GuildRoster` was declared in
  `## Dependencies` on the Classic Era TOC and on none of the other four.
  That header is a load-order declaration -- undeclared, the client may load
  TOGPM before the GuildRoster addon, `LibStub("LibGuildRoster-1.0", true)`
  answers nil at login, `Scanner:InitDeltaSync` returns, and guild sync is
  off until the next `/reload`, with one debug line as the only trace. From
  the player's seat it looks like a quiet guild. All five TOCs now declare
  the same dependencies, and `Tests/loadorder_spec.lua` asserts the five
  `## Dependencies` / `## OptionalDeps` headers are identical and that every
  hard-required library is listed -- a drift like this cannot land green
  again. Locations: `TOGProfessionMaster_TBC.toc`, `_Wrath.toc`, `_Cata.toc`,
  `_Mists.toc`.

- **A hunter could not train pets with the crafting takeover on.** Reported
  from Discord, 2026-09-10: *"hunter training skill conflicts in classic with
  TOGPM causing it to not be usable to train pets"*. Classic Era and TBC only.

  On Vanilla/TBC, Beast Training opens the same window as Enchanting --
  Blizzard's CraftFrame -- and fires the same `CRAFT_SHOW`. With the takeover
  on, the engine unregisters that event from UIParent and CraftFrame at init
  so it can put its own Crafting tab up instead. That is right for
  Enchanting and wrong for Beast Training: the only window that can teach a
  pet never appears, and the Crafting tab opens on a session it cannot read
  (no skill line, so nothing to show). The hunter is left with nothing.

  The engine now checks how Blizzard's own frame tells the two apart --
  `GetCraftDisplaySkillLine()` returns the profession's name for Enchanting
  and nil for Beast Training, which is why CraftFrame hides its rank bar there
  -- and hands a pet-training session straight to Blizzard's window: no tab,
  no toggle button, no "last UI" record, no foreign-window suppression. In
  hands-off mode the window was never suppressed and nothing changes. Ten
  specs in `Tests/pettraining_spec.lua`, including the Enchanting control that
  reproduces the takeover. Location: `Modules/Crafting/CraftingEngine.lua`.

- **A reagent could render as "Item #15417" beside its own real icon.** Reported
  in game on Devilsaur Gauntlets: Rugged Leather and Rune Thread by name,
  Devilsaur Leather as a number, with the correct leather icon next to it.

  The reagent tables are built once, when the recipe list is, and a
  `GetItemInfo` cache miss at that moment wrote the placeholder into the
  table for good. The icon beside it is re-fetched at draw time, so it was the
  only part of the row that noticed the cache warming up. Worse than the
  display: the shopping list persists that table into SavedVariables, so the
  placeholder survived a reload, and the [AH] button would have searched the
  auction house for the literal string.

  Names now resolve through `addon:ResolveReagentName` -- the client cache
  first (localized), then LibItemDB's shipped name, then the placeholder as a
  last resort -- and every draw site calls it instead of reading the stored
  name, so a placeholder written cold heals the first time it is drawn warm
  and writes the real name back. A name LibItemDB knows never reaches the
  screen as a number, and it never has to wait for the cache. Eleven specs in
  `Tests/reagentname_spec.lua` pin the resolver; five more drive the real
  draw paths end to end -- the detail pane built cold and redrawn warm, a
  placeholder already in the shopping-list SavedVariable, and the row
  tooltip's Reagents line -- in `Tests/browserdetail_spec.lua` and
  `Tests/browservirtual_spec.lua`, including one that reproduces the report
  verbatim. Locations: `TOGProfessionMaster.lua`, `GUI/BrowserTab.lua`.

- **The alt-group visibility gate walked the whole table on every call, and
  reported any guild member as "an alt of someone".** Found while measuring
  the report below. `IsAltOfInRosterCharacter` is asked once per crafter the
  roster does not list, per list build, and it scanned every key and every
  array in `altGroups` to find the character's own group -- 500 us per call
  against the operator's database (997 keys, 14,095 entries). The table is
  keyed per member, so the group is one lookup; it now is. The scan's owner
  branch also matched a character against itself, which is what made
  `/togpm whyvisible` print "alt of an in-roster character: true" for every
  ordinary guild member (audit finding 36). Gone with the scan. Location:
  `TOGProfessionMaster.lua`.

  Two neighbours closed with it. `IsAltOfKnownCharacter` -- no caller, no
  spec, and a docstring claiming the visibility gate used it (finding 37) --
  is deleted; wiring it in would have kept alive the alts of every ex-member
  still in the database. And the fact the purge depends on, that
  `RebuildAltGroups` files the altClaims arrays themselves rather than
  copies (finding 35), is now stated at the alias, at the purge and at the
  defaults, with `Tests/purge_spec.lua` pinning the one case a "store a
  copy" hardening would break: a character purged from another owner's
  claim stays purged across a rebuild.

### Improvements

- **"Lag on open of 3-5 seconds", reported 2026-09-11 -- measured, two
  things fixed, and an instrument for whatever is left.** The offline suite
  now loads the operator's real SavedVariables (2.4 MB: 1,166 recipes with
  crafters, 35,712 recipe-crafter pairs, 467 crafters) and the full Vanilla
  recipe database, and times every tab's cold draw for real
  (`Tests/openperf_spec.lua`). Result: the Lua behind an open is **under
  200 ms on every tab** -- the Professions list build, the one that runs
  synchronously on a cache miss, is ~170 ms of Lua. Two defects the
  measurement did flag are fixed above and below (the alt-group scan; the
  `altGroups` section of the saved data). With both in, the operator's own
  open lost its pause in game; a later open, right after a `/reload`, paused
  again. That is consistent with a cold cache -- the first open after a
  reload runs the build synchronously, and its client-side half (one tooltip
  render per crafted item, ~1,090, plus a server query per item the client
  has not cached) is the part the harness cannot time. Not confirmed.

  So: **`/togpm perf`** prints every timed section since login -- each window
  open and tab draw, each synchronous list build with its tooltip-scrape share
  broken out -- plus the entry count of every saved-data section. A report
  that pastes it carries the number that decides the next step. Locations:
  `TOGProfessionMaster.lua`, `GUI/MainWindow.lua`, `GUI/BrowserTab.lua`.

- **The saved data no longer carries `altGroups`, which was 16% of the file
  for nothing.** It is a derived view of `altClaims`, rebuilt on every load,
  and keyed per member -- so an account of N characters was written N times
  over: 14,095 entries on disk against 5,637 in the data it is derived from.
  The view is now served through a metatable, which the client's
  SavedVariables writer never sees, and rebuilt at login; every reader and
  writer is unchanged. A copy saved by an older build is dropped on the first
  login. Location: `Scanner.lua`, `TOGProfessionMaster.lua`.

- **Bank stock is read through TOGBankClassic's public accessor, and from
  one place.** Peer review relayed TOGBankClassic's own finding: its v1.4.2
  retires the per-alt `alt.items` rows (no longer written,
  stripped from SavedVariables on load) and reads inventory from a tuple
  store through `Guild:GetAltItemTotal(altName, itemId)`. Our `[Bank]` button, the
  "Bankers:" tooltip line and the request dialog walked those rows directly
  in three places -- `addon.Bank.GetStock`, `GetBanksWithItem`, and a third
  private copy of the same loop in the Cooldowns tab that nothing shared.

  TOGBank then added a compatibility metatable so `alt.items` still answers
  for us, so nothing was broken on the day; but a consumer should not depend
  on a shim another addon maintains for it. All three sites now go through
  one helper that prefers the accessor when the method exists and falls back
  to the rows for an older TOGBank -- feature-detected on the method, not a
  version string, so both shapes are covered without a version table. Roster
  names are normalized through `TOG:NormalizeName` before the store is asked,
  since the store is keyed by the normalized form. Six specs install the
  new shape (accessor present, rows absent), including one that shows the
  old reader returning empty against it. Locations: `Compat.lua`,
  `GUI/CooldownsTab.lua`.

---

## [v1.0.8] (2026-08-19) - 206 TBC recipes come back, including every flask; the item API stops depending on a CVar; one offline gate instead of three

### Bug Fixes

- **Flask of Blinding Light, and every other TBC flask, was missing from the
  addon entirely.** Reported in game: *"flask of blinding light is not showing up
  on tbc"*.

  The recipe gate rejected anything whose `requiredSkill` exceeded the client's
  profession cap. TBC's cap is 375; the shipped data gives Flask of Blinding
  Light 390, with difficulty tiers `{390, 393, 397, 405}`. 390 is greater than
  375, so it was filtered out before any list could draw it.

  That rule read like an expansion check -- *"nobody on this client could ever
  need this much skill, so it must be from a later one"* -- and it is not one.
  Measured across all five shipped datasets, every recipe it rejected was a
  **real recipe of that expansion**: 12 on TBC (all Alchemy, being Super
  Rejuvenation Potion and all five flasks), 14 on Vanilla of which 13 were
  already rejected by the Season of Discovery id floor, and **zero** on Wrath,
  Cata and MoP, where the rule had never once fired. The fourteenth Vanilla one
  was Gurubashi Mojo Madness, an ordinary Zul'Gurub recipe hidden on Era for as
  long as the rule existed.

  So it caught nothing another gate had not already caught, and hid 13 real
  recipes doing it. Removed. The premise was wrong twice over: the recipe data is
  already scoped per flavour, so a skill number can never mean "wrong
  expansion"; and the TBC bandages the Era blacklist exists for do not arrive
  through the Vanilla dataset at all. Location: `Modules/RecipeGate.lua`.

- **194 more TBC recipes were hidden by a setting nobody had touched.** Reported
  in game as *"a lot of missing recipes"* on TBC, and a different cause from the
  flask above.

  The TBC content-phase filter defaulted to phase 2, described in the code as the
  live state *"as of v0.5.4"* with a note that a new default would ship each time
  a phase opened. That follow-up never happened. Measured against the shipped
  data, the default hid **194 of 2170 TBC recipes** -- 109 tagged phase 3 and 85
  tagged phase 4 -- across every profession: Jewelcrafting 69, Leatherworking 51,
  Engineering 20, Blacksmithing 17, Tailoring 17, Enchanting 10, Alchemy 6,
  Cooking 2, Fishing 1, Mining 1.

  **The filter is now opt-in and defaults to showing everything.** A constant
  that has to be chased forward by a release is wrong for most of every phase's
  life, and wrong silently. The two failure directions are not equal: filtering
  too little shows a few not-yet-live recipes in a list of things you do not
  have, which is visible and self-correcting; filtering too much deletes real,
  obtainable recipes with no sign anything was removed. The setting is still
  there for anyone who wants to hide unreleased content deliberately.
  Location: `TOGProfessionMaster.lua`, `Modules/RecipeGate.lua`, `GUI/Settings.lua`.

- **Every item lookup in the addon depended on a setting the player controls.**
  `GetItemInfo`, `GetItemInfoInstant`, `GetItemIcon`, `GetItemCount` and
  `GetItemQualityColor` are all deprecation fallbacks on Classic Era: Blizzard
  assigns them from their `C_Item` counterparts only when the
  `loadDeprecationFallbacks` CVar is on. With it off they are nil, so an
  unguarded call raises and a `if GetItemInfo then` guard silently skips the
  branch instead.

  Both shapes were live here. Taking the authoritative list of 47 such names from
  the client source and matching it against every shipped file found **~60 call
  sites across 14 files**. All of them now route through one resolver
  (`addon.Item.*`) that prefers the namespaced form and falls back only where it
  must. Locations: `Compat.lua` and the 14 files that call it.

- **A recipe row could render with no quality colour at all.**
  `ItemLink.QualityHex` guarded on two of those same fallback globals, so with
  the CVar off it returned nil rather than raising, defeating the very thing the
  function was written to guarantee: that an item's colour never depends on cache
  state. Location: `GUI/SharedWidgets.lua`.

- **Crafted-gear rows lost their colour on a client with deprecation fallbacks
  off.** The same defect, one site over, and this one raised rather than
  degrading. Location: `GUI/MissingRecipesTab.lua`.

- **The "(loading...)" placeholder rendered as a box.** Both the shopping list
  and the reagent watch used a single-glyph ellipsis; the client's fonts stop at
  Latin-1. It is the most-seen string in either list, because it shows for every
  item the client has not cached yet. Locations: `GUI/ShoppingListTab.lua`,
  `Modules/ReagentWatch.lua`.

### Improvements

- **The peer-offline check is one function instead of three copies.** Every
  outbound sync request is gated on whether the peer went offline between their
  broadcast and our reply, and that rule was written out three times with only
  one of them covered by a spec. It is now `Scanner:PeerIsOffline`, with its own
  specs plus one per call site. It answers *false* when no roster library is
  loaded, which is deliberate and load-bearing: knowing nothing about who is
  online must not be read as "everyone is offline", or sync refuses every send
  instead of protecting it. Location: `Scanner.lua`.

- **Dead code removed.** A hidden tooltip frame built to scrape reagent links had
  no caller anywhere in the addon. Location: `Scanner.lua`.

- **The `.pkgmeta` reader now refuses what the packager mishandles.** The dev
  replication script parsed trailing comments and unbalanced quotes that the
  BigWigs packager does not, so a `.pkgmeta` that dry-ran perfectly clean could
  still ship an empty zip. When two implementations of one rule disagree about a
  malformed input, the modelling one has to be at least as strict as the real
  one, or its green is worth less than no check at all. Verified firing against
  three fixtures. Location: `wow-version-replication.ps1`.

- **Test suite at 1433 passing.** The offline harness moved to its current
  release, which turned two comm specs red for the right reason: the environment
  now echoes guild addon messages back to the sender as a real server does, and
  the addon's comm diagnostic decides whether a server relays guild traffic *from
  that echo*. The old environment was a permanent simulation of the exact broken
  server the tool exists to detect, so the spec was asserting a property of the
  test harness and reporting it as a property of the addon.

---

## [v1.0.7] (2026-08-08) - The tooltip finally works outside the addon; tooltips are the width the game makes them; vendor buy AND sell; nine wrong reagents; all data generation leaves this addon

### Bug Fixes

- **The reagent column on a cooldown row was always grey, whether you held the
  reagent or not.** Reported in game: *Deeprock Salt* stayed dark grey with salt
  in the bags. The colour is meant to say whether you can actually feed that
  cooldown — white when you hold at least the quantity the mail needs, grey when
  you do not.

  The group popup had that rule and the row it expands from did not: the row
  hard-coded `|cffaaaaaa` into the text, so the two disagreed about the same
  fact. Worse, an inline colour escape beats `SetTextColor`, so the stock check
  had nowhere to write even if one had been added — which is exactly how this
  would read as a broken check rather than a missing one.

  The row now computes the same white/grey resting colour from a bag scan, and
  recolours live off `REAGENT_WATCH_UPDATED`, which fires on every `BAG_UPDATE`
  — so looting or mailing the reagent updates the column without switching tabs.
  Location: `GUI/CooldownsTab.lua`.

- **The recipe tooltip was wider than the game's again, and this time it was
  AllTheThings' line doing it.** Reported in game on *Schematic: Advanced Target
  Dummy*. The line setting the width is ATT's source breadcrumb —
  `ATT > Zone > Kalimdor > Tanaris > …` — measured by this addon's own width
  probe at 583.1px against a 603.6px frame, the difference being the tooltip's
  10px inset per side.

  ATT's row renderer only passes the wrap argument when the entry it is drawing
  asks for it, and breadcrumbs do not ask
  (`AllTheThings/src/Modules/Tooltip.lua:665-678`). The flag defaults to false,
  and an unwrapped line does not merely fail to wrap — it ignores the engine's
  preset width and stretches the whole frame. Every line this addon appends had
  been passing the flag since v1.0.6; what changed is that v1.0.7 started
  invoking ATT on the hand-built recipe tooltip, so it inherited ATT's width.

  Fixed as a **rule** rather than per integration: `ItemLink.WithWrappedLines`
  shims the tooltip's own `AddLine` / `SetText` for the duration of a foreign
  call, forcing the flag into its fixed slot, and puts the methods back
  afterwards — including when the third party raises mid-render. Every
  third-party render now goes through it: the ATT bridge, TOGBankClassic's
  renderer, and the hook-replay chain, which is the one a per-addon fix could
  never have covered because there is no list of addons in it.

  It replaces methods on one tooltip table, not properties on the
  `GameTooltipTextLeft` fontstrings every tooltip in the game shares — that
  being the mistake this addon already deleted once. It is installed and removed
  around a single synchronous call, so nothing but the code we invoked can
  observe it, and no width is measured, computed or stored.

  Raised upstream as `docs/DEPENDENCY_CONTRACTS.md` §11 — every consumer of that
  bridge has the same wide tooltip. Location: `GUI/SharedWidgets.lua`.

- **...and then it came out NARROWER than the game's, because the title was
  wrapping too.** Caught in game immediately after the fix above. With every
  line opted into the preset, nothing claimed a natural width, so the frame
  collapsed to the bare preset and *Schematic: Advanced Target Dummy* broke onto
  two lines — which Blizzard's item tooltip never does with an item name.

  The preset is the width long lines wrap **to**, not the width every tooltip
  ends up at. Exactly one line is now left unwrapped — the title — and it sizes
  the frame, matching where the game puts its own. Everything else still wraps.
  Location: `GUI/BrowserTab.lua`.

  The sweep spec gained a `TITLE_EXEMPT` budget for it, asserted in both
  directions: a *second* unwrapped line in that file fails, and so does the
  title starting to wrap again. Location: `Tests/tooltipwrapflag_spec.lua`.

- **The minimap button's tooltip could stretch every tooltip beside it.** Four of
  its five lines never passed the wrap flag, so they ignored the game's own wrap
  width and sized the frame to whichever line was longest. They are localised
  strings, so how long that is depends on the client's language — which is
  exactly the case that cannot be checked by looking at the English text.

  The lines now pass `nil, nil, nil, true`, Blizzard's own idiom for "keep the
  default colour, opt into the preset", so nothing about their appearance
  changes. Location: `GUI/MinimapButton.lua`.

  The reason it was missed is the more useful half. The spec that sweeps for
  this walked a hand-written list of eleven files and asserted the list was
  eleven long — a check that fails when a file is *added* to the sweep and
  passes forever while one is *missing* from it. It now walks what the TOCs
  actually ship and fails on any file appending tooltip lines that the list does
  not name. Two smaller holes in the same spec closed with it: it accepted a
  wrap flag with too many arguments in front of it (the flag's slot is fixed, so
  a sixth argument pushes it past), and it documented a defence against pattern
  name-collision that it did not implement and did not need. Location:
  `Tests/tooltipwrapflag_spec.lua`.

- **The vendor sell price no longer vanishes on an item you have never seen.**
  It was read straight off `GetItemInfo`, which returns nothing for an item the
  client has not cached — so the row went missing on exactly the tooltips where
  it is most useful: an unfamiliar item, on a fresh login, browsing someone
  else's profession list. Hovering warms the cache, so it appeared on a second
  pass, which is why it looked fine in every manual test.

  It now falls through to `LibItemDB:GetVendorSellPrice`, a shipped static table
  covering ~18,140 Vanilla and ~21,720 TBC items with no cache to wait on. The
  client's own value still wins where it exists.

  Worth recording, because it cost the most: this addon's code and tests carried
  comments in four places saying that library function was *"designed but not
  implemented — do not wire it until they ship it"*. It had been implemented and
  shipping the whole time. The claim was repeated across several sessions
  without anyone opening ItemDB's source to check it. Location:
  `Modules/Price.lua`, `GUI/SharedWidgets.lua`.

- **The Professions tab's View menu had a blank, clickable third row.** With
  "Show All Recipes" off, the dropdown was built from a hardcoded order of
  `guild / mine / missing` while only the first two had labels. AceGUI walks the
  order list and sets each row's text to `text or ""` without checking that the
  entry exists — so instead of erroring it drew an empty row, and clicking it
  switched the view to a mode the menu was no longer offering. Location:
  `GUI/BrowserTab.lua`.

- **TOGPM's tooltip lines were invisible on every bag item, and had been for the
  entire life of the feature.** Three hook paths feed the global item tooltip —
  the modern `TooltipDataProcessor` post-call, the legacy `OnTooltipSetItem`, and
  a fallback hooked onto `Show`. On Classic Era 1.15.9 only the **fallback**
  fires for a bag slot, and because `hooksecurefunc(tt, "Show", …)` runs *after*
  the tooltip has sized and laid itself out, `AddLine` appended to the tooltip's
  data and nothing was ever drawn.

  The addon therefore looked completely absent from game tooltips while its own
  debug log reported `fallback Show-hook fired for itemID = 8952` five times per
  hover — the hook working perfectly and the output invisible. It now forces a
  re-layout after appending, behind a re-entrancy guard since the handler is
  hooked onto `Show` itself.

  Worth recording: the comment twenty lines above that hook already described
  this exact failure for an earlier `C_Timer.After(0, …)` attempt — *"the
  deferred AddLine fired after the tooltip was already laid out and the new lines
  never became visible."* The same trap caught the fallback and nobody connected
  the two. Location: `Tooltip.lua`.

- **Nine of the forty-nine hard-coded cooldown reagents pointed at the wrong
  item, and three pointed at items that do not exist.** Every one had a correct
  comment sitting next to it, which is why nobody noticed.

  | cooldown | pointed at | should be |
  | --- | --- | --- |
  | Transmute: Arcanite | 12364 *Huge Emerald* | 12363 Arcane Crystal |
  | Mithril to Truesilver | 3859 *Steel Bar* | 3860 Mithril Bar |
  | 4 Vanilla elemental transmutes | 7067-7070 *"Elemental X"* | 7076-7082 *"Essence of X"* |
  | Primal Water ×2, Primal Life | 22454 / 22455 — **not real item ids** | 21885 / 21886 |

  The Cooldowns tab's reagent count, its `[AH]` price lookup, its `[Bank]` button
  and its shopping-list add all read that id — so six showed the wrong item and
  three could never resolve anything.

  **Fixed by deleting the tables, not by correcting the numbers.** Reagents are
  now derived from ProfessionDB, which has carried Blizzard's own
  `SpellReagents` the whole time; this addon was maintaining a second hand-typed
  copy of data it already had. What remains is a 3-entry "which reagent to show
  on a collapsed row" map (a display choice no DBC expresses) and a small
  no-library fallback, both cross-checked against the shipped data by
  `Tests/cooldownreagents_spec.lua`. Location: `Data/CooldownIds.lua`.

- **The shopping list silently ignored every multi-reagent cooldown.** Queue
  Brilliant Glass, Primal Mooncloth, Spellcloth or Shadowcloth and it added
  *nothing* — `BuildReagentList` only ever read the single-reagent table, so
  those four contributed no rows and said so nowhere. A shopping list that omits
  what you have to buy is worse than an empty one. Location:
  `GUI/ShoppingListTab.lua`.

- **Recipes ATT calls "never implemented" still appeared in Missing Recipes.**
  Darkspear, Steam Tonk Controller and others. Requires the updated ProfessionDB
  — the fix is in its extractor, which was reading only one of the two ways
  AllTheThings records the fact.

- **The TOGPM block rendered ABOVE other addons' blocks instead of below them.**
  On a normal game tooltip the third parties attach during `SetItemByID` and our
  hook fires after them, so we land at the bottom. The shared block-renderer
  added ours first and the integrations second, inverting that on every tab that
  routes through it. Swapped, so the two look the same.

  **The same ordering was containing failures the wrong way round**, which is how
  it was found: a raise inside our block aborted before the integrations ran, so
  one bug in our code silently deleted AllTheThings, TradeSkillMaster and
  RecipeMaster from the tooltip entirely. With ours last, their content is on
  screen before we can break anything. Location: `GUI/SharedWidgets.lua`
  `AppendRecipeBlocks`.

- **The recipe-detail block only appeared on the Professions tab and on
  game-built item tooltips — four other tabs showed none of it.** Reported
  against Missing Recipes; an audit found the same hole in Cooldowns, the
  Shopping List, Crafting and the Profit Planner.

  The cause is structural rather than an oversight, which is why it was uniform
  and silent: the global hook is `OnTooltipSetItem`, so it fires **only** on
  `GameTooltip` and **only** when the tooltip carries a real item. A recipe shown
  as a **spell** (Cooldowns rows, Shopping List rows), by **trade-skill index**
  (Crafting's enchant and no-link recipes), as **plain text** (the Profit
  Planner's fallback), or on a tab's own **private tooltip frame** (Missing
  Recipes, which uses one deliberately so third-party hooks that crash on recipe
  scrolls never run) inherited nothing at all. Each of those is a recipe, and
  each showed less than the same recipe did one tab over.

  All six surfaces now render the same block, through one entry point —
  `ItemLink.AppendRecipeBlocks` — so they cannot drift apart again. Location:
  `GUI/SharedWidgets.lua`, `GUI/MissingRecipesTab.lua`, `GUI/CooldownsTab.lua`,
  `GUI/ShoppingListTab.lua`, `GUI/CraftingTab.lua`, `GUI/AHProfitTab.lua`.

- **Missing Recipes rows carried no `profId`**, the same omission the browser
  rows had, so the block had nothing to look the recipe up by. Unambiguous to fix
  here: `BuildMissingList` takes one profession and returns nothing for "all", so
  every row in a build belongs to it.

- **One hover of the help icon widened every tooltip in the game for the rest of
  the session.** The icon set a 480px minimum width on `GameTooltip` and only
  called `Hide()`. That frame is shared by the entire UI, and **nothing resets a
  minimum width**: `GameTooltip_OnHide` clears money frames, status bars,
  inserted frames and the backdrop style, then sets `needsReset` — which is read
  only for the secondary compare item. The floor is never touched. So every
  tooltip the player saw afterwards, ours and every other addon's, was pinned
  480px wide until they logged out.

  Now 280, and restored on leave to **whatever it was before** rather than zeroed
  — another addon may legitimately have raised it, and clobbering that to 0 is
  the same bug pointed the other way. Both values are carried:
  `GetMinimumWidth` returns `width, forced` and `SetMinimumWidth` takes a `force`
  argument, so restoring the width alone silently cleared another addon's forced
  flag. Location: `GUI/MainWindow.lua`.

  Guarded by `Tests/tooltipminwidth_spec.lua` (6 cases; deleting the fix reds 5
  of them), which needed a harness change to be possible at all — the offline
  model listed `SetMinimumWidth` as a no-op and shipped no getter, so nothing
  offline could observe the leak. Raised, delivered and adopted the same day.

- **A banker's stock was reported as one stack, so the bank looked emptier than
  it was and requests were capped below what was there.** A bank stores an item
  as one entry **per stack** — 60 Copper Bars in a 20-stack bank is three
  entries — and `addon.Bank.GetBanksWithItem` took the first match and `break`ed.
  Every reagent held in bulk, which is most of them, was under-reported.

  It was visible in two places. The tooltip's "Bankers:" count showed the first
  stack. Worse, `ShowRequestDialog` sums those counts into `totalStock` and
  derives `maxRequestable` from it, so a player literally could not request past
  one stack of an item the bank had plenty of.

  `addon.Bank.GetStock` two functions above had always summed correctly, and so
  had TOGBankClassic's own renderer — this was the one of the three that
  disagreed, and nothing asserted they composed. There is now a spec that adds
  the per-banker counts up and requires the total to equal `GetStock`.
  Location: `Compat.lua`.

### New Features

- **Vendor buy price AND vendor sell price, on every item in the game.** Not just
  recipes — hover anything, anywhere:

  ```text
  TOGPM
  Vendor Buy Price
    1g 20s
  Vendor Sell Price
    17s 50c
  ```

  **Nobody else shows both.** TradeSkillMaster and Leatrix Plus offer vendor
  *sell* price on all items; All The Things shows neither; the game itself shows
  neither in your bags. Buy and sell together is the pair a player actually
  reasons with — "can I buy this cheaper than making it" needs buy, "is this
  worth bag space" needs sell.

  The two numbers come from different places and are not interchangeable.
  **Sell** is a two-tier ladder — `GetItemInfo`'s eleventh return (the same
  figure TSM prints) and then `LibItemDB:GetVendorSellPrice`, a static table that
  is always populated. **Buy** is a three-tier ladder — Auctionator's vendor
  cache, then prices TOGPM captured live from vendors *you* have opened, then
  `LibItemDB:GetVendorBasePrice` — so on an item you have actually met, it
  reflects your reputation discount rather than the Neutral book value. Either
  heading is omitted when its number is genuinely unknown.

  This **replaces** the scroll-only "Vendor Sell Price" row added earlier in this
  release, which fired only on recipes and priced the teaching scroll rather than
  the item under the cursor. Keeping both printed the same number twice on any
  recipe-scroll tooltip — caught in game, not in review. Location:
  `GUI/SharedWidgets.lua`, `Modules/Price.lua`.

### Improvements

- **Tooltip width is now testable offline, and both of this release's width bugs
  have a spec that goes red without the fix.** The test harness previously had no
  way to answer "how wide is this tooltip" — its text metrics are pinned
  deliberately unfaithful — so every width claim had to be checked by hand, in
  game, by the player running a debug probe and reading numbers back. Three hours
  of that produced two wrong fixes in a row.

  The harness now provides a steerable width oracle: a test declares what a given
  string measures, and `GameTooltip:GetWidth()` is computed from the lines rather
  than stubbed. That makes the arithmetic assertable — a wrapping line contributes
  nothing, a double line costs both halves plus the gap, and a tooltip in which
  every line wraps has no width at all. The last of those is the too-narrow bug,
  now stated as a test instead of a screenshot. Location:
  `Tests/tooltipwidth_spec.lua`; harness pin moved to `59c4280`.

- **The Professions and Cooldowns tabs now share one definition of the View
  filter.** Each carried its own guild/mine dropdown and its own default, with
  the Cooldowns copy commented *"Mirrors the Browser tab's `_viewMode`
  dropdown"* — a promise with nothing enforcing it. The peer review predicted
  the exact way it would break: one tab gaining a third mode. That had already
  happened (the Browser's "Show Missing"), and the blank-row bug above was the
  consequence. Both tabs are now call sites of one shared builder that returns
  the option list and its display order together, so a mode without a label is
  no longer expressible. Location: `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`,
  `GUI/CooldownsTab.lua`.

- **Deleted a helper on the Cooldowns tab that nothing ever called.** `nowrap`
  claimed in its own comment to be "applied to every Label-style widget the
  cooldowns table renders so wrap is impossible anywhere". It had no callers at
  all — the comment described an intention that was never wired up, which is
  worse than no comment, because it read as a guarantee. Location:
  `GUI/CooldownsTab.lua`.

- **The lint config now declares the optional price addons it feature-detects.**
  `Auctionator`, `AucAdvanced` and `TSM_API` are read in `Modules/Price.lua`
  behind a presence check at every call site, and the WoW globals `time`,
  `floor`, `GetCoinTextureString` and the three merchant accessors are hoisted
  by the client — so 53 of the file's 55 luacheck warnings were describing a
  deliberate design as a defect, and burying the two that were real. Location:
  `.luacheckrc`.

- **The "Bankers:" block is now drawn by TOGBankClassic itself, not by our copy
  of its layout.** We had rebuilt the block by hand because TOGBank's renderer
  was a file-local closure reachable only through its own `OnTooltipSetItem`
  hook — which never fires for the roughly one third of recipes that are
  trainer-taught and have no teaching item, i.e. exactly the tooltips where the
  block was wanted. It now exposes
  `TOGBankClassic_TooltipBankerInfo:AppendTo(tooltip, itemId)` and we call that.

  The stated cost of the copy was that a restyle in TOGBank would quietly stop
  matching. In fact the two had **already** diverged — not in layout, which was
  kept in step by hand, but in the data underneath it: designated bankers versus
  every rostered alt, raw `"Name-Realm"` versus the realm stripped, name-order
  versus stock-order, and the first-stack bug above. Kept-in-step-by-hand is the
  thing that failed, which is the argument for calling them rather than copying.

  The call is `pcall`'d — it is another addon's code running inside our render,
  the same rule ATT gets — and the old path stays as a fallback for an installed
  TOGBank predating the change, since the two addons update independently.
  Raised as their `docs/DEPENDENCY_CONTRACTS.md` §1 on 2026-08-06, delivered
  2026-08-08. Location: `GUI/SharedWidgets.lua`.

- **This addon no longer generates or stores any generated data.** `tools/` is
  gone entirely — all eleven scripts and both caches now live in ProfessionDB,
  which generates its whole tree from its own pipeline. Three data sets left with
  them:

  - **`Data/Sources/*.lua` — twelve files, 380,088 lines, 6.7 MB** — replaced by
    `Data/SourceDB.lua`, a thin view onto ProfessionDB. That tree was a single
    all-expansion merge loaded by every client, so a Vanilla player carried
    Cata's drop tables; the library ships it per version, in 968 KB for all five
    combined, and now carries the npc **names** as well as the ids.
  - **`Data/VendorPrices.lua`** — replaced by `LibItemDB-1.0:GetVendorBasePrice`.
    Vendor buy price is item data; our copy held 93 items only because it was
    filtered to reagents that appear in recipes, an artifact of living in a
    profession addon. The library's set is 862 on Vanilla and 1,708 on TBC. All
    59 overlapping values agreed before the switch.
  - **The cooldown reagent tables** — see Bug Fixes.

  Nothing about the price *integrations* changed: Auctionator, TSM, Auctioneer,
  the AH scanner and the live `MERCHANT_SHOW` capture are untouched, and the
  static vendor price stays the last-resort tier below all of them, because they
  know the player's actual discount and it does not.

- **`ItemLink.ProfessionForRecipe(recipeId)`** — resolves the owning profession
  from a craft spell id, cached on the addon table like the item→recipe index and
  invalidated the same way. Cooldowns, Shopping List and Crafting rows carry a
  spell id and no profession, and plumbing one through four separate row builders
  would have been four chances to get it wrong. `AppendRecipeBlocks` also
  resolves the crafted item the same way, so a caller holding only a spell id
  still gets the bank and price lines.

- **`Tests/tooltipparity_spec.lua` — 10 specs asserting the tabs actually CALL
  the block.** Worth its own file because the first pass at this release tested
  the block and not the wiring, which is the exact failure this suite already
  carries a warning about: a renderer can be perfect and the addon still show
  nothing in game if nobody invokes it. The whole of v1.0.7 is wiring.

  The Crafting tab is driven for real — `ShowItemTooltip` is a plain method, so
  the production path runs end to end, including the index-based branch that
  carries no item and therefore inherited nothing. The other four call sites are
  closures built deep inside a draw path (an AceGUI callback, pooled-row
  `OnEnter` handlers created during a virtual-scroll update) and are covered by a
  **source assertion**, labelled as one in the file rather than dressed up: it
  cannot prove the call runs, but deleting it fails a test, and these tabs went a
  whole release with the block absent. Mutation-verified — removing the Cooldowns
  and Crafting call sites fails four specs.

- **`Tests/recipedetails_spec.lua` grew to 42 specs**, seven covering the shared
  entry point: that the profession resolves from the recipe id alone, that the
  crafted item does too, that an unknown spell answers nil rather than guessing,
  that a `recipeDB` swap is picked up rather than the first answer served
  forever, and that the one-block-per-tooltip guard still holds when a caller
  passes the profession explicitly. Mutation-verified — removing the resolution
  fails exactly the two specs that name it.

- **The tooltip now ships switched ON.** Three separate defaults were gating the
  global hook down to silence, so on a stock install the addon put **nothing** on
  a game tooltip: `tooltipShowCrafters` was `false`, `tooltipShowIds` was `false`,
  and the pair of them share an early return — and `tooltipRecipeDetails` was
  `"auto"`, which stands down whenever RecipeMaster is installed.

  Crafters is now on, and the recipe block renders regardless of RecipeMaster.
  Standing down was a mistake in its own right: our block is **not** a duplicate
  of RM's. RM has difficulty and sources; only we list which of *your own*
  characters could still learn the recipe, and which guildmates can craft it. The
  `"auto"` mode is kept as a setting for anyone who prefers RM to own game
  tooltips. The IDs footer stays off — it is a diagnostic for bug reports.
  Location: `TOGProfessionMaster.lua`.

- **Missing Recipes draws on the game's own tooltip like every other tab.** It had
  owned a private `TOGPMMissingRecipeTip` frame since v0.7.5, created to sidestep
  a third-party addon erroring on recipe-scroll tooltips. That addon has been
  rewritten since — the crash was cited against a line that is now blank, and the
  surviving unguarded lookups are unreachable because its cache is populated for
  every profession at load. The private frame was also the only mechanism by which
  a TOGPM tooltip could differ in width or appearance from the game's, so it went.

  `ItemLink.Tooltip()`, which existed only to choose between the two frames, went
  with it. A structural guard now fails if a second *displayed* tooltip frame is
  ever created — the three permitted `CreateFrame("GameTooltip", …)` calls are
  invisible text scrapers and are whitelisted by name. Location:
  `GUI/MissingRecipesTab.lua`, `GUI/SharedWidgets.lua`.

- **Third-party tooltip bridges are now isolated.** `AppendIntegrations` replays
  other addons' hook chains onto tooltips we assemble — that is how All The Things
  and TSM reach a tooltip built from `AddLine` calls, which carries no item and so
  fires nobody's hooks. It means other addons' code runs inside our render, so both
  bridge calls are now `pcall`ed. (Note this works where an earlier attempt did
  not: a raise inside a *script handler* is dispatched by the C layer and never
  reaches a caller's `pcall`, but these are direct Lua calls.) Location:
  `GUI/SharedWidgets.lua`.

- **Tooltips no longer stretch across the screen.** A tooltip sizes itself to its
  widest line that cannot wrap, so a single long line — from us or from any other
  addon on the same tooltip — drags everything else out with it. Measured in game:
  a 14-line recipe tooltip reached 604px off one 583px line, while the widest line
  TOGPM contributed was 109px.

  WoW has a built-in wrap width for exactly this, and a line opts into it by
  asking. Every line TOGPM appends now does. It costs nothing, needs no setting,
  and is correct at any UI scale or resolution because the game supplies the
  number rather than the addon guessing at it.

  Guarded by `Tests/tooltipwrapflag_spec.lua`, which reads the source and fails if
  any tooltip line is added without opting in.

  **Worth being straight about how this was arrived at**, since the wrong version
  nearly shipped: several other explanations were pursued and discarded first — a
  leftover minimum width, a second tooltip frame, and a mechanism that measured
  each tooltip and force-wrapped over-long lines to the result. That last one was
  written, then deleted before release: it wrote sizing onto font strings the
  whole UI shares, so a single missed cleanup would have made *every* tooltip in
  the game — Blizzard's included — wrap at TOGPM's number. Location:
  `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`, `GUI/AHProfitTab.lua`.

- **Shared-helper aliases no longer depend on TOC order.** Deduplicating small
  helpers into `addon.UI.*` had been written as a file-scope capture
  (`local Brand = addon.UI.Brand`), which reads the value once as the file loads
  — quietly making `GUI/SharedWidgets.lua`'s position in the TOC load-bearing for
  seven aliases across six files. Move it below any consumer and every alias is
  nil at capture, then raises on first use.

  All seven now resolve at call time
  (`local function Brand(t) return addon.UI.Brand(t) end`), so the ordering stops
  mattering for them. Two further sites turned out to be safe already, by accident
  of sitting inside a function rather than at file scope — same idiom, different
  exposure, nothing distinguishing them but indentation. Location:
  `GUI/CraftingTab.lua`, `GUI/GuildTab.lua`, `GUI/Settings.lua`,
  `GUI/AHProfitTab.lua`, `GUI/MissingRecipesTab.lua`.

  `Tests/loadorder_spec.lua` (8 cases) holds both halves: the capture shape cannot
  come back, and `SharedWidgets.lua` is asserted to load before its consumers in
  all five TOCs. Both guards were verified to fail, not merely to pass.

- **The four `ComputeGuild*Hash` roll-up helpers are one function.** Each was a
  one-liner hardcoding a leaf prefix, four lines above the `ROLLUP_OF` table whose
  comment says it exists *"so the prefix and roll-up key can't drift apart"* — the
  file stated the invariant and broke it immediately above itself. Now
  `HashManager:ComposeRollup(DS, gdb, prefix)`, driven by that table, erroring on
  an unknown prefix instead of returning nil. One list.

  It carries an explicit warning that it composes **without storing** and that
  nothing in production calls it: this addon's hashing is owner-authoritative, and
  a plausibly-named function handing back a value the rest of the addon never sees
  is precisely the shape that caused an earlier cooldown-drift incident. Live
  paths go through `refreshRollup`, which composes *and* stores. Location:
  `Modules/HashManager.lua`.

---

## [v1.0.6] (2026-08-06) - Recipe details on every tooltip, the scroll data source moves, and item links unified

The recipe browser's tooltips are meant to open like the game's own scroll —
`Schematic: Biznicks 247x128 Accurascope` — and fall back to a scroll-*shaped*
one for the third of recipes that are trainer-taught and have no scroll at all.
That data now comes from ProfessionDB rather than ItemDB, the ids behind it are
no longer derived by matching names, and the recipe detail a player wants —
difficulty, where it comes from, which of your alts could still learn it — now
appears on every tooltip in the game rather than only inside this window.

This release also carries the item-link and comm-queue work originally written
up under v1.0.6: AceCommQueue-1.0 MINOR 5 turned sending from fire-and-forget
into a two-way contract, where every accepted send ends in exactly one callback
carrying the delivery verdict for the whole message. TOGProfessionMaster had
adopted that contract for its sync traffic (through DeltaSync) but not for the
three sends it makes directly, and had never registered the library's own
diagnostic command. Both gaps are closed here, plus MINOR 6's fifth verdict.

**On the `queue STALLED — 74s with no progress` errors:** they were **AceCommQueue misreading ordinary client throttling**, and the fix is in that library at MINOR 6, not here. ChatThrottleLib moves a throttled send into its blocked ring and retries it several times a second while firing no callback at all, which from the queue's side is indistinguishable from a callback that was lost — so the 60-second timeout reported normal whisper throttling on a busy realm as a bug in the host addon. The library now asks ChatThrottleLib before reporting anything, waits 300 seconds instead of 60, and **recovers** rather than staying blocked. Nothing in TOGPM caused those errors and nothing in TOGPM had to change to stop them; **update the standalone AceCommQueue-1.0 addon and they go away.** What this release owes that contract is reading its new verdict correctly, below.

### Bug Fixes

- **Recipe tooltips showed the pre-move `Engineering: …` header instead of
  `Schematic: …` for every recipe.** ProfessionDB's 26 shipped data files were
  still registering against `LibItemDB-1.0`, the handle they were generated with
  before the move, so every scroll query returned nil and this addon fell through
  to its oldest fallback. Fixed in ProfessionDB v1.5.0 — **update that addon**;
  no change was needed here. Location: `ProfessionDB/Data/`.

- **The teaching-item ids were built by matching recipe names against item
  names.** That 57-line matcher is gone, replaced by the authoritative DBC join
  `ItemEffect.SpellID → SpellEffect[Effect=36].EffectTriggerSpell` — the same
  relationship the client uses. Cross-checking the two found **42
  disagreements**, and then a second bug only the cross-check could surface: the
  candidate list included ids for items that do not exist in the client's item
  table. With an existence filter the two extractions agree on **all 1,073**.
  Location: `tools/build_authoritative_data.py`.

- **Both `[Bank]` buttons in the Shopping List did nothing.** They called
  `TOGBankClassic.RequestItem(itemId)` behind a guard that tested for that
  function first — but `_G.TOGBankClassic` is that addon's UI controller
  *frame*, which has never carried such a field, so the guard was never once
  true. The buttons looked enabled and silently did nothing for their whole
  life; the guard is what hid it. Now routed through
  `addon.Bank.ShowRequestDialog`, which every other surface already used, and
  which says so in chat when no banker stocks the item instead of opening an
  empty dialog. Location: `GUI/ShoppingListTab.lua`.

- **Recipe-list name colours depended on what the client had cached.** The
  quality colour was read only from the crafted item's cached `itemLink`, so
  the same recipe rendered coloured on one login and plain on the next. Now
  falls back to ItemDB's shipped quality, which answers offline for every item;
  `GetItemInfo` is consulted last, because it returns nil for a cold item and
  asking it first would discard a perfectly good shipped answer. Both row pools
  were affected. Location: `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`.

- **The `Requires <Profession> (N)` line was missing from every browser recipe
  tooltip.** Rows are built per profession and consumers only ever read
  `profName`, so the row never recorded `profId` — and without it `ScrollHeader`
  could not look the recipe up, so it dropped the line silently. The same
  omission made `TeachingItem`'s `meta.itemId` fallback unreachable, which is
  the **only** teaching-item source on Wrath, Cata and Mists. Location:
  `GUI/BrowserTab.lua`.

- **`Requires Mining (1)` on a recipe that needs 230.** The skill number came
  from a field that is a floor of 1 on eight of twelve skill lines, so it was
  wrong for roughly 313 records. The header now reads the correct per-recipe
  value ProfessionDB has always carried, and **omits the line entirely** when
  there is no number worth standing behind. Location: `GUI/SharedWidgets.lua`.

- **Shift-click ignored your keybindings on seven of the ten surfaces that offer it.** There were three implementations of the same gesture: `HandleModifiedItemClick` (Cooldowns, Crafting, Profit Planner), `ChatEdit_InsertLink` (recipe browser ×3, Reagent Tracker, the bank dialog) and a raw `editBox:Insert` (Missing Recipes, Shopping List). Only the first is Blizzard's own router, and only it asks `IsModifiedClick("CHATLINK")` — the other two hard-code a shift check, so anyone who has rebound the link modifier got nothing from those seven surfaces, and ctrl-click for the dressing room existed on three tabs and not the rest. The raw `editBox:Insert` sites also skipped the auction-house search box and macro-frame handling that Blizzard's insert does. All ten now share one router. Location: `Compat.lua`, `GUI/BrowserTab.lua`, `GUI/ReagentTracker.lua`, `GUI/MissingRecipesTab.lua`, `GUI/ShoppingListTab.lua`, `GUI/SharedWidgets.lua`.

- **A TOGPM mouse handler could keep firing inside another addon's window.** `AceGUIFrameScripts` exists to put a raw frame script on an AceGUI widget without leaking it — AceGUI pools widgets account-wide and recycles them into whatever addon asks next, so it saves the widget's prior script and restores it on release. It saved the prior script into a table keyed by event name, and when there **was** no prior script that store was `saved[event] = nil` — which writes no key at all, so the restore loop never visited that event and **our** handler stayed on the widget. The leak therefore happened in the commonest case of all: a widget with no existing handler for the event we wanted, which is every current caller. A released widget kept our `OnMouseDown` and fired it for its next owner. Now recorded with an explicit "there was nothing here" sentinel, so the event is restored to genuinely empty. Found by the new GUI specs, not by a report. Location: `GUI/MainWindow.lua`.

- **`/togpm commtest` gave no verdict in the one case it exists for.** The probe's whole job is answering "does this server core relay guild addon traffic?", and its conclusion is printed by comparing each probe against `== false` — but a probe that never came back was left as **nil**, which satisfies neither branch. So on a server that works you got "GUILD addon relay works"; on a server that drops guild addon traffic you got the word `Verdict:` followed by nothing at all. Every user who ran the tool because sync was broken saw the empty case. Probes now start as `recv = false` so "demonstrably did not arrive" is a state the report can actually read. Found by writing the first tests for this file, which had none. Location: `Modules/CommTest.lua`.

### New Features

- **ATT, TOGBankClassic and price lines now appear on trainer-taught recipe
  tooltips too.** They never did, and the reason is structural: those addons all
  attach through `OnTooltipSetItem`, and a tooltip built from `AddLine` calls
  carries no item, so the hook never fires. Recipes with a real scroll went
  through `SetHyperlink` and got all three for free; the trainer-taught third
  got none of them, which is why the two looked like different addons.

  AllTheThings and prices now come from **ItemDB's `Integrations.lua`
  registry** — one place owning every third-party bridge, so this addon asks
  once and renders whatever providers the player actually has (TSM,
  Auctionator, or neither) instead of duplicating each one's labels and layout.
  Provider formatting is preferred where offered, because showing a different
  number to the one TSM shows everywhere else is worse than showing none.

  TOGBankClassic's block is still rebuilt here, because its renderer is a
  file-local closure with no callable form. That is duplicated layout and it
  will drift if that addon restyles; a contract asking it to expose
  `AppendTo(tooltip, itemId)` is raised in its
  `docs/DEPENDENCY_CONTRACTS.md`. Location: `GUI/SharedWidgets.lua`,
  `GUI/BrowserTab.lua`.

- **Recipe details — skill-up difficulty and where the recipe comes from — now
  appear on tooltips everywhere, not just in our window.** Bags, bank, chat
  links, the auction house, trainers, vendors: hovering a recipe scroll *or the
  item it makes* adds a block in the shape RecipeMaster uses.

  ```text
  TOGPM
  Difficulty
    275 300 310 320      <- orange / yellow / green / grey
  Sources
    Trainer
  Unlearned:                    <- red
    Bob (Skill 71, Elixir Master)
  ```

  **Where the source data comes from is the part that matters.** It is read from
  this addon's own `Data/Sources/`, which is keyed by recipe **spell** — not from
  an item-keyed lookup, which can only answer for a recipe that has a teaching
  scroll. Measured against the shipped Vanilla set: item-keyed covers 44.6% of
  recipes, spell-keyed covers **74.9%** (1172 of 1565), and its single largest
  kind is `trainer` at 508 recipes — precisely the third of every profession that
  has no scroll to inspect and most needs the line. The Sources heading is
  omitted rather than shown empty for the ~25% with no data.

  **`Unlearned:` lists which of your own characters could still learn it**, with
  their skill rank and specialisation. This is the section where we are
  structurally better placed than RecipeMaster rather than merely equal to it:
  RM's spell path covers four skill lines — Mining, Poisons, Engineering,
  Enchanting — and adds nothing on the other eight, silently. Ours reads the
  addon's own synced store, which carries skills, specialisations and alt groups
  for **every** profession, so the section answers everywhere. Scoped to your
  characters rather than the guild on purpose: "who in the guild can make this"
  is already the crafters line, and a guild-wide unlearned list would be forty
  names nobody can act on. The heading is red — the same red as the
  `Already known` line a few rows up (Blizzard's `RED_FONT_COLOR`) rather than a
  second hand-picked one, since the two lines are exact opposites and should read
  as one palette. The character rows stay white so only the heading carries the
  warning.

  **Coverage is decided by who built the tooltip, not by profession.** If we
  built it, we render the block; if the game built it, RecipeMaster does — unless
  RM is not installed, in which case we do that too. RM attaches through
  `OnTooltipSetItem`, which never fires for a tooltip we assemble from `AddLine`
  calls, so the two never overlap and no per-profession logic is needed.

  A setting (*Interface → AddOns → TOG Profession Master → Recipe details on
  tooltips*) forces it on or off, because *loaded* is not the same as
  *contributing*: RM's own display switches are addon-private and unreadable, so
  a player running RM with those turned off would otherwise get the block from
  neither addon. Location: `GUI/SharedWidgets.lua`, `Tooltip.lua`,
  `GUI/BrowserTab.lua`, `GUI/Settings.lua`.

- **`Already known`, in red, on recipes this character knows** — between the
  requirement and the Use line, where the game's scroll puts it. Keyed on the
  `isYou` crafter, so it means what the game means: known to the character
  reading it, not to the account. An alt knowing the recipe does not trigger it.
  Location: `GUI/BrowserTab.lua`.

- **The scroll's `Use: Teaches you how to craft X.` line.** The game's scroll
  tooltip always carries one and ours did not. Localized, and derived at build
  time from the teaching *spell's* description rather than the scroll item's —
  the item field is populated for only 60 of 1,073 Vanilla scrolls against the
  spell's 1,022. Location: `GUI/SharedWidgets.lua`.

- **Shift-click any item in the addon to link it in chat — everywhere, the way the rest of WoW does.** Every item name, reagent row and recipe header now routes through Blizzard's own `HandleModifiedItemClick`, the same function the game's own bag and character panes use. It honours **your** modified-click bindings rather than assuming shift, posts to the social frame when that is what is open, and drops a link into the auction-house search box or an open macro when those have focus. Ctrl-click to preview in the dressing room comes along free, because it is the same router. Location: `GUI/SharedWidgets.lua` and every tab.

- **Hold the compare modifier over an item to see it against what you're wearing.** The side-by-side comparison the game gives you from a bag slot, now on every item in the addon. It follows the modifier **while you hover** — pressing shift with the tooltip already open works — which is how the game behaves and is not free: Blizzard's own frames check the modifier once, when the tooltip is built, and never again. Gated on `IsModifiedClick("COMPAREITEMS")` and the `alwaysCompareItems` CVar, so a rebound compare key and the always-on setting are both respected. Location: `GUI/SharedWidgets.lua`.

- **New setting: "Use the game's standard item tooltips"**, in Options → TOG Profession Master, **off by default**. TOGPM normally draws trimmed tooltips inside its own window so a long list stays readable — a full item tooltip can take half the screen. Turn this on and you get exactly what a chat link gives you instead, including the lines other addons contribute (All The Things and similar). Off by default for a stated reason, repeated in the setting's own description: the Missing Recipes list uses a private tooltip frame **specifically** so third-party `OnTooltipSetItem` hooks never run on it, because some of them error on recipe scrolls and take the tooltip down with them. Turning this on re-exposes you to that, and turning it back off is the fix. Requested on Discord. Location: `GUI/Settings.lua`, `GUI/SharedWidgets.lua`, `Locale/enUS.lua`.

- **`/acq status` now works in game.** AceCommQueue ships the command but no loader that registers it, and nothing else in the addon did either — so the one tool that shows what the comm queues are actually doing did not exist. It prints, per (prefix, distribution, target) queue: whether a send is in flight, how many seconds it has been quiet, how many messages are waiting behind it, and how many the client has refused this session. That is what identifies **which** queue is stuck when a send stops progressing, instead of waiting for the stall report 60 seconds later. `/acq on` / `/acq off` toggle the library's debug tracing. Registered defensively (silent LibStub lookup, feature-detected command) so an older standalone copy degrades to simply not having it. Location: `TOGProfessionMaster.lua`.

### Improvements

- **`Tests/integrations_spec.lua`** — 12 specs pinning the shape of those
  blocks, weighted toward the absent cases: no ATT, no bank addon, TSM installed
  but switched off, no banker holding the item. Each must leave the tooltip
  untouched rather than erroring or printing an empty heading.

- **`Tests/scrollintegration_spec.lua` — the tooltip path is now tested against
  the real shipped data**, not a fake ProfessionDB. Every other spec hands
  `ItemLink` a fixture, which proves the branching and proves nothing about
  whether the library answers on a live client; that gap is precisely what let
  the header bug above ship green. This one loads the real library, executes the
  real data files, and asserts a genuine Engineering recipe resolves to its
  actual scroll. Verified by mutation: reintroducing the defect fails it.

- Both halves of the teaching-item lookup are asserted independently — through
  ProfessionDB with the fallback removed, and through the recipe's own `itemId`
  with the library removed — so neither can rot unnoticed. The second is the
  path Wrath, Cata and Mists rely on entirely, since no recipe-scroll data is
  generated for those flavours yet.

- **Two new spec files were corrupting later ones, and the suite was not
  actually green.** `scrollintegration_spec.lua` overwrote `addon.GetProfessionDB`
  to return the **real** shipped library, and `integrations_spec.lua` blanked
  `addon.Bank` / `addon.Price` / `addon.GetItemDB` — neither restored what it
  replaced. The whole suite shares one addon table, so both leaked into every
  later spec file: 13 assertions in `teachingitem_spec.lua` silently read
  shipped data instead of their own fixtures, and 2 in `shoppingbank_spec.lua`
  died on `attempt to index field 'Bank'` with no visible connection to the file
  that caused it. Every one of those files passes on its own, so only a
  whole-suite run reproduces it. Both now restore in `after_each`; the suite is
  **1190/1190** under the harness's own runner. This is the same discipline the
  env follows for globals, and the one `teachingitem_spec.lua` already followed
  for its own cached library handle.

- **`Tests/recipedetails_spec.lua`** — 35 specs on the new block, weighted toward
  the two things a reader would get wrong. That sources are keyed by recipe
  **spell** and therefore answer for trainer-taught recipes, which is the whole
  reason the block is worth having; and that the RecipeMaster gate is a
  tooltip-**type** split, so our own windows render it unconditionally while
  game-built tooltips defer. Verified by mutation: dropping the scroll half of
  the item index, labelling a source kind whose npc list is empty, and dropping
  the already-learned / is-mine filters from the Unlearned list each fail exactly
  the specs that name them and no others.

- **The recipe block could render twice on one tooltip, on the seven Vanilla
  items that more than one recipe produces.** Gold Bar comes from Alchemy's
  *Transmute Iron to Gold* **and** Mining's *Smelt Gold*; the Gordok Ogre Suit
  from both Leatherworking and Tailoring. Two paths legitimately draw the block
  for a single hover — the browser passes the row's own recipe, the global
  tooltip hook independently resolves the first recipe indexed for that item —
  and the guard against drawing twice was keyed on the **recipe id**, which on
  those items differs between the two callers, so it matched neither. Now keyed
  on whether a block has been drawn at all: a tooltip describes one thing.

  Found by a method the test harness published today — *a spec per feature does
  not test the PAIR, and coverage cannot see it*. Both appenders were specced
  thoroughly in isolation and one of those specs was actively **ratifying** this
  behaviour, asserting a second block should render. Its suggested diagnostic
  ("grep each spec file for the other feature's vocabulary") returned zero in one
  command. Location: `GUI/SharedWidgets.lua`.

- **`profId` on browser rows is now actually tested**, in `browserlist_spec.lua`.
  It had been recorded as "fixed but untestable", on the belief that the guild-db
  fixture could not drive the real row builder — which was wrong; that spec file
  has driven it all along. A stale commented-out attempt and a "NOT COVERED" note
  were left in `scrollintegration_spec.lua` claiming otherwise, and have been
  removed rather than left to mislead again. The field is load-bearing for three
  things now, including the new tooltip block, so a written-down coverage hole
  that did not need to exist was worth closing. Two specs: every row carries it,
  and an **all-professions** build stamps each row's *own* profession rather than
  the one that was requested — the second is the one that matters, because those
  are the same number in a single-profession build, so the obvious test passes
  against the wrong variable. Confirmed by mutation.

- **Offline harness adopted, `2299e12` → `502e31b`** (40 commits). The relevant
  ones for this addon: `time(dateTable)` had been dropping its argument, so any
  date computation silently collapsed onto "now"; `wow.setBuild(flavour)` now
  covers all six clients using the interface numbers from this addon's own
  per-flavour TOCs, which lets a spec probe a version gate on every client
  rather than only the one the shared env happens to be set to; and Classic
  Era's default interface moved 11508 → 11509 to match what we ship.

- **`docs/AUDIT.md`** — the standing peer-review conversation, the inverse of a
  harness contract: findings are raised by a review session and answered here.
  It exists now so that a review has somewhere to land. The first audit written
  under this protocol went into a repo with no index entry and no pointer, and
  no later session had any way to find it — a review nobody reads is worse than
  no review, because it reads as work already done. `CLAUDE.md` points at it,
  which is the part that fires unconditionally.

- **A cross-guild broadcast that the queue gave up on was silently ignored.** AceCommQueue MINOR 6 adds a fifth terminal verdict, `reason = "lost"` — the callback never arrived, ChatThrottleLib had no record of the send, and the retry budget is spent. It arrives with `delivered == nil`, the same shape as a deliberate suppression, so the MINOR 5 test this addon shipped (`delivered == false`, or `"rejected"`, or `"error"`) walked straight past it. That made the **most** serious verdict the only one nobody logged: a send reported `"lost"` has already been released and re-sent once under the retry budget and failed again, so unlike a refusal it will *not* heal itself on the next periodic pass — an allied-guild link can be genuinely down with nothing in the Sync Log to say so. Both broadcasts now treat it as the failure it is, and `"suppressed"` is still deliberately not one. Location: `TOGProfessionMaster.lua`.
- **`/togpm commtest` reported a lost send as "no delivery verdict".** Same root cause, opposite consequence: a `"lost"` probe *did* get a verdict, and it said the queue had given up — but with `delivered == nil` it fell into the "accepted, still waiting" branch and pointed the reader at `/acq status` to hunt a queue that had already moved on. It now prints `LOST — queue gave up after retries` as its own outcome, and the still-waiting message is reworded, because since MINOR 6 a genuinely silent send is usually ChatThrottleLib holding it — which is normal, not broken. Location: `Modules/CommTest.lua`.
- **The two cross-guild broadcasts now take the delivery verdict, so failing federation traffic is visible.** `BroadcastSisterConfig` and `BroadcastSisterRosters` are the only sends TOGPM makes itself — everything else rides DeltaSync, which has its own delivery accounting behind `/togpm dsstatus`. These two passed no callback, which meant AceCommQueue reported a refusal through `geterrorhandler()` itself: correct behaviour by the library, but it lands in the player's bug catcher attributed to the comm layer, and the addon learned nothing about its own allied-guild propagation failing. Both now pass a callback and record a refusal to the **Sync Log** and the debug stream, naming what did not arrive (and, for a roster, **which** allied guild's). This is about visibility, not recovery: both broadcasts are periodic, so a refusal heals itself on the next pass — what was missing was any way to see it happening. A `"suppressed"` verdict is deliberately not treated as a failure, since that is one of our own wrappers dropping a send on purpose. Location: `TOGProfessionMaster.lua`.

- **`/togpm commtest` no longer blames the server for a send the client refused.** The probe exists to answer one question — does this server core relay guild addon traffic? — and its AceComm probe reported a refused send as `NO REPLY`, which is the exact signature of a broken core. It now reads the delivery verdict: a send the client refused prints `NOT SENT — client refused it (reason)`, and the verdict block says plainly that this tells you nothing about the core and points at `/acq status`. A probe that was accepted but produced neither a receipt nor a verdict inside the listen window is now called out too, because that is what a blocked send queue looks like from the outside. Location: `Modules/CommTest.lua`.

- **The offline suite can now test the GUI, and does** — that work took it to 1,087 specs and coverage from 43% to 71%, on the way to the 1,225 this release ships. Three fixtures did most of that: one that draws a tab into a real AceGUI container, one that fakes a live trade-skill session (the state that on Classic can only be reached by casting a profession, and without which none of the Crafting tab runs), and driving `/togpm` through its real dispatcher — **every one of its twenty-four commands, none of which had ever been executed outside the game**. Most of them are diagnostics a user is told to run when something is already broken, which is the worst possible moment for one to throw. The shared test harness gained a widget layer (`env/frames.lua`), so a spec can build a **real** AceGUI widget tree offline: factories return real objects, `SetParent` really re-parents, `GetScript` returns what was set, and an absent method answers `nil` rather than a truthy no-op — which is what makes a multi-flavour `if frame.SetResizeBounds then` feature test pick a real branch offline instead of always taking the retail one. Twelve new specs in `Tests/gui_pool_spec.lua` cover the two helpers written to survive AceGUI's account-wide widget recycling — `GUI.DetachPool` (pooled scroll rows must end up orphaned onto `UIParent`, hidden and unanchored, but still in the pool for the next attach) and `AceGUIFrameScripts` — which is what found the leak above. Nine more in `Tests/gui_scroll_spec.lua` cover `PersistentScroll.Acquire`, the one function five tabs get their scroll frame from and route their pooled-row cleanup through: that releasing the scroll really runs the tab's cleanup, that one tab's cleanup never fires for the next owner of the recycled widget, that a `LayoutFinished` a previous owner overrode **or nilled** is repaired (the v0.3.x regression that cost a tab its scrollbar after a few tab switches), and that a saved scroll position survives a rebuild per key. Eleven more in `Tests/minimap_spec.lua` take `GUI/MinimapButton.lua` from **0% to 91%**, against the real vendored LibDataBroker-1.1 and LibDBIcon-1.0: the click routing (plain left, shift+left, right, and a button with no binding), the tooltip documenting all three, and — the one with history — that LibDBIcon is handed the table that **persists**, seeded from the pre-v0.7.1 field, since LibDBIcon writes the new angle into it when the user drags the button and a throwaway table lost the position on every `/reload`. Eighteen more in `Tests/guildtab_spec.lua` take `GUI/GuildTab.lua` from **0% to 58%**, covering the two functions the Guild tab's claims about your guild rest on: that "who has this profession" is the **union** of recorded skills and known crafters (neither signal alone is complete — most crafters never open their window with the addon watching, and gathering professions have no recipes at all), that a cross-guild alt cannot inflate the headcount an officer recruits on, that a specialisation is inferred from the spec-gated recipes a crafter knows and that a sub-spec beats its parent, and that a skill reading can never render the impossible `375/300` the v1.0.1 fix removed. The whole suite runs on the widget layer rather than a per-spec opt-in, because every AceGUI widget file captures `CreateFrame` as a file-scope local at load, so the model has to be in place before Ace3 loads or no widget is testable at all. Every pre-existing spec passed the switch unchanged.

  Thirteen more in `Tests/shoppinglist_spec.lua` cover the reagent arithmetic behind "what do I still need to buy" — the quantity multiplier, summing a reagent shared by two queued crafts into one line, what the bags already hold across several stacks, and that the shortfall is never negative, because "buy -6 Thorium Bars" is not a shopping list. `BuildReagentList` was made a method to make it reachable; everything around it is rendering.

  Sixteen more in `Tests/reagentwatch_spec.lua` take `Modules/ReagentWatch.lua` from **0% to 78%**, driven through the real `BAG_UPDATE` and `PLAYER_LOGIN` events rather than by calling the internals, so the event wiring is under test too. The subject is the craft-ready alert's latch: it fires **once** when the reagents arrive, stays silent while they are still there (BAG_UPDATE fires constantly — without the latch that is a line of chat every time anything moves in your bags), re-arms only after the bags drop below the requirement, and — a separate code path written for exactly this — does **not** announce on login something that was already sitting in your bags.

  Twenty-four more in `Tests/ahscanner_spec.lua` take `Modules/AHScanner.lua` from **0% to 29%** without needing an auction house: the scan-delay resolution (a configured `0` must not be honoured — that would mean no gap between queries at all), every guard that refuses to start, the queue the scan is built from, and the lowest-buyout selection every cost-to-craft figure rests on. Two of those have field history: a call site once passed `GetItemInfoInstant`'s first return — the item **id**, not the name — and the scanner died on the first `:lower()`; and a bid-only listing carries a buyout of `0`, which counted as a price would report every item as free. A wrong lowest-buyout is invisible in a way a crash is not: it produces a plausible number that simply is not the cheapest listing.

  Twenty-four more in `Tests/cooldownalerts_spec.lua` take `Modules/CooldownAlerts.lua` from **0% to 88%**. Every rule in that module is about not annoying you, and all of them are silent when broken because the code only runs on a timer nobody watches: ding once on the transition to ready, stay quiet afterwards unless a reminder interval was asked for, say nothing in an instance if that setting is on — but **defer** rather than swallow, so it still fires when you leave — and reset cleanly when the cooldown is re-cast so the next expiry gets a fresh first alert. Group rows resolve to the **latest** expiry among their members, matching what the Cooldowns tab counts down to, so the ding lands the moment the row the user is watching reaches zero. Stale entries for characters that are no longer yours are dropped rather than sitting armed forever, never firing and never cleaned up.

  Seventeen more in `Tests/reagenttracker_spec.lua` take `GUI/ReagentTracker.lua` from **0% to 31%** — the two numbers that window exists to show. "Have" is deliberately richer than the shopping list's: it counts the **bank and the mailbox** as well as your bags, because a stack sitting in the bank is not a reason to buy more. "Need" consolidates every reagent across the list, and resolves a reagent's item id from its item **link** when it carries no usable numeric id — reagents arrive from trade-skill scans in exactly that shape, and the failure it prevents is one reagent rendering as two rows that each show part of the requirement.

  Sixteen more in `Tests/settings_spec.lua` take `GUI/Settings.lua` from **0% to 63%**. The headline assertion is that the whole options table passes **AceConfigRegistry's own validator** — the same check the game runs before drawing the panel, across 908 lines of options, where a missing `type` or a nil name anywhere means the Settings panel throws the moment a player opens it and nothing else in the suite would notice. Alongside it, the handlers that actually decide behaviour: the two defaults written as `~= false` / `== true` (invert either and every existing user's crafting UI changes on upgrade), the window-scale coercion that keeps a stale string out of arithmetic, and guild mode — whose `get` must report the **live** DeltaSync state rather than the saved one, so the checkbox cannot claim something the addon is not doing.

  **One branch had never executed offline in the whole history of this suite.** The recipe browser drops any recipe whose spell does not exist on a Vanilla client — that is what keeps a synced later-expansion recipe out of a Classic Era list — but the guard reads `GetSpellInfo and not GetSpellInfo(recipeId)`, and the test harness had no `GetSpellInfo` at all, so it short-circuited and the filter was inert. Every browser spec had been passing with it switched off. The harness now installs it (raised from here), the specs declare which recipes exist on the simulated client, and the filter itself finally has a test.

  Nine more in `Tests/craftscroll_spec.lua` cover `CraftingTab:ScrollToRow` — the first piece of this addon's virtual-scroll code that has ever been testable, because it needs `GetHeight()` to return what was set and the old hollow frame model could not do that. Scroll up with context, scroll down with context, clamp at both ends, and do **nothing at all** when the row is already visible, which if it fired anyway would yank the list out from under the user every time they clicked a recipe they could already see.

  Twenty-one more in `Tests/ahprofit_spec.lua` cover the Profit Planner's `ApplyFilters`, where a wrong answer costs in both directions — a row wrongly hidden is a craft you never make, a row wrongly shown is one you make at a loss. Professions, crafter, price source, search and profitable-only, each alone and combined (they must **all** pass, not any). The rule most at risk is the empty profession set: "nothing ticked" has to match **nothing**, and the natural `if next(set) then` tidy-up inverts it into "show everything" — which looks entirely plausible on screen, because a full list is what you saw before touching the filter.

  Eleven more in `Tests/cooldownfilter_spec.lua` cover the Cooldowns tab's profession filter, which is the **only** place the cooldown taxonomy's expansion gating is applied — so it is all that stands between a Classic Era player and a filter offering Northrend Alchemy Research. Because the suite runs as Classic Era, those are real multi-version assertions rather than a restatement of the table: every later-expansion entry must be inert here while the Vanilla ones still match, and the spec says so out loud by asserting the flavour first, so the "must not match" cases cannot quietly become vacuous if that ever changes.

  Twelve more in `Tests/browservirtual_spec.lua` cover the recipe browser's virtual scroll against the **real** 35-frame pool and a real scroll frame. The trick that makes a list of thousands cheap is that pooled frame `i` shows recipe `firstIdx + i` and is anchored at that recipe's **absolute** place in the content — the frames stay put and the content moves. Position a row by its pool slot instead and the list still looks plausible while showing the wrong thing, which reads as a data bug rather than a scroll bug. Also pinned: a partial row of scroll must not skip an entry, frames past the end of a filtered list are hidden rather than left showing stale recipes, and the tail of a short list renders correctly.

  Fifteen more in `Tests/ahfullscan_spec.lua` cover the full auction scan that builds the local price DB — the source of every cost-to-craft figure in the addon, and arithmetic that goes wrong **silently and by a plausible factor**. An auction is a stack, so the price that matters is `ceil(buyout / count)`; forget the division and a stack of 20 prices the item at twenty times its worth, every craft in the Profit Planner reads as a loss, and nothing errors. The corollary is worth stating out loud because it is what a naive scanner gets backwards: **the cheapest listing is not the cheapest item** — a single bar at 60 is dearer per unit than a stack of 20 at 1000. Also pinned: bid-only auctions (buyout 0) contribute no price rather than a free one, a claimed stack of zero cannot divide by zero, and an item whose only listings are bid-only reaches the price DB not at all rather than as a zero. The **Cata/MoP** scan path gets its own cases rather than sharing the Classic ones, because the API it reads is **0-indexed** while the loop is 1-based: lose that correction and the first listing of every scan silently vanishes from the price DB while the rest of it looks perfectly healthy. A Classic Era player never runs that branch, which is exactly why it is the one nobody would notice breaking.

  Every one of these specs was **mutation-tested**: the behaviour it names was deleted from the source and the spec had to fail. That found **two** of them asserting nothing. One was a sub-spec test that passed with the rule removed, because it was measuring Lua table iteration order rather than the rule; rewritten to control visit order (small contiguous recipe ids land in the table's array part) and asserted in **both** orders, since the rule has to hold whichever recipe the scan reaches first. The other was subtler: two scroll-clamp tests survived deleting the clamp entirely, because AceGUI wires the scrollbar's `OnValueChanged` back into `SetScroll` and the slider clamps to its own 0..1000 range — so the value the test read back was the scrollbar's re-clamp, not what the addon had computed. They were asserting AceGUI's clamping. Fixed by reading the **first** `SetScroll` call rather than the last.

- **Offline suite: eight new specs in `Tests/purge_spec.lua`** covering the delivery contract on both cross-guild broadcasts: that a callback is passed at all, that a delivered message logs nothing, that a refusal is logged naming the payload and the allied guild, that all three `nil` verdicts are told apart (`"suppressed"` is success; `"rejected"` and `"error"` are losses), and that a verdict arriving before the guild DB exists cannot take the callback down. Location: `Tests/purge_spec.lua`.

- **`docs/DEPENDENCY_CONTRACTS.md` records the AceCommQueue adoption at MINOR 5** rather than at the original embed, so a later session can see what is taken up and what is deliberately left.

---

## [v1.0.5] (2026-08-03) - Enchant recipes showed a random item's tooltip; the Crafting tab left a second window open

### Bug Fixes

- **Opening the Crafting tab also popped a second profession window — TSM's, or Blizzard's — and left it there.** Reported on TBC. On Classic there is exactly one way to get a trade-skill session: **cast the profession**. That session (not any frame) is what the tab reads recipes from and crafts through — but the cast fires `TRADE_SKILL_SHOW` / `CRAFT_SHOW`, which is the same event every *other* profession UI listens for. So clicking our tab handed TSM (or Blizzard) their cue too, and the player got two windows. TOGPM only ever hid Blizzard's own frames, and only the one belonging to the current session, so anything else stayed up. The Crafting tab now **claims the session it opens**: for as long as it owns one, Blizzard's `TradeSkillFrame` *and* `CraftFrame` are hidden — re-hidden from an `OnShow` hook, so an addon that shows one later can't leave it up — and TSM's window is hidden through TSM's own public API (`TSM_API.RegisterUICallback`, the only integration point it exposes). Every hide clears the frame's `OnHide` script first, because each of those windows closes the trade-skill session from `OnHide` and that would blank our own tab; if the session is ever observed dying anyway, TSM suppression disables itself for the rest of the play session — a second window beats a Crafting tab with no data in it. The **WoW UI** button releases the claim, so choosing the native window mid-session still works and it stays up. Location: `Modules/Crafting/CraftingEngine.lua`. See `docs/DEPENDENCY_CONTRACTS.md` for the TSM API this is working around.

- **Hovering an enchant in the Professions tab showed a completely unrelated item — a staff, a trinket, whatever happened to share the number.** Reported on TBC; it was present on every flavour. Every recipe key in the shipped recipe data (LibProfessionDB) is the recipe's trade-skill **spell** id, but the browser's link resolver treated that key as an **item** id whenever the entry carried no crafted-item link — and WoW's item and spell id spaces overlap freely, so the lookup silently succeeded on the wrong thing. Spell **13937** is *Enchant 2H Weapon - Greater Impact*; item **13937** is the staff *Headmaster's Charge*, which is precisely what the report's screenshot showed. Crafted-item recipes hid the fault because their link is built from `craftedItemId` and wins first — enchants produce no item, so they fell straight through to the bad lookup. Recipe entries now carry their spell id explicitly, the crafted-item lookup is keyed by `craftedItemId`, and an enchant resolves to its **spell** tooltip (description + reagents). Shift-clicking an enchant likewise inserts the recipe's spell link instead of an unrelated item link. Location: `GUI/BrowserTab.lua`.

- **The recipe list's `[Bank]` button was reading stock for the wrong item.** Same root cause: the button asked TOGBankClassic for stock of `entry.id` — a spell id — so it appeared (or didn't) based on whatever unrelated item shared that number, and the request dialog it opened named that item. It now uses the recipe's `craftedItemId`, so it appears only for recipes that actually produce a bankable item. Location: `GUI/BrowserTab.lua`.

- **The `[TOGPM] crafters` line never appeared on Professions-tab tooltips.** It was looked up by spell id against an item-keyed table, so the lookup always missed and the line silently never rendered. Now keyed by the crafted item, matching the global item-tooltip hook. The `[TOGPM] itemId= spellId=` diagnostic line was reporting the spell id in the **itemId** slot for every recipe; both fields are now correct. Location: `GUI/BrowserTab.lua`.

- **Enchants on the shopping list had no hover tooltip at all** (no crafted item to link). They now show the recipe's spell tooltip. Location: `GUI/BrowserTab.lua`.

- **A guildless player could get sync errors in their bug catcher.** `BroadcastSisterConfig` and `BroadcastSisterRosters` send on `GUILD` and neither checked the player was actually in one. The client refuses such a send — it always did, silently — but **AceCommQueue-1.0 MINOR 5+ now reports a refusal with no delivery callback through `geterrorhandler()`**, so what used to be an invisible dropped message became a visible error, repeating on the ~12-minute config-gossip timer. Anyone who configured allied guilds and then left their guild (or received the list by gossip) would see it. Both now return early when guildless. Location: `TOGProfessionMaster.lua`.

- **Recipes named "… [PH]" were never filtered out of the cache.** The obsolete-name guard that keeps Blizzard's internal placeholders (TEST / QA / DEPRECATED / ZZOLD / OLD) from reaching the UI checks for `[PH]` with `string.find(..., plain)` — and with the plain flag set, the pattern is matched **literally**, so the escaped form `%[ph%]` searched for a percent sign followed by a bracket and matched nothing, ever. Every "Manual: … [PH]" placeholder sailed through the filter and persisted in SavedVariables, where the only way to shift it was a purge. Written plainly now. Found by `Tests/scanner_names_spec.lua`. Location: `Scanner.lua`.

- **Auctioneer pricing never ran for any item the client hadn't cached.** Found while writing `Modules/Price.lua`'s specs. Both Auctioneer bridges build their probe list as `{ itemLink, "item:N:0:0:…", "item:N" }` — and `itemLink` is nil whenever `GetItemInfo` hasn't loaded the item yet, which puts a **nil in slot 1** and makes `ipairs` stop on entry. So the two synthetic item forms, which exist precisely *for* the uncached case, were unreachable exactly when they were needed and Auctioneer was never queried at all. The list is now built by appending, so the synthetic forms are always probed. (Both call sites shared the bug; they now share one builder.) Location: `Modules/Price.lua`.

- **Removed a dead TSM code path.** `tsmAppHelperLoaded` — an `IsAddOnLoaded` probe — was referenced by nothing; readiness is decided by the useTSM / useTSMAppHelper toggles plus the presence of `TSM_API`, which is the real capability test. Location: `Modules/Price.lua`.

- **`Scanner:ResolveProfessionId` called `GetProfessions()` without checking it exists.** Found while writing its specs. `GetProfessions` is the Cata+ API; this addon feature-detects it at every *other* call site — `enumerateHeldProfessions` right below it (whose own comment notes it is a no-op on Classic Era), and `CraftingEngine:GetKnownProfessions` — but not here. This one sits in the hot path of **every** trade-skill and craft-window scan, so on a client without the global nothing would scan at all rather than degrading. Now guarded like its neighbours: absent → fall through to the static profession-name map, exactly as a slot walk that finds nothing already does. Behaviour is identical wherever the API exists. Location: `Scanner.lua`.

- **`HashManager:HasContent` answered "no" as `nil` on some paths and `false` on others.** Found while writing its specs: branches written as `gdb.cooldowns and next(gdb.cooldowns) ~= nil` evaluate to **nil** — not false — when the table is absent, so the same "we hold nothing for this leaf" answer came back with two different types depending on which table happened to be missing. Harmless for `if HasContent(...)`, a trap for any caller comparing against `false` or putting the result on the wire. Every branch now returns a real boolean. Location: `Modules/HashManager.lua`.

### Improvements

- **Guild sync now uses DeltaSync's revision-2 content hash.** Revision 1 renders a number and its string form identically — `{v = 1}` and `{v = "1"}` hash the same — so a genuine difference between two clients can be invisible and the sync silently skipped. Revision 2 (DeltaSync MINOR 16) types each scalar. Both now ride together on every leaf: `HashManager` mints the pair, the wire carries both, a delivered pair is adopted **verbatim** like any other owner-minted token, and every comparison — DeltaSync's own OFFER protocol and our subhash diff alike — uses the **highest revision both ends advertise**. A peer on an older build sends no revision-2 token, so that pair falls back to revision 1 and still agrees; two updated peers get the collision-free comparison. No flag day, no coordination, and no version bump on the wire. One subtlety worth recording: a **roll-up** advertises revision 2 only when *every* contributing leaf has one — a roll-up composed from a mix of revisions isn't comparable to another client's mix, so a half-upgraded guild would otherwise churn; it upgrades itself once the last old leaf is re-minted. This is what lets revision 1 eventually retire across the addon suite. Two now-unreachable helpers (`ComputeCharSkillsHash`, `ComputeCharProfessionsHash`) were removed as part of this — the coverage run flagged them as the only unexecuted lines left in the file, and they were the last revision-1-only minting paths in the addon: a leaf minted through one would carry no revision-2 token and quietly drag its whole roll-up back down. Location: `Modules/HashManager.lua`, `Scanner.lua`.

- **`/togpm dsstatus` now answers "did my sync messages actually arrive?"** DeltaSync-1.0 MINOR 17 added delivery accounting — WoW silently discards addon messages under congestion, and AceComm forwards only a boolean, so a refused send was previously indistinguishable from a delivered one and a sync that had quietly stopped working looked exactly like an idle one. The status block now reports `delivered / refused / not-attempted` with the last refusal's channel, target and size, and adds a plain-language note when the refusals are simply because you're guildless. A new `onSendFailed` hook also logs each refusal to the Sync Log as it happens (capped at the first three, so a guildless player doesn't get one line per message forever). Degrades quietly on an older DeltaSync, which is reported rather than shown as a misleading zero. Location: `Scanner.lua`.

- **Offline test suite added — 634 specs.** TOGProfessionMaster now carries the shared `WoWAPITesting` harness (`Tests/wowapi`, git submodule), `Tests/coverage.lua` (exact line coverage from Lua 5.1 bytecode debug info, not a source-text heuristic), and `Tests/env_togpm.lua`, which boots the **real** addon core offline: the real Ace3 chain, the real AceCommQueue-1.0 and DeltaSync-1.0 from the sibling AddOns folders, the real `Ace:OnInitialize()` with its AceDB and guild-tag hashing. Specs therefore read real tables and compute real hashes rather than hand-copied stand-ins that drift. The specs:

  - `hash_spec.lua` — `Modules/HashManager.lua` at **100%**, including the owner-mints/relay-adopts convergence invariant the cooldown-drift disaster came from.
  - `craftqueue_spec.lua` — `Modules/Crafting/CraftQueue.lua` at **99.2%**, driving the REAL CraftingEngine against stubbed trade-skill APIs, so the queue is tested against the engine rather than against our assumptions about it. Covers the per-item completion model that v0.8.1 fixed twice.
  - `scope_spec.lua` — the display-time visibility gates, run against the REAL LibGuildRoster driven to ready (or deliberately left mid-build). Every bug those gates have had was a question about what to do when the roster *cannot yet answer*, so the cold-start and library-absent paths are asserted explicitly — including that hiding a cross-guild alt must never queue it for deletion.
  - `scanner_merge_spec.lua` — Scanner's merge and normalise half: id extraction, recipe/crafter merges, the cross-guild federation gate, the dropped-profession resurrection guard, alt-group indexing.
  - `price_spec.lua` — `Modules/Price.lua` at **100%**: the source priority ladder, and every optional integration (Auctionator, Auctioneer, TSM) proven inert until the user opts in.
  - `compat_spec.lua` — the version flags and API shims, loaded once per client build (Vanilla → MoP) so a wrong flavour flag or skill cap fails here instead of on someone else's client.
  - `tooltip_spec.lua` — the `[TOGPM]` crafters and IDs lines: the item → recipe → crafter → visibility-gate lookup, deduping, and the deferred-append guard.
  - `browserlist_spec.lua` — the Professions tab's recipe-list pipeline: `BuildFullList` (including the visibility verdict it bakes into each cached row), the tokenised search filter, the skill-tier bands, and the multi-select cache key.
  - `cooldownrows_spec.lua` — the Cooldowns tab's row pipeline (transmute grouping, the spell whitelist, the dropped-profession hide, Salt Shaker's item/spell id collision), the tiebreaking sort, and the supply-mail stack planner.
  - `missingrecipes_spec.lua` — the missing-set subtraction in both scopes, including a recipe stored under its crafted-item id counting as known, and a cross-guild alt NOT covering the guild's gap.
  - `craftingtab_spec.lua` — the Crafting tab's filter and sort, and the Profit Planner's row builder and money formatting.
  - `scanner_sync_spec.lua` — what goes on the wire and what happens to what arrives: absolute-expiry cooldown leaves shipped with the owner's minted token, the adopt-or-ignore rules (including the strict-newer test that stops two peers ping-ponging drifted tokens, and the refusal to let anyone overwrite our own cooldowns), and the subhash diff's `-1` stamp for a leaf we hold no data for.
  - `scanner_cooldowns_spec.lua` — the only place a cooldown is minted: the shared transmute bucket, Ready seeding, the salt-shaker API fallback, and the change-detection that keeps a re-scan from redrawing.
  - `scanner_broadcast_spec.lua` — the send side: the differential hash broadcast, and the serve-side coalescing rules that stop one popular leaf being re-broadcast guild-wide once per requester — including the asymmetry that a CHANGED leaf must always go out immediately (swallowing that is what once stalled two-client cooldown sync), and the orphan-hash self-heal when we're asked for a leaf we hold no data for. Plus sister-roster persistence and the accept gate that rejects a roster for a guild we haven't allied with.
  - `purge_spec.lua` — the only code that deletes another player's data: it refuses to run against an unconfirmed roster, re-validates every flag at sweep time, protects own alts and bank alts of current members, and drops the departed character's leaf HASHES along with the data (a surviving hash is re-minted from surviving data on the next rebuild and resurrects them).
  - `scanner_scan_spec.lua` — the owner-authoritative profession registry and the specialisation read. The delete path is the point: a dropped profession has no window to re-scan, so a wrong "gone" reading destroys data permanently — it therefore deletes only from a read it can trust (locale-independent ids, or an English client) and only after TWO consecutive reads agree, because a partial skill-line read seconds after login looks exactly like a drop.
  - `scanner_names_spec.lua` — recipe-name recovery and the item/spell id-namespace collision behind it (spell 26926 is "Heavy Copper Ring"; item 26926 is "59 TEST Green Shaman Chest").
  - `hashv2_spec.lua` — the revision-2 hash rollout: the revision-1 collision it exists to fix (asserted against the real library, not assumed), that every leaf family carries both tokens, the roll-up's all-or-nothing V2 rule, and the mixed-version comparison in both directions — including the phantom-difference case where getting the fallback wrong would make an old peer and a new one re-sync the same leaf forever.
  - `browserlink_spec.lua` and `craftsuppress_spec.lua` — the two fixes above.

  Run with `lua Tests/wowapi/run.lua` from the addon root (Lua 5.1 only, no busted needed). `Tests` is excluded from packaged builds via `.pkgmeta`. Overall coverage is **4,743 of 14,601** executable lines (32.5%, counting everything the addon ships except the `Locale/` translation tables): Price, HashManager and CraftQueue 100%, CooldownIds 94.7%, Tooltip 68.5%, Scanner 58.8%, CraftingEngine 50.1%, TOGProfessionMaster.lua 48.2%, Compat 44.0%, CooldownsTab 28.5%, MissingRecipesTab 28.2%, AHProfitTab 25.4%, BrowserTab 22.3%, SharedWidgets 18.6%, CraftingTab 14.7%.

  On testing GUI files: the logic in a tab (list building, filters, sort keys) touches no frame — in `GUI/BrowserTab.lua` the first `CreateFrame` sits 300 lines below the last logic function. Those functions are `local` purely because nothing outside the file calls them, which also put them out of the suite's reach. Each such file therefore ends with a small, commented **test seam** exposing them by name. That is deliberately preferred over relocating the logic into `Modules/`: it reaches exactly the same code, changes no call site, and avoids adding a file to all five `.toc` load orders. What stays untested is genuine frame construction, which needs the game client.

- **`docs/DEPENDENCY_CONTRACTS.md` added.** Dependency and third-party-addon repos are read-only from TOGPM: when work here needs a change in one of them, it is written up as a contract (what, why, exact API shape) and applied upstream separately rather than patched locally. Opens with the TradeSkillMaster "suppress the crafting UI for this session" contract that the fix above is working around.

---

## [v1.0.4] (2026-07-28) - Enchanting's Craft button, departed guildmates clearing on their own & the Settings scrollbar

### Bug Fixes

- **Enchanting's Craft button did nothing — the long-standing "every profession works except Enchanting" bug. Fixed.** Enchanting is the one profession whose craft runs through a **secure action button** (it casts `/cast <recipe>` from a secure macro; every other profession crafts from the button's ordinary, insecure `PreClick`). Blizzard's `SecureActionButton_OnClick` only performs the action when the click that arrived matches its key-down/key-up gate — `(down and useOnKeyDown) or (not down and not useOnKeyDown)`, where `useOnKeyDown` falls back to the **`ActionButtonUseKeyDown` CVar**. TOGPM registered the button for `LeftButtonUp` **only**, so for every player with that CVar switched on — **ElvUI** and **Bartender4** both set it, as does Blizzard's own "use key down" option — the click was dispatched, the secure gate discarded it, and no enchant was ever cast. Trade skills were unaffected because their craft happens in `PreClick`, which isn't gated: exactly the reported "I tested alchemy and the craft function works fine, so enchanting may be the only profession not working". The button now registers **both** the up- and down-click while it's in enchant mode, so whichever way the CVar is set (and whichever variant of the gate the client ships) exactly one of the two satisfies it and the enchant casts once. Trade skills keep the single up-click registration so their `PreClick` can't fire twice per click. Verified against Blizzard's `SecureTemplates.lua` and against TradeSkillMaster, whose `SecureMacroActionButton` branches on the same CVar for the same reason. Location: `GUI/CraftingTab.lua`.

- **Guildmates who left the guild kept showing after login until you clicked around — now they clear on their own.** TOGPM never deletes data on its own; it *masks* it by bouncing the database off the live guild roster. Until LibGuildRoster reports its first build complete, that gate deliberately hides **nothing** — a half-built roster can't vouch for anyone, and blanking a legitimate list is far worse than briefly over-showing one. That guard is right; the other half of it was missing. **Nothing told the UI when the cold-start window closed.** The only roster callbacks anyone had hooked were `OnMemberOnline` / `OnMemberOffline` (and only in the Professions tab), so after a login or `/reload` a departed member kept rendering until some *unrelated* event happened to rebuild the list — which is exactly the reported "I saw his name, looked through TOGPM a bit, and then it disappeared". Three fixes: the roster's **ready**, **joined** and **left** transitions now raise a re-scope signal; that signal (`roster`) is routed to every guild-scoped tab instead of only the Guild tab — **Professions, Cooldowns, Missing Recipes** all filter through the same gate and were all missing it; and the Professions tab now rebuilds its recipe-list cache on it, because that cache **bakes each crafter's visibility verdict in at build time**, so a cache warmed during the cold-start window kept serving ex-members for the rest of the session even after the roster went ready. Location: `TOGProfessionMaster.lua`, `GUI/MainWindow.lua`, `GUI/BrowserTab.lua`.

- **The Settings window could clip its lower options with no scrollbar (reported with ElvUI).** AceGUI's scroll frame decides whether to show its scrollbar by comparing the window height against a content height it **cached during layout** — not against what the widgets measure now. Ace3 skinners restyle those widgets *after* AceConfigDialog has laid the options out, which changes their real heights while the cached figure stays at the pre-skin value, so the scroll frame concludes everything fits: no scrollbar appears, the options past the bottom edge are clipped, and the mouse wheel doesn't rescue you either (AceGUI ignores the wheel while the bar is hidden). Opening Settings now re-runs the layout once the window has settled, re-measuring the skinned widgets so the scrollbar comes up. Location: `GUI/Settings.lua`.

### New Features

- **`/togpm whyvisible <Name>` — find out why a character is still being shown.** The display gate keeps several deliberate escape hatches (roster not ready yet, a **sister-guild** tag on the crafter entry, a **stale sister roster**, or being an **alt of somebody still in the guild**) and from the outside they're indistinguishable from "it just isn't purging" — which is what made the bug above so hard to pin down from reports. The command prints each gate's answer for one character, plus the crafter tags actually stored against them and the final `IsVisibleCrafter` / `IsInCurrentGuildScope` verdicts, so a report can name the real cause. Note a `false` verdict also queues that character for the timed purge sweep — the command says so in its output rather than mutating quietly. Location: `TOGProfessionMaster.lua`.

---

## [v1.0.3] (2026-07-15) - Cooldown-sync repair, switched-profession cleanup & cross-guild data-leak fixes

### Bug Fixes

- **Guild cooldown sync has been broken since v1.0.0 — now fixed.** The v1.0.0 "cooldown-sync overhaul" wrapped cooldown *serving* in a timestamp gate: a client would only hand over a cooldown when its own copy was strictly *newer* than the requester's. That comparison can't hold across a guild — it trusts each client's `updatedAt`, but the migration off the old relative-remaining format left every client stamping `updatedAt` at its local receive time (≈now), so an owner's real copy was never "newer" than anyone's stamp and **nobody ever served a cooldown to anybody**. Guild cooldown data silently froze at v1.0.0 and withered as cooldowns expired with nothing replacing them — most people saw only their own. TOGPM now serves cooldowns like every other leaf (prefer-newer, but it never stays silent), and the request advertises what you actually *hold* — real data, not a leftover hash — so a first fetch always resolves and orphaned hashes can't block it. The absolute-timestamp format that stops sync churn is kept; only the broken serve gate is gone. Cooldowns propagate again the moment two updated clients share a guild. Location: `Scanner.lua`, `Modules/HashManager.lua`, `TOGProfessionMaster.lua`, `GUI/Settings.lua`.
- **Synced guild cooldowns no longer vanish because *your* character lacks the profession.** A cooldown that had genuinely synced (e.g. a guildmate's Salt Shaker) could be filtered out on your end if your copy of *their* profession snapshot hadn't caught up — so a bank alt or a fresh login saw an empty Cooldowns tab even though the data was sitting in the database. The dropped-profession hide now applies only to your **own** characters, where the profession read is authoritative and current; guild sync always displays what it received. The owner decides what to broadcast — a viewer shows everything it got. Location: `TOGProfessionMaster.lua`.
- **Fixed a Lua error when hovering the Cooldowns tab's "Ready Only" button.** The button's new tooltip referenced a locale key (`ReadyOnlyTooltip`) that didn't exist, and AceLocale raises its "Missing entry" error on the *access* itself — before the code's own fallback string could run. Added the string and hardened the lookup (`rawget`) so it can never throw regardless of client locale. Location: `GUI/CooldownsTab.lua`, `Locale/enUS.lua`.
- **Alt-group sync (`accountchars`) no longer churns forever.** The alt-group leaf still ran the original v0.7.0 model: a relay **union-added** incoming entries and then **recomputed** the hash on receipt, so every client hashed its *own accumulated view* instead of the owner's canonical one. The leaf therefore perpetually differed between clients and peers re-requested it every sync cycle — a constant background of `accountchars:*` re-sends and repeated full-list subhash broadcasts. It's now **owner-authoritative** like cooldowns and professions: the alt group is minted only by its own account and adopted **verbatim** everywhere else — no union, no recompute — so all clients converge on one hash. Two bonuses fall out of the verbatim *replace* (vs. the grow-only union): a **dropped alt now propagates** guild-wide (the old union could never remove one), and a peer can no longer union stray entries into your *own* alt list. The character purge was also completing this loop wrong — it dropped the alt-group *hash* but left the *data*, so the next cache rebuild re-minted the hash and a purged (left-the-guild) character reappeared; the purge now removes the data too, so a purge sticks. Same release-gated convergence as cooldowns — it settles fully once peers are on the new code. Location: `Scanner.lua`, `Modules/HashManager.lua`, `TOGProfessionMaster.lua`.
- **Guildmates who drop or switch a profession no longer linger in the old profession's data.** When someone unlearned a profession, TOGPM kept listing them as a crafter of its recipes, kept counting them on the Guild tab, and kept showing their profession cooldowns — forever. A dropped profession has no trade-skill window to re-scan, and guild sync could only ever *add* data, never remove it, so the stale entries never cleared. TOGPM now keeps an **owner-authoritative snapshot of each character's current professions** and syncs it on a new `professions:` channel: on login your client reads the professions you *actually* have right now (window-less — it doesn't need you to open anything) and broadcasts the complete set, so a profession you dropped is removed for everyone. Your recipes disappear from the Professions browser, your headcount drops off the Guild tab, the recipes you no longer cover reappear in Missing Recipes, and (below) your profession cooldowns drop off the Cooldowns tab. Heavily guarded against false removals: it only acts on a **confident, complete** read (never a partial early-login scan — a profession must be absent from *two* consecutive reads before it's removed), so a profession you still have but simply haven't opened is never touched. Location: `Scanner.lua`, `Modules/HashManager.lua`, `GUI/GuildTab.lua`, `GUI/MissingRecipesTab.lua`, `TOGProfessionMaster.lua`.
- **Dropping a profession now also clears its cooldowns.** Unlearn Alchemy and its transmute drops off the Cooldowns tab; the same applies to every profession cooldown — Tailoring's Mooncloth / specialty cloths / Dreamcloth, Enchanting spheres, JC prisms and daily cuts, Inscription research, Blacksmithing ingots, Leatherworking Magnificence, and the **Salt Shaker** (whose Use effect requires Leatherworking 250, so losing LW means you can't use it). Each cooldown is matched to its profession. For **your own** characters the row is hidden immediately (checked against your live, authoritative profession read); a **guildmate's** dropped cooldown clears once their client rescans and re-broadcasts without it — the viewer-side hide is deliberately limited to your own toons so a guildmate's genuinely-synced cooldown is never hidden just because your copy of their profession snapshot lagged. Location: `Data/CooldownIds.lua`, `GUI/CooldownsTab.lua`, `TOGProfessionMaster.lua`.
- **On accounts with characters in more than one guild, each toon showed profession/cooldown data from the OTHER guild.** The "guild only" filter on the Professions tab (and the Cooldowns, Guild, and Missing Recipes tabs, plus item tooltips) failed to filter out data belonging to a different guild. Root cause: the database is a single account-wide table (all your toons write into it), and the display-time guild gate `IsVisibleCrafter` short-circuited with *"own alts are always visible, regardless of guild."* So when you were logged into a Guild A character, your Guild B alts — and any recipe or cooldown only they knew — leaked into Guild A's view. The Cooldowns "guild" view was worse still: it carries no guild tag and returned the *entire* account-wide cooldown table with no scoping at all, so even other-guild *members'* cooldowns (synced while you were on a Guild B toon) rendered under Guild A. Fixed with a single roster-truth scope test, `addon:IsInCurrentGuildScope` — a character counts only when LibGuildRoster confirms it's in your current guild (or a configured sister guild), your own alts included. It's applied to every guild-scoped view: the Professions **guild/missing** views (the **Mine** view still shows all your alts across every guild), item tooltips, the Cooldowns guild view, the Guild-tab profession headcounts, and the Missing Recipes "known by the guild" test. The check is read-only — a hidden cross-guild alt is never purged, so its data survives for when you log into that guild — and cold-start-safe (before the roster finishes its first build nothing is hidden; the tabs re-scope once it's ready). Note: because cooldowns/skills carry no guild tag, an own bank alt that is *guildless* (not in the guild) is also scoped out of the guild views — it remains in the **Mine** view. Location: `TOGProfessionMaster.lua`, `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`, `GUI/GuildTab.lua`, `GUI/MissingRecipesTab.lua`, `Tooltip.lua`.

### Improvements

- **Fixed a 1–2 second freeze the first time you open the Professions tab.** The background cache-warmer builds one profession at a time, and after *each* one it forced a **full tab teardown-and-rebuild** (`ReleaseChildren` + redraw of every dropdown, the toolbar, and the scroll pool). With the tab open while the warm ran, that was ~one full rebuild *per profession* back-to-back — a dozen complete UI rebuilds in a row, which is the hitch (the list build itself is effectively instant). The warm now refreshes **only** when the profession it just built is the exact view you're looking at, collapsing that storm to a single redraw; the other professions still warm silently into the cache and appear instantly when you switch to them. Location: `GUI/BrowserTab.lua`.
- **Recipe-browser build does fewer redundant roster lookups.** Each crafter's visibility/guild-scope checks (`IsMyCharacter`, `IsVisibleCrafter`, `IsInCurrentGuildScope`) are now memoized per character within a build, so a crafter known across many recipes is evaluated once instead of once per recipe. Location: `GUI/BrowserTab.lua`.
- **Serve-side coalescing cuts redundant guild broadcasts.** Serving a leaf (or a roll-up's subhash list) is a guild-wide broadcast, but it's request-driven per peer — so when many clients ask for the same thing at once (common in a mixed-version guild, where the one client actually holding real cooldown data gets asked by everyone), it was re-broadcast to the *whole guild* once per requester. TOGPM now suppresses a repeat of the same leaf or roll-up subhash list within a short window — everyone already got the first copy — collapsing those request bursts to a single send. It targets burst amplification (e.g. a login storm); the steady per-cycle re-requests from un-converged old clients still settle only on release. Location: `Scanner.lua`.
- **The new profession snapshot is owner-authoritative and fully backward-compatible.** Each character's profession set is minted only by that character's own client and adopted verbatim by everyone else — hashes are never recomputed on receipt, the same convergence-safe model the cooldown sync uses (recompute-on-receive is what caused past drift/redraw churn). It rides a **separate** `professions:` sync leaf, so un-updated guildmates are completely undisturbed — their existing sync is byte-identical to before and there's no cross-version churn. Un-updated clients simply don't get the switched-profession cleanup until they update. Location: `Scanner.lua`, `Modules/HashManager.lua`.

---

## [v1.0.2] (2026-07-09) - Fix: Auctionator error when opening Enchanting with crafting takeover on

### Bug Fixes

- **Opening Enchanting with crafting takeover enabled threw an Auctionator error (`attempt to index global 'CraftReagent1'`).** On Vanilla/TBC the Enchanting "Craft" window's frames (`CraftReagent1..N`) are created by the load-on-demand `Blizzard_CraftUI` addon, and the *only* thing that lazy-loads it is UIParent's built-in `CRAFT_SHOW` handler. When crafting takeover is on, TOGPM unregisters that handler so Blizzard's window doesn't pop over its own tab — which also removed the loader, so any other addon that hooks `CRAFT_SHOW` (Auctionator's `CraftShown`) ran while those globals were still `nil` and errored. TOGPM now assumes UIParent's load responsibility: it loads `Blizzard_CraftUI` itself so the frames exist for co-installed listeners, then unregisters `CraftFrame`'s own `CRAFT_SHOW` so it still won't auto-pop a second window. Gated on Vanilla/TBC (`HAS_CRAFT_WINDOW`) and the takeover path only, so default hands-off users and Wrath+ clients are unaffected; the escape-to-Blizzard button still works (it summons the window via `UIParent_OnEvent`, which doesn't depend on that registration). Location: `Modules/Crafting/CraftingEngine.lua`.

---

## [v1.0.1] (2026-07-05) - Specialization detection fixes, full guild coverage & crafter search

### New Features

- **Search the Professions tab by crafter name.** Typing a guild member's name into the recipe search box now lists every recipe that player can make — crafter names are folded into the same cached, per-keystroke filter, so there's no added cost, and it honours the current view/visibility. Set the Profession dropdown to **All** and type a name to audit "what can this character craft?" across every profession at once. Location: `GUI/BrowserTab.lua`, `Locale/enUS.lua`.

### Bug Fixes

- **Alchemy specializations were detected with the wrong spell IDs.** The spec scan checked `28682` / `28683` — which are actually **"Combustion"** and **"Leap"**, not alchemy specs — so Transmutation and Potion Masters were never detected and fell to Unspecialized (only Elixir Master, `28677`, happened to be correct). Corrected to the DBC-verified `28672` / `28675` / `28677` (Transmutation / Potion / Elixir Master) in the spec scan, the Guild tab's canonical spec list, **and** the transmute-proc cooldown table (which was keying the every-transmute proc on "Leap"). Location: `Scanner.lua`, `GUI/GuildTab.lua`, `Data/CooldownIds.lua`.
- **Mooncloth Tailoring could never be detected.** The Tailoring spec list used `26802` — **"Detect Amore"**, a Love-is-in-the-Air holiday spell — where Mooncloth's real id `26798` belongs, so Mooncloth tailors were never categorised, and anyone who owned the holiday spell risked a bogus tag. Fixed to `26797` / `26798` / `26801` (Spellfire / Mooncloth / Shadoweave) in the spec scan, the Guild tab list, the recipe-tagging pipeline, and the cloth-cooldown table. Location: `Scanner.lua`, `GUI/GuildTab.lua`, `Data/CooldownIds.lua`, `tools/build_authoritative_data.py`.
- **Cloth-cooldown "guaranteed 2×" bonus was mapped to the wrong specs.** Primal Mooncloth's bonus was keyed to Spellfire's spec id and Spellcloth's to the holiday spell, so Mooncloth tailors got no bonus indicator and Spellfire's never lit up. Each cloth cooldown now maps to its own spec — Mooncloth → Primal Mooncloth, Spellfire → Spellcloth, Shadoweave → Shadowcloth. Location: `Data/CooldownIds.lua`.
- **Archaeology didn't appear on the Guild tab.** The skill-name → profession map was missing Archaeology (`794`), so the gathering scan never recorded it on Cata/MoP clients. Added. Location: `Scanner.lua`.
- **Skill levels rendered an impossible cap like "375/300".** A missing or stale `skillMax` defaulted to the hard-coded Vanilla cap of 300, which then synced guild-wide and displayed *below* the actual rank on TBC/Wrath. The stored fallback is now the rank (a cap can't be below the current skill), and the Guild tab shows every skill against **this expansion's real cap** (`addon.SKILL_CAP`: 300/375/450/525/600 for Vanilla…MoP) instead of the per-character value. Location: `Scanner.lua`, `Compat.lua`, `GUI/GuildTab.lua`.
- **Gathering skills were missed when a skill header was collapsed.** `GetSkillLineInfo` hides a collapsed header's children, so a character with "Professions" or "Secondary Skills" collapsed dropped Skinning / Herbalism / Fishing / Archaeology from the scan. It now expands all headers first (`ExpandSkillHeader`), guarded against the re-entrant `SKILL_LINES_CHANGED` that expansion fires. Location: `Scanner.lua`.

### Improvements

- **The Guild tab now lists EVERY profession, even at 0.** Previously only the gathering professions were force-shown; now every profession available on this client appears with a headcount (0 when nobody has it), so the guild-wide "who has what" view surfaces crafting-profession coverage gaps too. Location: `GUI/GuildTab.lua`.
- **TBC/Wrath specialization recipes now attribute their crafters (requires ProfessionDB v1.2.2).** The recipe data only tagged Vanilla-era spec plans; TBC and Wrath moved the spec gate onto the *crafted item*, so ~65 TBC and ~72 Wrath spec recipes — Lionheart weapons, Dragonscale/Elemental/Tribal leatherworking, Gnomish/Goblin engineering, Mooncloth tailoring — shipped untagged and their crafters showed as Unspecialized. The ProfessionDB generator now reads the crafted item's requirement as well. **Update to ProfessionDB v1.2.2** to pick this up. Location: `tools/build_authoritative_data.py` (ProfessionDB).

---

## [v1.0.0] (2026-07-01) - First full release: Guild professions tab, skill-tier filter & Cooldowns reagent overhaul

**TOG Profession Master reaches 1.0 — its first full release.** A milestone worth marking, and still growing. A new **Guild** tab drills from a profession headcount down to each specialization and the individual crafters — with their skill levels — and now tracks the gathering professions (Herbalism, Skinning, Fishing) that have no window to open; a **skill-tier filter** declutters the Professions browser; the **Cooldowns tab** gets a batch of reagent improvements — every reagent shown for multi-reagent crafts (Brilliant Glass, the specialty cloths), an at-a-glance "you already have this" highlight, a tidier reagent popup, and a fix for the supply-mail button that looked up the wrong item; and under the hood, profession-cooldown sync was overhauled to kill a convergence bug that churned CPU and redraws on busy guilds.

### New Features

- **New Guild tab — the guild's crafting capacity, from headcount down to the people.** Tallies how many guild characters have each profession, then lets you drill in: click a **profession** to expand its **specializations**, then a specialization to list the **characters** in it. Every specialization is shown **even at 0**, so coverage gaps are obvious ("nobody's an Axesmith"). Names are coloured exactly like the Professions tab — white online, grey offline, brand-colour **You** — with an online alt surfacing its offline main, and each name carries that character's **skill level** (`You (300/300)`). A character's spec comes from their recorded specialization *or* is inferred from the spec-only recipes they're known to craft, so even guildmates who don't run the addon get categorised. Counts are the **union of synced skills and known recipe crafters**, the tracked-character total sits in the status bar, column headers and a dedicated **help (`i`) tooltip** explain the view, and it's localized. Location: `GUI/GuildTab.lua`, `Scanner.lua`, `GUI/MainWindow.lua`.
- **Gathering professions are now tracked — see who herbs, skins, and fishes.** Herbalism, Skinning, Fishing (and Archaeology on Cata/MoP) have no trade-skill window to open, so the recipe scan never saw them. They're now read from the character's **skill lines** (`GetSkillLineInfo` — `GetProfessions` is a no-op on Classic Era) and shown on the Guild tab, **always listed even at 0** so the gap is visible. The skill levels sync guild-wide through a new **owner-authoritative `skills:` leaf** that mirrors the cooldown / alt-group leaves — you record your own, it's relayed by anyone — so once a guildmate offers theirs up, everyone sees it. Mining stays on its existing Smelting path. Location: `Scanner.lua`, `Modules/HashManager.lua`, `GUI/GuildTab.lua`.
- **Missing Recipes now has Personal / Guild sub-tabs.** The Missing Recipes tab gained a sub-tab switch: **My Character** (the existing per-character "what am I missing?" view) and **Guild** — a guild-wide list of recipes **nobody in the guild knows**, filterable by profession (or **All Professions**, which tags each row with its profession) and searchable, so officers can spot coverage gaps at a glance. The Guild view drops the character dropdown and the "Can learn now" filter (both are per-character) and computes "missing" as any recipe in the shipped universe with zero crafters across the whole guild. Your sub-tab choice persists across sessions. Location: `GUI/MissingRecipesTab.lua`.
- **Missing Recipes hides recipes your specialization can never learn.** A Tribal leatherworker no longer sees Elemental or Dragonscale patterns; an Armorsmith no longer sees Weaponsmith plans, etc. Recipe scrolls carry their required spec in the game data (`ItemSparse.RequiredAbility`), which the ProfessionDB pipeline now ships as a `requiredSpec` field; the My Character view compares it against your recorded spec and hides mismatches (guild view and "Show All" keep everything). Understands the Blacksmithing sub-spec hierarchy — a Swordsmith still sees general Weaponsmith recipes. Covers Leatherworking, Blacksmithing, Engineering, and Tailoring across Vanilla/TBC/Wrath (specializations were removed in Cata). **Requires the updated ProfessionDB** (regenerated data + `LibProfessionDB` load of the new field). Location: `GUI/MissingRecipesTab.lua`, `Scanner.lua`, `tools/build_authoritative_data.py` (ProfessionDB).
- **Filter the Professions browser by skill tier.** A new multi-select **Skill tier** dropdown in the Professions toolbar shows only recipes in the trainer ranks you tick (Apprentice / Journeyman / Expert / Artisan, plus Master / Grand Master / Illustrious / Zen Master on later clients) — untick the lower tiers to hide their recipes and cut the clutter. Tick multiple tiers (the menu stays open), with **Select All / Clear All** at the bottom; only tiers your client can reach are offered, your selection persists across sessions, and recipes with no known skill level always stay visible. Localized in all shipped languages. Location: `GUI/BrowserTab.lua`.
- **Cooldowns tab now shows every reagent for multi-reagent crafts.** Brilliant Glass (six gems) and Primal Mooncloth / Spellcloth / Shadowcloth (three reagents each) previously showed only one reagent — or none — and no mail button. They now render as click-to-expand **`[+]` rows** whose popup lists every reagent with its own [AH] / [Bank] / mail controls, matching how transmutes already work. Prismatic Sphere and Void Sphere, which showed no reagent at all, now display theirs. Location: `Data/CooldownIds.lua`, `GUI/CooldownsTab.lua`.
- **Reagents you already have are highlighted.** In the Cooldowns reagent popup, a reagent name turns **white (from grey)** when you're holding enough of it in your bags to fill the supply mail — so you can see at a glance which reagents you can send. Location: `GUI/CooldownsTab.lua`.

### Bug Fixes

- **Profession-cooldown sync no longer churns the client (or redraws the UI) every second.** On active guilds, cooldown sync never converged: cooldowns are stored as absolute expiry timestamps but were transmitted as a countdown and rebuilt against each receiver's clock, so every relay hop added the transmission latency, the value ratcheted upward, its hash changed, and the peer-to-peer negotiation re-fired forever — pegging CPU and tearing down / rebuilding the open tab about once a second. Cooldowns are now **owner-authoritative**: the owner ships the absolute expiry plus its own hash, and receivers **adopt both verbatim** instead of reconstructing them, so the hash converges in one exchange and stays quiet. Legacy-format cooldowns from un-updated peers are dropped rather than merged. Location: `Scanner.lua`, `Modules/HashManager.lua`.
- **Your own cooldown starting/finishing now refreshes the Cooldowns tab.** Using a transmute or Salt Shaker committed the cooldown to the database but raised no UI signal — the constant sync churn used to redraw the tab anyway, so it went unnoticed; with that churn fixed, the tab stopped updating until the next guild event. A local cooldown scan that actually changes a value now fires a **cooldowns-scoped** refresh, plus a short follow-up re-check for a cooldown the client reports a beat late. Location: `Scanner.lua`.
- **Salt Shaker cooldown detected on more Classic builds.** The scan called only `C_Container.GetItemCooldown`; where that's absent or returns nothing it fell through to showing "Ready". It now falls back **on the result** to the global `GetItemCooldown`. Location: `Scanner.lua`.
- **Search fields keep focus while guild data streams in — fixed for every tab.** The earlier fix relied on `GetCurrentKeyBoardFocus`, which isn't available on all Classic flavors, so it silently no-op'd (the Professions search still went "unbound"). The focus-aware refresh deferral now lives in the shared `StyleSearchBox` helper that every search box already uses, keys off the reliable `EditBox:HasFocus()`, and resets the deferral counter on each keystroke so continuous typing is never interrupted. Covers Professions, Missing Recipes, Crafting, and Profit Planner. Location: `GUI/SharedWidgets.lua`, `GUI/MainWindow.lua`.
- **Missing Recipes recipe names now colour by the crafted item's quality.** Names were tinted by the recipe-scroll item's own quality, so e.g. "Pattern: Molten Helm" (a common/white scroll that produces an epic helm) showed white instead of purple, and uncached scrolls showed white inconsistently. They now use the produced item's quality — matching the crafting window — falling back to the scroll's quality for recipes with no crafted item (enchants). Location: `GUI/MissingRecipesTab.lua`.
- **Missing Recipes no longer lists recipes you (or the guild) already know.** Recipes whose spell ID is above 25000 — e.g. several patch-added Vanilla cooking recipes like **Smoked Sagefish** (spell 25704) — were wrongly appearing in the missing list even when known. Root cause: the Classic-Era "untagged post-Vanilla" existence gate (`spellId > 25000`) sat inside the same `elseif` chain as the "already known" filter; when a recipe passed that gate (the recipe genuinely exists), the chain short-circuited and the known-filter was never evaluated. The known-filter is now an additive guard that always runs for recipes that survive the version gates — the same fix pattern the "Can learn now" filter already used. Location: `GUI/MissingRecipesTab.lua`.
- **Search fields no longer lose focus mid-typing during guild sync.** On a busy guild, incoming sync fired a window refresh that rebuilt the active tab's toolbar — including its search box — dropping keyboard focus so further keystrokes fell through to keybinds ("unbound"). The refresh now defers while a search field in the window is focused (the same way it already defers while a dropdown pullout is open), so typing isn't interrupted. Location: `GUI/MainWindow.lua`.
- **Fixed the cooldown reagent-mail button reporting "You have no item:1 in your bags."** The mail button inside the reagent-breakdown popup called the mail helper with a missing argument, which shifted the reagent's item ID out of position — so it looked up item "1" (which nobody has) instead of the real reagent. It now passes the full argument set and attaches the correct reagent. This is distinct from the v0.10.10 `C_Container` bag-scan fix — different button, different cause. Location: `GUI/CooldownsTab.lua`.
- **Missing Recipes stops re-rendering several times a second (and the scroll no longer creeps to the bottom).** The list rendered item names and quality colours through WoW's asynchronous `GetItemInfo`, which returns nothing until the client caches each item — so every row stayed "pending", every cache-fill event (from any addon) fired another full re-render several times a second, and that churn slowly walked the scroll position down to the bottom while colours flickered white. Names and quality colours now come from the synchronous, offline **LibItemDB** (the `ItemDB` dependency) on the first paint, with `GetItemInfo` only as a fallback for items LibItemDB doesn't carry — so a drawn list is stable immediately, doesn't refresh on unrelated item loads, holds its scroll position, and shows the correct quality colour right away. Location: `GUI/MissingRecipesTab.lua`.
- **Basic Campfire no longer appears as a Cooking "recipe."** It's the learned campfire ability (it produces no item), not a craftable, so it never belonged in the recipe list. It's now excluded from the shipped data in every game version, and `LibProfessionDB` was hardened so a recipe present only in a locale name file (but not the structural `_core` set) is no longer resurrected as a dataless phantom — which is why it kept showing with a blank skill even after the data drop. **Requires the updated ProfessionDB.** Location: `tools/build_authoritative_data.py`, `LibProfessionDB-1.0.lua` (ProfessionDB).
- **Crystal Infused Bandage no longer shows on Classic Era.** This is a TBC First Aid recipe (skill 300→360, Netherweave-based); the Anniversary Classic client ships its data even though it isn't learnable in Vanilla, so it leaked into the Classic missing list. It's now excluded from the Vanilla data only — TBC and later clients still get it. **Requires the updated ProfessionDB.** Location: `tools/build_authoritative_data.py` (ProfessionDB).

### Improvements

- **Redraws are scoped to what actually changed.** `GUILD_DATA_UPDATED` now carries a change-scope (cooldowns / recipes / skills / alt-groups), and each tab skips refreshes it doesn't render — so a cooldown sync no longer tears down and rebuilds the thousands-of-rows recipe Browser, and a skills sync only touches the Guild tab. Tab switches still always redraw from live data, so nothing goes stale. Location: `GUI/MainWindow.lua`, `GUI/BrowserTab.lua`, `Scanner.lua`.
- **Cooldown sync send-storm curbed.** Un-updated peers were pulling every cooldown leaf each round (and being served all of them). The request and serve paths now gate cooldown leaves on a delivered timestamp, so a converged client neither pulls stale copies nor re-serves them, and old clients that can't parse the new format are no longer fed a stream of leaves. Location: `Scanner.lua`.
- **Sync Log gets a Pause button.** *Settings → General → Sync Log.* Freezes the live view so a text selection survives long enough to copy; entries keep accumulating while paused and the view catches up on unpause, with a "(paused — N buffered)" note in the title. Location: `GUI/Settings.lua`.
- **Spec breakdowns fill in for the whole guild, not just addon users.** The Guild tab now infers a crafter's specialization from the spec-only recipes they're known to craft (the `requiredSpec` the Missing tab already uses), so a Tribal leatherworker who's never run the addon still lands under Tribal instead of Unspecialized. Location: `GUI/GuildTab.lua`.
- **Tidier reagent popup on the Cooldowns tab.** Removed the redundant per-reagent status column (readiness is already shown on the main cooldown row) and widened the reagent column so long names like "Bolt of Imbued Netherweave" sit on one line instead of wrapping — all within the existing popup width. Location: `GUI/CooldownsTab.lua`.
- **Profession-spec detection now covers Leatherworking & Blacksmithing.** The spec scan learned the Vanilla LW specs (Dragonscale / Elemental / Tribal) and BS specs (Armorsmith / Weaponsmith → Swordsmith / Hammersmith / Axesmith) that feed the new Guild tab's breakdown. Harmless on Cata+, where these specializations were removed (the scan simply finds none). Location: `Scanner.lua`.
- **Cooldown group rows keep their proper icon.** Reworked the cooldown-row icon resolution so multi-reagent cloth cooldowns rendered as `[+]` group rows still show the produced-bolt icon override instead of Blizzard's generic net/cloth spell icon. Location: `GUI/CooldownsTab.lua`.
- **Migrated to DeltaSync's multi-host API (requires DeltaSync v4.0.0+).** DeltaSync v4.0.0 (LibStub MINOR 15) made the library multi-host: each addon now creates its own **isolated sync host** instead of sharing one singleton, so TOGPM no longer clobbers — or gets clobbered by — another DeltaSync-using addon in the same client (previously whichever addon initialized last owned the shared namespace). TOGPM now creates its host via `NewHost` and routes everything through it. **This requires the standalone `DeltaSync` addon at v4.0.0 or newer** — on an older DeltaSync, TOGPM's guild sync stays disabled (it will *not* silently fall back to the clobbering singleton path) until you update the dependency. The wire format is unchanged, so a v15 host still syncs with peers exactly as before. A new **`/togpm dsstatus`** command reports the host's namespace, the DeltaSync MINOR, the comm prefixes and P2P state, so you can confirm the multi-host setup at a glance (and prove isolation by running it next to another DeltaSync addon's status). Location: `Scanner.lua`.

---

## [v0.10.10] (2026-06-30) - Live-refresh fixes, leaner recipe sync & a live Sync Log

Follow-up to v0.10.9's guild-mode work. With sync finally flowing on private servers, testing surfaced that incoming guild data was being ingested into the database but the **Professions tab didn't show it** until a `/reload` — switching tabs didn't help either. The data was live in memory the whole time; the bugs were all in the Browser's recipe-list cache (a performance snapshot the Professions tab renders from, separate from the live data the Cooldowns/Missing Recipes tabs read directly). Sync itself was never the problem. This release also makes recipe sync **much leaner** with an optional per-player drill-down, turns the Sync Log into a live, copyable diagnostic, and adds pickers for the crafter-alert sound and on-screen visual.

### New Features

- **Sync Log is live, persistent, and copyable.** *Settings → General → Sync Log.* The window now updates in real time as sync events happen — no more clicking to refresh — remembers its position and size across `/reload`, and its contents are selectable and copyable (read-only) for pasting into bug reports. Entries are also far more informative: **sends now show what actually went out** — a crafter transfer names its **profession** (`crafters:165 (Leatherworking)`) instead of a bare id, and a per-player transfer names the exact player — instead of a meaningless "0 B"; the hash-offer and sub-hash sends are logged for the first time; and a dedicated **size column** reports the real byte size of **every** message — sends included (which previously reported nothing) — beside the payload type, all under a **column-header row** (Time / Event / Size / Peer / Detail) above the live box. The **send**-size figures specifically require **DeltaSync v3.2.1+** (which now returns the serialized size to the host) — that dependency is *only* for those send numbers in the Sync Log; on an older DeltaSync they show "—" and everything else in the addon behaves identically. Location: `Modules/SyncLog.lua`, `GUI/Settings.lua`, `Scanner.lua`.

- **Choose your crafter-alert sound and visual.** *Settings → Alerts.* Two new dropdowns let you pick which **sound** (Chime, Ready Check, Raid Warning, Auction Bell, Whisper, Map Ping) and which **on-screen visual** (full-screen flash in gold / red / blue, a raid-warning banner, top-center error text, or a taskbar flash for when you're alt-tabbed) fire when a guild crafter comes online. Selecting an option **previews it**, and each dropdown greys out while its matching suppress toggle is on. The old "Suppress screen flash" toggle is renamed "Suppress alert visual" to match. Localized. Location: `GUI/Settings.lua`, `TOGProfessionMaster.lua`.

- **Jump from the Profit Planner straight to the Crafting tab.** Clicking a row in the Profit Planner now opens that recipe directly in the Crafting tab, ready to craft (shift-click still links the item in chat — the tooltip spells out both). If you've hidden the Crafting tab (*Settings → Crafting*), it tells you how to bring it back instead of silently doing nothing. Location: `GUI/AHProfitTab.lua`, `GUI/CraftingTab.lua`.

### Bug Fixes

- **Professions tab now updates live as guild data arrives.** Two root causes, both fixed: (1) the background cache rewarm rebuilt the recipe list but never re-rendered the open tab, so freshly-synced recipes sat in the cache unseen; the rewarm now redraws the visible tab the instant the viewed profession's list is rebuilt — and does so **without losing your scroll position**. (2) The rewarm's debounce timer was **starved on actively-syncing realms**: every data update reset a 10s timer, so when updates arrived faster than that (a busy guild, or a private server catching up), the rebuild *never fired at all* — which is why even switching tabs showed nothing and only a `/reload` worked. The debounce is now capped so a rebuild always lands within ~10s, even under continuous traffic. Location: `GUI/BrowserTab.lua`.
- **Purge buttons now clear the Professions display immediately.** "Purge all guild data" and "Purge my character data" did clear the database (Cooldowns and Missing Recipes emptied instantly), but the Professions tab re-rendered stale rows because its recipe cache isn't keyed on the database and wasn't being invalidated. The cache is now wiped on purge before the refresh, so the tab reflects the empty state at once. Location: `GUI/BrowserTab.lua`, `GUI/Settings.lua`.
- **"All Professions" view now reflects your own freshly-scanned professions.** Scanning a profession locally (opening its window) committed the recipes to the database but raised no UI-refresh signal — only *received* sync did — so the cached "All Professions" list stayed stale. Most visible right after a purge: the All Professions filter showed "no data yet" while selecting a specific profession showed the recipes (that filter rebuilt fresh on a cache miss). Now a local scan that actually changes your recipe set refreshes the UI on the same path a peer update uses, gated on a real change so crafting's repeated scan events don't churn the open tab. Location: `Scanner.lua`.
- **Professions tab now reflects members going online and offline.** Each crafter's online status is baked into the recipe-list cache when it's built, so a roster change alone didn't update the tab — someone logging off kept showing as online until the next data change or `/reload`. Roster online/offline transitions now invalidate and refresh the tab (debounced, and only while it's on screen so login/logout bursts don't thrash the pre-warm), so status reflects within ~2s. Location: `GUI/BrowserTab.lua`.
- **Cooldown supply-mail now finds your reagents on older TBC / Classic clients.** On builds without `C_Container` (older TBC and some private servers), the legacy `GetContainerItemInfo` returns only 7 values — **no item ID** — so the mail helper's bag scan matched nothing and reported *"you have no &lt;reagent&gt; in your bags"* even when you had it. (The reagent count shown on the row uses `GetItemCount` and was correct all along, which is why it looked contradictory.) The compat shim now derives the item ID from the item link when the API omits it, so `.itemID` is always populated — fixing the mail scan on every supported client (and any other bag lookup that keys on item ID). Location: `Compat.lua`. Thanks to Bzum for the report.

### Improvements

- **Leaner recipe sync — per-player drill-down.** Previously, when *anyone* in the guild changed a recipe, peers re-fetched that entire profession's crafter set — on a large guild a single transfer of ~90 KB. Recipe sync now negotiates a **per-player hash list** under each profession and pulls **only the players whose recipes actually differ**, newest-scanned first and each as its own small message — so a one-person, one-recipe change ships just that player's recipes instead of the whole profession, the data populates incrementally, and traffic interleaves far better on congested or slow servers. It's **fully additive and backward-compatible**: feature-detected, so it engages only between updated clients and falls back to the existing whole-profession path for anyone else — no coordinated guild-wide update required, no wire-format break, no namespace bump. Location: `Scanner.lua`, `Modules/HashManager.lua`.
- **Consistent TSM setting labels.** The two TradeSkillMaster pricing toggles now both read "TSM" — *"Use TSM pricing"* and *"Use TSM App Helper pricing"* — instead of one spelling out "TradeSkillMaster" and the other abbreviating. Location: `GUI/Settings.lua`.
- **Crafter column fills the available width.** The Professions tab's crafter summary used to show a fixed "2 names + N more"; it now fits **as many crafter names as the column's current width allows**, with a greyed "+N" for the rest, and re-fits live when you drag the window wider or narrower. Location: `GUI/BrowserTab.lua`.

---

## [v0.10.9] (2026-06-29) - Guild-only sync mode for private servers

Resolves the "nothing syncs on Whitemane" investigation. Diagnostics confirmed that Whitemane (and similar emulated **Cataclysm** servers) **deliver addon messages over GUILD fine but silently drop them over WHISPER** — and TOGPM's sync is hash-then-fetch, where the fetch request rides WHISPER. Hash offers went out on guild chat and arrived, but the follow-up data request never landed, so members kept broadcasting while nothing ever came back. This release adds an opt-in toggle that reroutes the whisper-based sync traffic onto the guild channel.

### New Features

- **Guild-only sync mode** — *Settings → General → Sync.* For private/emulated servers that don't deliver addon whispers (e.g. Whitemane "Maelstrom"). When enabled, DeltaSync's directed channels (QUERY / RESPONSE / DELTA / OFFER / HANDSHAKE) are rerouted from WHISPER to GUILD, with each message stamped for its intended recipient so other members ignore it — directed delivery over a broadcast transport. **Opt-in and OFF by default**, so nothing changes on retail/Classic Era or any server where whispers work. The setting is **realm-scoped** (enable it once, all your alts on that realm inherit it) and **feature-detected** — the toggle is hidden unless the installed DeltaSync supports guild-mode (**requires DeltaSync v3.2.0+**). Cross-guild sharing auto-disables while it's on (it can't work on a whisper-dead server anyway). Coordinate per guild: on an affected realm, **everyone should enable it** — directed traffic only reaches members who also have it on. Localized in all shipped languages. Location: `Scanner.lua`, `GUI/Settings.lua`, `TOGProfessionMaster.lua`.

### Notes

- **Diagnosing this used `/togpm commtest`** (from v0.10.7/0.10.8) plus raw two-player tests, which is how we isolated WHISPER-drop-but-GUILD-works. If guild sync ever looks dead on a server, that command remains the fastest way to see which addon-message channels the server actually relays.

---

## [v0.10.8] (2026-06-28) - Fix: commtest missing from per-flavor TOCs

Follow-up to v0.10.7. The new diagnostic shipped in only one of the addon's five TOC files, so it never loaded on the very clients it was built for. This release wires it into all of them.

### Bug Fixes

- **`/togpm commtest` now loads on TBC / Wrath / Cata / MoP clients.** v0.10.7 added `Modules/CommTest.lua` to only the base `TOGProfessionMaster.toc`. WoW loads the *flavor-specific* TOC when one exists, so on TBC/Wrath/Cata/Mists clients — including privately-hosted Cataclysm servers like **Whitemane "Maelstrom"** — the file was never in the load list, `RunCommTest` stayed undefined, and `/togpm commtest` silently fell through to the help menu (the command's help line still showed because that lives in the always-loaded main file, which is what made it look present). Added the line to all four flavor TOCs (`_TBC`, `_Wrath`, `_Cata`, `_Mists`) so the diagnostic is available on every supported version. Location: `TOGProfessionMaster_TBC.toc`, `TOGProfessionMaster_Wrath.toc`, `TOGProfessionMaster_Cata.toc`, `TOGProfessionMaster_Mists.toc`.

### Notes

- **Whitemane runs a modern Classic-engine client, not the original 4.3.4 client.** Diagnostics surfaced that its addon-message API is `C_ChatInfo.SendAddonMessage` (the bare global `SendAddonMessage` is `nil`), and `C_ChatInfo.SendAddonMessage` returns a `SendAddonMessageResult` code. The `commtest` probe already handles this via its `C_ChatInfo` shim; this corrects the v0.10.7 note that assumed the original 4.3.4 client.

---

## [v0.10.7] (2026-06-27) - Private-server addon-comm diagnostics

Groundwork for running TOGPM on privately-hosted **Cataclysm 4.3.4 (build 15595)** servers such as **Whitemane "Maelstrom"**, where some emulation cores leave the Cataclysm per-channel addon opcodes (`CMSG_MESSAGECHAT_ADDON_GUILD`, …) unhandled and silently drop guild addon traffic — which makes the sync stack look dead even though the addon loads fine. This release adds a diagnostic to pinpoint exactly which addon-message channels a given server relays. **No change to existing behavior** — it's a new, opt-in command; nothing in the live sync path was touched.

### New Features

- **`/togpm commtest [name]` — addon-channel diagnostic probe.** Fires a tagged addon message on every distribution (GUILD, WHISPER→self, a temporary CHANNEL, and PARTY/RAID when grouped), listens briefly for which ones echo back, then prints a copy-pasteable verdict including the client build number. The **GUILD self-echo is the decisive test** and works solo — on a healthy core you receive your own guild addon message; if the server drops guild addon traffic you get nothing. It probes **both** the raw `SendAddonMessage` path and your actual AceComm + AceCommQueue send path, so a server-side drop is distinguishable from a wrapper/chunking issue. Pass a player name to add a real two-player WHISPER probe. Run it on your home realm (control) and on the private server (test); the diff identifies the broken channel and which fallback (WHISPER/CHANNEL) is viable. Cross-version safe — uses `C_ChatInfo` where present, bare globals on 4.3.4, registers prefixes only where that API exists, and deliberately uses an `OnUpdate` timer instead of `C_Timer` (which the original 4.3.4 client lacks). Location: `Modules/CommTest.lua`.

---

## [v0.10.6] (2026-06-12) - Cross-guild profession sharing & crafting hands-off

First stable release of cross-guild profession sharing (matured across the v0.10.x beta line) plus new crafting-window controls. **Fully backward-compatible** — single-guild use is unchanged, and cross-guild sharing stays completely dormant until you configure an allied guild. Cross-guild requires DeltaSync **v3.1.0+** and GuildRoster **v6+** (both install/update automatically).

### New Features

- **Cross-guild profession sharing.** Share recipe and crafter data between two socially-linked guilds that can't reach each other over the normal guild addon channel. An **officer or the guild leader** sets the allied guild under **Settings → Cross-Guild** (the list is guild-wide and members see it read-only); once **both** guilds list each other (it's bilateral — a one-sided config does nothing, and a guild you don't list can't pull or inject anything), their crafters become visible to each other. The allied-guild list propagates across your guild automatically, allied rosters are shared so **every** member sees the crafters (not just whoever pulled them), and a live **Diagnostics** panel plus `/togpm xgdiag` show exactly what's synced. With no allied guild configured, the addon does nothing cross-guild — purely local. Location: `Scanner.lua`, `TOGProfessionMaster.lua`, `GUI/Settings.lua`.
- **Crafting hands-off mode** — *Settings → Crafting, on by default.* TOGPM no longer opens or forces a crafting window when you open a profession; Blizzard's window (or another addon such as TSM / Skillet) owns it, so no second window appears beside it. The TOGPM toggle button still rides on the Blizzard window when it's shown, and the Crafting tab stays available from the main window. **If you previously enabled "Open the TOGPM Crafting tab automatically," untick this to keep that behavior.** Requires `/reload`. Location: `Modules/Crafting/CraftingEngine.lua`.
- **Hide the Crafting tab** — *Settings → Crafting.* Removes the Crafting tab from the main window entirely, for those who craft with another addon. Requires `/reload`. Location: `GUI/MainWindow.lua`.

### Bug Fixes

- **Browser performance overhaul — instant tab open and instant search.** The recipe list (the expensive part: DB lookups, the per-crafter visibility gate, item tooltip text) is now built **once** and cached, and pre-warmed in the background after login — sliced across frames so it's invisible — so opening the Professions tab and switching professions are instant instead of taking a second or more. Searching just filters the cache (no rebuild, no per-keystroke freeze). This removes the multi-second tab-load and search stutter that had grown as cross-guild sharing enlarged the crafter sets. Location: `GUI/BrowserTab.lua`, `TOGProfessionMaster.lua`.

### Improvements

- **Settings window is tabbed** (General / Cross-Guild) and remembers its position, size, and selected tab across `/reload`.
- **Roster engine** runs on the standalone LibGuildRoster-1.0 (GuildRoster addon), an auto-installed dependency — the foundation for cross-guild support.

---

## [v0.10.5-beta] (2026-06-09) - Roster propagation & Browser search fix (beta)

> **Beta build.** Completes the cross-guild "anyone is a transfer point" model. Backward-compatible; single-guild operation is unchanged. Requires DeltaSync **v3.1.0+** and GuildRoster **v6+**.

### New Features

- **Sister-roster propagation (Part B).** The visibility gate keeps an allied crafter only if their character is in a sister roster you hold — so a member who configured an allied guild but never *pulled* its roster would purge every relayed crafter. Now a member who holds a sister roster broadcasts it on the guild channel and everyone applies it, so the whole guild sees allied crafters, not just the puller. A "recently-seen by hash" suppression keeps it to ~one broadcaster per interval (duty rotates if that member logs off), fresh pulls propagate within ~10s, and receipt is gated by the allied-guild list (an unlisted guild's roster is never accepted). This is the piece that makes federated members churn-free without each pulling. Location: `TOGProfessionMaster.lua`, `Scanner.lua`.

### Bug Fixes

- **Browser (recipe) search no longer freezes on each keystroke.** Two causes: the search box rebuilt the whole list synchronously on every character (no debounce — the fix that was already in Missing Recipes had never been applied here), and the per-recipe crafter list was built *before* the search filter ran, so every keystroke walked every recipe's crafter set — which grew heavier as cross-guild sharing added crafters. The search now debounces (~200ms) and applies the cheap client-version + name/effect filters before the expensive crafter-list build, so excluded recipes are skipped. Location: `GUI/BrowserTab.lua`.

---

## [v0.10.4-beta] (2026-06-09) - Cross-guild bilateral federation gate (beta)

> **Beta build.** Security model for cross-guild sharing. Backward-compatible; single-guild operation is unchanged. Requires DeltaSync **v3.1.0+** and GuildRoster **v6+**.

### New Features

- **Bilateral federation — both guilds must list each other.** Cross-guild data now only flows when **both** sides have configured each other as allied guilds. A one-sided config does nothing; a stranger, an accidental config, or a malicious puller from a guild you don't list gets nothing. Enforced by gating every direction:
  - **Serve gate:** we hand over our data only if we list the requester's guild **and** the request proves they list us (it carries their guild key + sister-guild set). Plus an anti-spoof check — once we hold the requester's guild roster, the requester must actually be a member of it.
  - **Accept gate:** we ingest cross-guild data only from a guild on our list.
  - **Merge gate:** every crafter is kept only if its guild tag is our home, our own alts, or a *listed* sister — so data for an unlisted guild is dropped even when it arrives relayed inside a home-guild broadcast, and is never re-relayed.
  - **Roster gate:** we persist/re-feed a sister roster only for a guild we list; a de-configured guild can't be resurrected on login.
  - **De-configure cleanup:** removing a guild from the list (or receiving a federated removal) tears down its roster and stops its data from displaying.
- **No allied guilds configured → purely local operation.** With an empty list the permitted-tag set collapses to home + your own alts, so the addon does nothing cross-guild at all. Location: `Scanner.lua`, `TOGProfessionMaster.lua`.

---

## [v0.10.3-beta] (2026-06-09) - Cross-guild config propagation & churn fix (beta)

> **Beta build.** Continues the cross-guild work. Backward-compatible and dormant until an allied guild is configured. Requires DeltaSync **v3.1.0+** and GuildRoster **v6+**. For the relay/anti-churn behavior, **all participating beta players need this build** — a peer on an older build re-broadcasts relayed crafters with the guild tag stripped.

### New Features

- **Allied-guild config now propagates across your guild.** The allied-guild list you set under Settings → Cross-Guild is broadcast to the rest of your guild (on change, every ~12 minutes, and via a new **Sync now** button), so every member participates — essential once editing becomes officer-only. Conflict resolution is last-writer-wins by the timestamp captured when the list was set; members re-broadcast what they hold without clobbering a newer edit. A member holding no config never broadcasts. Location: `TOGProfessionMaster.lua`, `GUI/Settings.lua`.

### Bug Fixes

- **Relayed cross-guild crafters no longer churn under mixed addon versions.** Because guild sync is gossip, a single guildmate on an older build (no per-crafter tags) re-broadcasts relayed sister crafters with the tag stripped; the receiver then re-stamped them as the home guild, the visibility gate purged them (not in the home roster), the relay re-added them, and the cycle repeated — counts visibly oscillating with no membership change. The merge now treats an explicit shipped tag as authoritative and **never lets a tagless (older-build) broadcast overwrite an attribution it already holds**, so a known cross-guild crafter stops flipping. The roster gate still decides visibility, so genuine leavers are still purged. Location: `Scanner.lua` (`MergeCraftersIntoGdb`).

### Improvements

- **Diagnostics: orphan breakdown.** The Cross-Guild diagnostics now show, per allied guild, how many crafters match the roster vs. are orphaned (with a few example keys), making it easy to tell roster-matching issues from genuine non-members. Location: `GUI/Settings.lua`.

---

## [v0.10.2-beta] (2026-06-09) - Cross-guild relay attribution & diagnostics (beta)

> **Beta build.** Continues the cross-guild work from v0.10.1-beta. Backward-compatible and dormant until an allied guild is configured. Requires DeltaSync **v3.1.0+** and GuildRoster **v6+** (both install/update automatically). For cross-guild relay to work, **all** participating players need this build.

### New Features

- **Cross-guild diagnostics panel.** A live, read-only status section on **Settings → Cross-Guild** showing dependency status (DeltaSync/RosterSync, LibGuildRoster/multi-roster), known rosters (home + each sister) with member counts, configured allied guilds, crafter counts per guild, and persisted allied rosters with feed timestamps. Plus a "Pull from player" field to trigger a pull without the slash command. Location: `GUI/Settings.lua`.
- **`/togpm xgdiag` command.** Dumps the same cross-guild diagnostics to chat as plain lines for easy copy-paste when troubleshooting. Location: `GUI/Settings.lua`, `TOGProfessionMaster.lua`.

### Bug Fixes

- **Cross-guild attribution now survives relays.** The crafters sync leaf previously shipped bare character keys with no guild tag, on the assumption that every crafter in a payload belonged to the receiver's guild. In a confederation that assumption breaks: when a member who holds sister-guild data rebroadcasts it into their home guild, those sister crafters were re-stamped as the home guild and then hidden/purged by the visibility gate (not in the home roster). The leaf now ships each crafter's **origin guild tag** (already stored locally), so a relaying "bridge" member can propagate allied-guild crafters into their home guild with attribution intact. The leaf **hash is unchanged** (it already normalized values before hashing), so old and new clients stay in sync — but both ends of a relay must run this build for tags to be preserved. Location: `Scanner.lua` (`BuildLeafPayload`, `MergeCraftersIntoGdb`).

---

## [v0.10.1-beta] (2026-06-09) - Cross-guild profession sharing (beta)

> **Beta build.** This is the first testable cut of cross-guild sharing. It is fully backward-compatible — single-guild users are unaffected and the feature stays dormant until an allied guild is configured — but the cross-guild round-trip has not yet been validated with live players. Please report issues. Requires DeltaSync **v3.1.0+** and GuildRoster **v6+** (both install/update automatically).

### New Features

- **Cross-guild profession sharing (beta).** TOGPM can now share recipe/crafter data between two socially-linked guilds that can't reach each other over the normal guild addon channel. Configure an allied guild under **Settings → Cross-Guild**, and your crafters become discoverable to them (and theirs to you). Built on directed peer-to-peer whispers — no extra chat channel required. Location: `GUI/Settings.lua`, `Scanner.lua`, `TOGProfessionMaster.lua`.
- **Sister-guild roster tracking.** Allied-guild rosters are pulled, persisted across `/reload`, and kept live via LibGuildRoster-1.0's multi-roster store, so allied crafters survive a session restart and stay correctly attributed to their own guild. Location: `Scanner.lua` (`PersistSisterRoster`, `RefeedSisterRosters`, `OnSisterRosterUpdated`).
- **`/togpm pullroster <player>` command.** Manually pull an online allied-guild member's roster **and** crafter data on demand — the testing/bootstrap path before automatic discovery lands. Location: `TOGProfessionMaster.lua`.

### Improvements

- **Settings window is now tabbed.** Options are organized into General and Cross-Guild tabs (with room for officer/GM-only settings as features grow). Location: `GUI/Settings.lua`.
- **Each guild stays authoritative for its own membership.** Cross-guild data exchange shares only a guild's *own* crafters and is opt-in (nothing is served until you configure an allied guild), so attribution can never bleed between guilds in a multi-guild confederation. Location: `Scanner.lua` (`BuildFullGuildPayload`).

### Bug Fixes

- **Settings window position, size, and selected tab now persist across `/reload`.** The standalone options window kept its geometry in a runtime-only table; it's now backed by SavedVariables (`.char.frames.settings`), matching the main window. Location: `GUI/Settings.lua`.

### Known Limitations (beta)

- Allied-guild crafters currently display as **offline** — live presence arrives with automatic `/who` discovery in a later beta.
- Cooldown sharing is **not** yet cross-guild (crafter data only this build).
- Allied data must be bootstrapped with `/togpm pullroster <name>`; automatic discovery is not in this build.

---

## [v0.10.0] (2026-06-05) - Roster engine migration (LibGuildRoster-1.0)

### Improvements

- **Roster engine migrated to LibGuildRoster-1.0.** Guild-roster data (membership, online state, and the join/leave/online callbacks) now comes from the standalone LibGuildRoster-1.0 library (the GuildRoster addon) instead of the retired GuildCache-1.0. This is the foundation for upcoming cross-guild support. GuildRoster is now a dependency and installs automatically. Location: `Scanner.lua`, `TOGProfessionMaster.lua`, `Tooltip.lua`, `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`.

### Bug Fixes

- **Pending-purge sweep now re-validates before deleting.** The timed sweep that removes departed members' data re-checks each flagged character against the live roster, deletes only confirmed non-members, and bails entirely if the roster isn't ready — closing any path where a legitimate guildmate's crafter data could be removed by a stale or early-login purge flag. Location: `TOGProfessionMaster.lua` (`RunPendingPurge`).
- **Visibility gate hardened against an unbuilt roster.** A tag-matching crafter is shown (not flagged for purge) while the roster library is absent or still loading, restoring the pre-migration leniency and preventing early-login false-flags. Location: `TOGProfessionMaster.lua` (`IsVisibleCrafter`).

---

## [v0.9.1] (2026-06-02) - Profit Planner UX, addon-wide sortable headers, search icons & persistence fixes

### New Features

- **Profit Planner profession filter now supports multi-select.** The Professions dropdown in the Profit tab is a native AceGUI multi-select dropdown (matching the Crafters/Sources dropdowns) that stays open while you tick multiple professions, with `Select All` / `Clear All` rows at the top. It defaults to all professions except Enchanting on first load (locale-safe `addon.PROF_NAMES[333]` lookup); once you clear the selection it stays cleared. Location: `GUI/AHProfitTab.lua`.

- **Missing Recipes columns are now sortable.** Click the Recipe, Skill, or Sources headers to sort the list (click again to reverse); it defaults to skill ascending. Location: `GUI/MissingRecipesTab.lua`.

- **Tab selection now persists across /reload and addon reopen.** The main window remembers which tab you were viewing (Browser, Cooldowns, Missing Recipes, Crafting, Profit Planner, Shopping List) in `lastMainTab` and restores it when you reopen the addon or reload the UI. Profit Planner's subtab (Live AH Profit vs Historical Profit) also persists independently in `profitSubTab`. Location: `GUI/MainWindow.lua`, `GUI/AHProfitTab.lua`, `TOGProfessionMaster.lua`.

### Improvements

- **Profit Planner money columns sized to fit the window.** Craft Cost, Sell Price, and Profit columns widened from 72px to 112px for readability while still fitting inside the minimized window (the right edge and scrollbar stay on-screen). Location: `GUI/AHProfitTab.lua`.

- **Sortable column headers now share one consistent style across the addon.** On the Profit Planner, Cooldowns, Crafting, and Missing Recipes tabs, headers are centered over their columns with the up/down sort arrow placed beside the header text (measured via `GetStringWidth`) rather than at the column's far edge, plus a brand-colored glow that fades in on hover to signal "click to sort". Built as shared helpers (`ConfigureCenteredHeaderIcon`, `MakeHeaderHoverGlow`) so any future sortable header matches automatically. Location: `GUI/SharedWidgets.lua`, `GUI/AHProfitTab.lua`, `GUI/CooldownsTab.lua`, `GUI/CraftingTab.lua`, `GUI/MissingRecipesTab.lua`.

- **Profit Planner row count moved to the window status bar.** "Rows: N" now follows the version string in the bottom status bar (e.g. `v0.9.1    Rows: 300`) instead of a mid-panel label, and reverts to just the version on other tabs. Location: `GUI/AHProfitTab.lua`, `GUI/MainWindow.lua`.

- **Profit Planner recipe tooltips now show full game item tooltips with profit details.** Row hover anchors the game's native item tooltip (via `GameTooltip:SetHyperlink`) and appends a profit breakdown (source, craft cost, sell price, profit) below the standard item data, matching the enriched tooltip pattern from the Browser/Cooldowns tabs. Location: `GUI/AHProfitTab.lua`.

- **AH data source toggle changes now prompt for /reload in settings.** Added a yellow warning label above the AH data source checkboxes (Auctionator, TSM, etc.) reminding users that toggling pricing integrations on/off requires a `/reload` to fully take effect, since external addon APIs are cached at load time. Location: `GUI/Settings.lua`.

- **Search boxes now use a magnifying-glass icon instead of a text label.** The Profit Planner, Browser, Crafting, and Missing Recipes search fields show WoW's universal search icon inside the box (TSM-style) rather than a "Search recipes" label, via a shared `StyleSearchBox` helper. The Profit Planner "+ Profit only" checkbox also sits on the same center line as the dropdown controls. Location: `GUI/SharedWidgets.lua`, `GUI/AHProfitTab.lua`, `GUI/BrowserTab.lua`, `GUI/CraftingTab.lua`, `GUI/MissingRecipesTab.lua`.

### Bug Fixes

- **Profit Planner empty profession filter now shows no rows.** Previously, unchecking every profession (or using Clear All) displayed *all* rows and re-checked everything on the next redraw. An empty selection now matches no rows, and the all-except-Enchanting default applies only on first build. Location: `GUI/AHProfitTab.lua`.

- **Sort arrow no longer vanishes after the first sort/filter.** The arrow texture was detached (`SetParent(nil)`) when its column went unsorted and never re-attached when shown again, so it disappeared once the sort column changed. `ConfigureHeaderIcon` now re-parents the texture before showing it, and sortable headers register `OnRelease` callbacks that clean up `widget._sortIcon` textures (Hide, SetParent(nil), ClearAllPoints, nil) so they don't bleed across pooled AceGUI widgets. Location: `GUI/SharedWidgets.lua`, `GUI/AHProfitTab.lua`, `GUI/CooldownsTab.lua`, `GUI/CraftingTab.lua`.

- **Missing Recipes skill sort no longer buries default recipes.** Sorting by Skill now falls back to a recipe's orange difficulty tier when it has no explicit required-skill value (e.g. Basic Campfire), so low-skill recipes sort to the top instead of being treated as unknown and pushed to the bottom. Only recipes with neither value remain last. Location: `GUI/MissingRecipesTab.lua`.

- **Fixed memory leak: GameTooltip now hides when switching tabs.** If the tooltip was showing for a Profit tab element when you switched tabs, it remained visible and anchored to the wrong position. `DetachPool` now calls `GameTooltip:Hide()` on tab detach. Location: `GUI/AHProfitTab.lua`.

---

## [v0.9.0] (2026-06-01) - Shared global headers/sort across tabs

### New Features

- **Added a dedicated Profit Planner tab.** TOGPM now has a full AH profit-planning view for recipes known by your own characters, with separate Live AH Profit and Historical Profit subtabs so you can compare current listings against longer-horizon pricing without leaving the addon. The tab is wired into the main window as a first-class screen rather than a Crafting detail add-on, giving profit sorting/planning its own workspace. Location: `GUI/AHProfitTab.lua`, `GUI/MainWindow.lua`, `Locale/enUS.lua`.

### Improvements

- **One shared global sortable-header path now drives all sortable tabs.** Added shared helpers in `addon.GUI.Sort` for header-icon rendering and click-state transitions, then switched the Profit Planner, Cooldowns, and Crafting tab headers to use those globals instead of per-tab copies. Sort arrows now come from one reusable function (`ConfigureHeaderIcon`) with the same FGI-style texture behavior everywhere, and click transitions now use one shared state function (`Next` / `NextOrNone`) so tab behavior stays consistent as future columns are added. Location: `GUI/SharedWidgets.lua`, `GUI/AHProfitTab.lua`, `GUI/CooldownsTab.lua`, `GUI/CraftingTab.lua`.

- **Column-header styling is further centralized through shared helpers.** Updated remaining table headers that were still hand-styled to use the shared brand/header factory, reducing drift between tabs and keeping color/style changes globally managed. Location: `GUI/ShoppingListTab.lua`, `GUI/BrowserTab.lua`.

- **Labeled dropdowns and edit boxes now share one global label offset.** The old per-tab one-off nudges were replaced with a shared input-label helper that shifts labeled Dropdown/EditBox headers by the same 4px everywhere they appear, and restores the original anchors on release so pooled AceGUI widgets do not leak the tweak into other owners. Location: `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`, `GUI/MissingRecipesTab.lua`, `GUI/ShoppingListTab.lua`.

- **Zebra striping is now global across tab row lists.** The shared `addon.GUI.ApplyRowStripe` helper now drives row banding throughout the addon table UIs (not just Profit Planner), so stripe appearance is centralized and consistent across Browser, Missing Recipes, Crafting, Cooldowns, and Shopping List views. Location: `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`, `GUI/MissingRecipesTab.lua`, `GUI/CraftingTab.lua`, `GUI/CooldownsTab.lua`, `GUI/ShoppingListTab.lua`.

- **Cooldowns rows now render with the same raw frame/fontstring model as Missing Recipes, while still using the shared GUI helpers.** The tab no longer relies on AceGUI row-cell widgets for the list body; each row now uses raw frame hit zones, textures, and fontstrings like the working Missing Recipes/Professions lists. The reworked rows now also detach their raw child frames through the shared `addon.GUI.DetachPool` release path when AceGUI recycles a row widget, so the pooled Cooldowns rows don't bleed into later widget reuses. Headers remain on the shared column factory and row hovers stay on the addon-wide tooltip-owner path. Location: `GUI/CooldownsTab.lua`, `GUI/SharedWidgets.lua`.

- **Profit Planner now has Missing-Recipes-style subtab filters plus recipe search.** Each Profit subtab now renders its own toolbar with dynamic Profession and Crafter dropdowns populated only from rows currently present in that subtab, a `+ Profit only` toggle, a recipe search box, and a multi-select source filter that defaults to all sources currently enabled by settings for that mode. Filtering runs before sort/render and keeps per-subtab state. Location: `GUI/AHProfitTab.lua`.

- **Profit Planner now shows all known craftable recipes, not only fully-priced rows.** Row construction no longer drops recipes just because the crafted item has no current sale source or because one or more reagents lack price data; those rows are now retained with clear "No price" source text and empty cost/profit values until pricing is available. Source filtering now applies only when a row actually has source data, so default views do not hide unpriced recipes. Location: `GUI/AHProfitTab.lua`.

- **TSM App Helper pricing is now wired into material-cost lookups used by Profit/Crafting cost math.** The generic item-price resolver (`Price.Get`) now includes TSM live/history fallbacks (before TOGPM scan/vendor tiers), so reagent costing can consume TSM coverage instead of appearing unpriced when Auctionator/TOGPM scan data is absent. Also removed a hidden gate that required the separate "Use TSM" toggle for App Helper reads, so App Helper can function when its own toggle is enabled. Location: `Modules/Price.lua`.

- **Crafting reagent source tags no longer truncate in the detail panel cost column.** The per-reagent cost field was width-limited to coin text only, which clipped trailing source suffixes (e.g. `[TOGPM]`/`[TSM]`) on longer values; the column now has enough width to extend left and render full cost+source text. Location: `GUI/CraftingTab.lua`.

- **TSM sell-price lookup now falls back across the full TSM source stack to avoid nil sell prices when TSM has data.** The TSM bridge now tries both item string forms (`i:itemId` and `item:itemId`) and a broader ordered source chain (`DBMinBuyout`/`DBRecent`/`DBMarket`/`DBHistorical` plus `DBRegionMarketAvg` and `DBRegionSaleAvg` fallbacks), so items missing realm-live values can still resolve from TSM historical/region datasets in Profit views. Location: `Modules/Price.lua`.

- **Profit Planner now resolves sell-price item IDs and source filters more defensively to avoid false `No price` rows.** Sell lookup now probes multiple candidate output IDs per recipe (scanned crafted-item link first, then LibProfessionDB crafted item, then fallback item field), using the first one that resolves a price. Historical/live views now also allow cross-mode fallback when one side is missing, and the Profit-tab enabled-source defaults were aligned with the shared `Price` module's TSM toggle logic so valid TSM rows are not filtered out accidentally. Location: `GUI/AHProfitTab.lua`.

- **Per-tab scroll position now persists to SavedVariables and restores after tab switches/reopen.** The shared `PersistentScroll` helper now stores each tab's scroll status in `TOGPM_Settings.char.frames.scrollTabs` and restores from that table on redraw, so Browser/Cooldowns/Missing/Crafting/Profit return to the same place after refreshes, tab hops, and window reopen/reload. Profit keeps separate saved scroll for Live vs Historical subtabs. Location: `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`, `GUI/MissingRecipesTab.lua`, `GUI/CraftingTab.lua`, `GUI/AHProfitTab.lua`.

- **BoP reagents no longer create false profit/cost gaps.** Craft-cost completeness now excludes Bind-on-Pickup reagents from the `priced == count` gate, so recipes like Gordok Ogre Suit are still costed/profited from their priceable materials even when BoP components (for example Ogre Tannin) have no AH/vendor market price. Non-BoP unpriced reagents still correctly mark totals as lower-bound. Location: `Modules/Price.lua`.

- **Profit search box no longer drops keyboard focus after the first character.** The Profit tab search handler previously triggered a full table redraw on every `OnTextChanged`, which recreated the edit box and swallowed the caret. Search now refreshes rows in place (filter/sort/row repaint only) so typing remains continuous. Location: `GUI/AHProfitTab.lua`.

- **TSM source labels now distinguish live quotes from AppHelper-backed data.** TSM prices are now classified by the exact TSM expression that resolved: `DBMinBuyout`/`DBRecent` remain `TSM Live`, while `DBMarket`/`DBHistorical`/region values are labeled as non-live (`TSM App`) so Profit/Crafting columns no longer show everything as live. Profit source filters were updated so both TSM categories stay visible by default in each subtab. Location: `Modules/Price.lua`, `TOGProfessionMaster.lua`, `GUI/AHProfitTab.lua`, `GUI/MainWindow.lua`.

- **Auctioneer pricing is now integrated as an optional non-live source.** Added a new `Use Auctioneer pricing` toggle and wired `AucAdvanced.API.GetMarketValue` into sale/cost lookups as `Auctioneer App` (non-live), with source labels/colors, Profit source-filter support, Crafting source tags, and TOC/pkgmeta optional dependency declarations. This allows using Auctioneer-backed values when TSM is disabled, without mislabeling them as live quotes. Location: `Modules/Price.lua`, `GUI/Settings.lua`, `TOGProfessionMaster.lua`, `GUI/AHProfitTab.lua`, `GUI/CraftingTab.lua`, `GUI/MainWindow.lua`, `.toc` files, `.pkgmeta`.

- **Auctioneer source naming now resolves more reliably on sell-price rows.** Auctioneer market-value lookup now tries canonical item string forms (including full 8-field `item:` form) before falling back, which avoids false `No price` rows where Auctioneer has data but couldn't parse a compact link form. Resulting rows now correctly show the `Auctioneer App` source label. Location: `Modules/Price.lua`.

- **Auctioneer source naming now falls back to stat-engine values when market-value returns nil.** When Auctioneer's combined market-value PDF path has insufficient data for an item, TOGPM now probes common Auctioneer stat engines (`stat_simple`, `stat_histogram`, `stat_stddev`, `stat_iLevel`) before giving up, reducing remaining false `No price` rows and preserving `Auctioneer App` source labels where Auctioneer has usable pricing. Location: `Modules/Price.lua`.

- **Auctioneer now has a separate cached-fallback toggle, mirroring live-then-helper behavior.** Settings now include a second checkbox directly under `Use Auctioneer pricing`: `Use Auctioneer cached pricing fallback`. Resolver flow now tries Auctioneer primary market value first, then only uses Auctioneer cached stat-engine values when primary returns nil and the cached toggle is enabled, matching the intended two-stage fallback model used by other pricing integrations. Location: `GUI/Settings.lua`, `Locale/enUS.lua`, `Modules/Price.lua`, `TOGProfessionMaster.lua`.

- **Auctionator now has a separate historical/cached fallback toggle, matching the Auctioneer two-stage model.** Added `Use Auctionator cached historical fallback` directly under `Use Auctionator pricing`; resolver flow now tries Auctionator live first, then only uses Auctionator cached historical pricing when live is unavailable and the second toggle is enabled. Profit source defaults were aligned so `Auctionator History` is enabled only when this toggle is on. Location: `GUI/Settings.lua`, `Locale/enUS.lua`, `Modules/Price.lua`, `GUI/AHProfitTab.lua`, `TOGProfessionMaster.lua`.

- **Auctioneer source labels are now split in UI to clearly show live vs cached origin.** Resolver output now distinguishes Auctioneer primary market values (`Auctioneer Live`) from stat-engine fallback values (`Auctioneer Cached`) instead of reporting both as one `Auctioneer App` bucket, aligning with the same live-vs-cached clarity used for TSM labels. Profit source filters, main help legend, and Crafting source tags now surface the split explicitly, with a back-compat migration path for existing saved Profit source selections. Location: `Modules/Price.lua`, `TOGProfessionMaster.lua`, `GUI/AHProfitTab.lua`, `GUI/MainWindow.lua`, `GUI/CraftingTab.lua`.

- **Legacy Auctioneer alias text now resolves to `Auctioneer Cached` for consistency.** The old compatibility key (`auctioneer-app`) is still accepted for saved-state/back-compat paths, but its UI label/color now map to cached semantics so users never see contradictory `Auctioneer App` wording after the live/cached split. Location: `TOGProfessionMaster.lua`, `GUI/CraftingTab.lua`.

- **Missing Recipes column-header sorting is now wired into the shared global sort path.** The header row now uses clickable shared column headers with global sort indicators and state transitions (same `addon.GUI.Sort` pipeline as other sortable tabs), and the tab now applies sort to Recipe, Skill, and Source before virtual-row render. This fixes the broken/no-op header clicks in Missing Recipes. Location: `GUI/MissingRecipesTab.lua`.

- **Auctioneer live/cached probes are now more tolerant across API variants, and a new price diagnostic slash command was added.** The resolver now probes multiple Auctioneer call signatures and alternate stat-engine identifiers for cached values instead of relying on one strict signature, reducing false nils when Auctioneer builds/plugins expose slightly different APIs. Added `/togpm dumpprice <itemId|itemLink>` to print `Get`/`GetSaleLive`/`GetSaleHistorical` and Auctioneer live-vs-cached diagnostics for one item (for example Savory Deviate Delight `6657`) directly in chat. Location: `Modules/Price.lua`, `TOGProfessionMaster.lua`.

- **Auctioneer cached pricing now falls back to Stat modules directly when algorithm APIs yield nil.** Some Auctioneer installations expose cached prices through loaded `Stat-*` modules even when `GetAlgorithmValue` is unavailable or non-productive; TOGPM now probes `AucAdvanced.GetAllModules(nil, "Stat")` + each module's `GetPriceArray` and picks the best seen-backed cached value before giving up. `dumpprice` output now also reports whether the Auctioneer module registry is available for this fallback path. Location: `Modules/Price.lua`, `TOGProfessionMaster.lua`.

- **Global multi-select dropdown handler added, and Profit tab dropdown filters now all use it.** Added a shared `addon.GUI.MakeMultiSelectDropdown` factory (summary row + checkmark rows + no-empty fallback) and migrated Profit `Profession`, `Crafters`, and `Sources` filters to it so they now share one look/behavior and all support multi-select. Back-compat migration from older single-select `profession`/`crafter` state is handled automatically. Location: `GUI/SharedWidgets.lua`, `GUI/AHProfitTab.lua`.

- **TOGPM scanned-AH source now has an explicit on/off gate (no bleed when disabled).** Added a dedicated `Use TOGPM scanned AH pricing` setting and wired the central resolver to honor it for both reagent costs and live sell-price paths; when turned off, TOGPM's cached AH values are excluded so external-only testing (for example Auctioneer-only) is accurate. Profit source defaults now also respect this toggle. Location: `Modules/Price.lua`, `GUI/Settings.lua`, `GUI/AHProfitTab.lua`, `TOGProfessionMaster.lua`.

- **Blizzard Auction House now gets a native `TOGPM Scan` button.** Mirroring the profession-window TOGPM toggle pattern, the addon now injects a manual branded scan button directly onto the Blizzard AH frame (legacy and modern frame names), wired to TOGPM's full-scan path so users can trigger a TOGPM price refresh from the AH UI itself without opening any TOGPM tab first. Button state auto-disables while scans run and re-enables on completion/cancel/close. Location: `Modules/AHScanner.lua`.

- **Profit-tab recipe icons now use Crafting-style fallbacks for reliable rendering.** Profit rows now resolve icons using crafted-item texture first and fall back to recipe spell texture when item-icon cache data is unavailable, fixing intermittent `?`/missing icons on entries like Savory Deviate Delight while preserving normal item-icon rendering when available. Location: `GUI/AHProfitTab.lua`.

- **Profit now rejects recipe-scroll IDs when crafted output IDs exist.** For recipes that provide both IDs (for example Savory Deviate Delight: crafted `6657`, recipe scroll `6661`), Profit sell/icon candidate selection now anchors to crafted output and ignores scroll-item IDs, preventing recipe-scroll icon/source leakage in Profit rows. Location: `GUI/AHProfitTab.lua`.

- **Browser and Cooldowns profession filters now use the shared global multi-select dropdown handler.** Both tabs now use `addon.GUI.MakeMultiSelectDropdown` for profession filtering so the selector look/behavior matches Profit (same summary row/checkmark UX) and supports selecting multiple professions at once. Cooldowns keeps its specific cooldown sub-filter visible only when exactly one profession is selected, preserving the existing two-level workflow without inconsistent dropdown styles. Location: `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`, `GUI/SharedWidgets.lua`.

- **Era recipe gating is now stricter in Missing Recipes and Browser to stop SoD/non-valid bleed-through.** Client-validity filtering no longer skips required-skill/high-ID sanity checks just because recipe metadata is lib-backed, and unknown-client suppression now checks crafted-item IDs as well as recipe-scroll IDs before showing rows. This keeps legitimate late-Vanilla recipes while filtering non-Era bleed from shared 1.15-era datasets. Location: `GUI/MissingRecipesTab.lua`, `GUI/BrowserTab.lua`.

- **Global multi-select dropdown UX now supports true multi-pick sessions.** The redundant selected-row check indicator was removed by moving the selected-count summary into the collapsed control text, and multi-select menus now stay open while you toggle items so you can select/deselect several entries before clicking away. Profit filter updates now refresh rows in place (not full redraw) so the open pullout is preserved while selecting. Location: `GUI/SharedWidgets.lua`, `GUI/AHProfitTab.lua`.

- **Fixed Missing Recipes `invalid order function for sorting` Lua error.** Header-sort logic now precomputes stable sort keys before `table.sort` instead of calling live item/spell lookup APIs inside the comparator, preventing comparator instability while cache lookups change during sort passes. Location: `GUI/MissingRecipesTab.lua`.

- **Fixed blank captions on global multi-select dropdowns.** The collapsed selected-count text now persists correctly after list refreshes; dropdowns no longer render as empty dark boxes after the keep-open multi-select UX change. Location: `GUI/SharedWidgets.lua`.

- **Fixed first-click multi-select behavior in profession filters.** The dropdown now clears AceGUI's internal selected row marker (so only per-item checkmarks are shown) and uses a short delayed reopen tick so the pullout reliably stays open while you pick multiple entries in one session. Location: `GUI/SharedWidgets.lua`.

- **Fixed multi-select reopen race that could still close after each pick.** The shared dropdown now waits for the pullout to finish closing, then reopens once (with short retry ticks) instead of blindly toggling immediately, so multi-select sessions stay open consistently on first and subsequent clicks. Location: `GUI/SharedWidgets.lua`.

- **Multi-select action rows now include both `Select all` and `Clear all`.** The old `Reset to all` action is now named `Select all`, and a new `Clear all` action clears every selected entry in one click for profession/crafter/source filters using the shared helper. Location: `GUI/SharedWidgets.lua`, `GUI/BrowserTab.lua`, `GUI/AHProfitTab.lua`.

- **Fixed Missing Recipes tab crash (`attempt to index local 'kb' (a nil value)`) during sort.** Sort-key precompute now uses defensive fallback key generation inside the comparator so sparse/edge-case lists cannot crash when a compared row lacks a cached key. Location: `GUI/MissingRecipesTab.lua`.

- **Fixed multi-select toggles that appeared to do nothing on some dropdowns.** The shared dropdown function now maps UI tokens back to canonical key types before mutating selection state, preventing numeric/string key mismatches from turning select/unselect clicks into no-ops. Location: `GUI/SharedWidgets.lua`.

- **Multi-select dropdowns now use AceGUI's built-in multiselect flow directly.** The shared helper now calls `Dropdown:SetMultiselect(true)` and synchronizes selection via `SetItemValue(...)`, removing custom keep-open/reopen hacks and aligning behavior with AceGUI's native toggle handling while keeping shared `Select all` / `Clear all` actions. Location: `GUI/SharedWidgets.lua`.

- **Fixed open multi-select pullouts going visually empty after a click.** The shared helper no longer rebuilds `SetList(...)` on every toggle while the pullout is open; it builds once and then only syncs check-state/text, matching AceGUI's open-time item rendering lifecycle. Location: `GUI/SharedWidgets.lua`.

- **Fixed Missing Recipes sparse-list sort crash (`table index is nil`).** The comparator now guards nil operands before key lookup and never indexes the key cache with nil, preventing edge-case tab-open crashes when a sparse row list reaches `table.sort`. Location: `GUI/MissingRecipesTab.lua`.

---

## [v0.8.4] (2026-06-01) — Enchanting shows a single "Enchant" button

### Improvements

- **Enchanting now presents one clean "Enchant" button.** Because an enchant is applied to a single item, the Crafting tab's controls for Enchanting are simplified to just an **Enchant** button (the secure `/cast` from v0.8.3) — the quantity stepper, **Craft Max**, and **Queue** are hidden (none apply to one-at-a-time enchanting), the button moves to the top of the controls column, and the detail panel sizes down to suit. Every other profession keeps the full Craft / Craft Max / Queue stack with the quantity controls. Also hardened: the now-secure Craft button's enable / position / attribute changes are guarded against combat lockdown (they can't be changed mid-combat). Location: `GUI/CraftingTab.lua`.

---

## [v0.8.3] (2026-06-01) — Enchanting can be cast from the Crafting tab (protected-function fix)

> The `DoCraft` error is gone for certain (we no longer call it); the secure-cast enchant path is pushed for **community testing** — there's no enchanter on the test account to verify it in-game.

### Bug Fixes

- **The `DoCraft` error is gone, and Enchanting should now craft from the Crafting tab.** Root cause of the long-running "can't enchant" bug: `DoCraft` — the Vanilla/TBC Craft API used for Enchanting — is a **protected** function, so an addon calling it from Lua trips `ADDON_ACTION_FORBIDDEN` and the craft is blocked. (That's why *only* Enchanting failed; `DoTradeSkill`, used by every other profession, isn't protected.) Fix — the same technique TradeSkillMaster uses: the **Craft button is now a secure action button** that, for an enchant, runs a `/cast <recipe>` macro. A `/cast` inside a secure macro is allowed, so the enchant casts and you click the target item to apply it — just like Blizzard's own Create button. Trade-skill professions keep the normal Lua craft (with batch quantity) via the button's PreClick. Craft Max / queued enchants still open Blizzard's Create button. Location: `GUI/CraftingTab.lua`, `Modules/Crafting/CraftingEngine.lua`, `Locale/enUS.lua`.

---

## [v0.8.2] (2026-06-01) — Opt-in AH scan & crafting takeover, SoD recipe filtering, enchant-button fix, consumable buffs

> **Heads-up:** this release adds **LibItemDB** as a required dependency (for consumable buff data). Like LibProfessionDB it must be published on CurseForge before this ships, or installs break on the missing dependency.

### New Features

- **Crafted-item stats & consumable buffs from LibItemDB.** Recipes now carry their product's stats, read at runtime from the new **LibItemDB** library via `DB:GetStats` (which merges equip stats + use-effects) — so it covers **crafted gear** (Blacksmithing / Tailoring / Leatherworking: `+5 Strength, +12 Stamina, +400 Armor`) **and consumables** (food / elixir / flask / potion: `+12 Spirit, +12 Stamina`) in one path. The Crafting / Professions / Missing Recipes searches now find recipes by stat — `strength`, `12 stam`, `spirit` — and the recipe tooltip shows the stat line, the same `effect` field enchants already use. **LibItemDB is authoritative**; ProfessionDB's effect text is the fallback only for true enchants, which LibItemDB doesn't cover. It's a **required dependency** (auto-installed by CurseForge; read via LibStub, never embedded), and its data is per-game-version. `GetStats` exposes the `GetItemStats` vocabulary (+stats, resistances/armor, crit/health/mana), so an item whose only effect is a non-stat one (a flat damage *absorb* like Fire Protection Potion) has no line to show. A new **`/togpm itemgaps [profId]`** command lists crafted items LibItemDB returns no stats for, to surface coverage gaps for filling. Location: `TOGProfessionMaster.lua` (`GetCraftedItemStatText` / `GetRecipeEffect` / `ReportItemDBGaps`), `GUI/CraftingTab.lua`, `GUI/BrowserTab.lua`, `GUI/MissingRecipesTab.lua`, TOCs + `.pkgmeta`.

- **Craft Max & Craft All — fewer clicks to batch-craft.** A new **Craft Max** button in the detail panel (between Craft and Queue) queues the most of the selected recipe you can make right now *and* starts crafting it in one click — Skillet's "Create All"; fan across several recipes (Craft Max each) to stack them all up fast. And a new **Craft All** button in the queue panel (between Craft Next and Clear All, all three on one row at the same total width) works down the whole queue, crafting each eligible recipe in turn — it chains to the next as each batch finishes, stopping on an interrupt or when nothing's left (Enchanting still pauses for you to click each target). Location: `GUI/CraftingTab.lua`, `Modules/Crafting/CraftQueue.lua`.

- **Profit / loss on the Crafting tab.** The Crafting Cost row now also shows — when the crafted item has an **Auction House** price (from Auctionator or TOGPM's own AH scan; never the vendor table) — the item's lowest AH buyout and the **profit**: AH price − crafting cost, green if you'd come out ahead, red if you'd lose coin (cost 5g / sells 8g → `+3g`; cost 5g / sells 3g → `-2g`). The row reads **cost / AH / profit**. Profit only shows when the craft cost is fully priced and there's a real AH sale price for the product. (First cut: assumes one item per craft and ignores the AH cut.) Location: `GUI/CraftingTab.lua`.

### Changes

- **The automatic Auction House full-scan is now opt-in (off by default).** v0.8.0 auto-ran a full `getAll` scan every time you opened the Auction House. That scan draws on a **shared, client-wide budget the server limits to roughly once every 15 minutes** — so on a client also running a dedicated AH addon (Auctionator, TradeSkillMaster, etc.) it consumed the budget that addon needs for its own scan and blocked it. A new **Settings → Auction House → "Auto-scan the Auction House on open"** toggle, **off by default**, now gates it, with a tooltip that spells out the once-per-15-min, shared-across-addons trade-off. With it off, TOGPM never fires a `getAll` on open (your other AH addon keeps its budget); cost-to-craft falls back to the built-in vendor prices, Auctionator (if you enable that), and the per-tab **[Scan AH]** buttons — which do small targeted per-item lookups, not `getAll`, and are unaffected. Turn the toggle on to restore the v0.8.0 auto-scan behaviour. Location: `Modules/AHScanner.lua`, `GUI/Settings.lua`.

- **The TOGPM Crafting tab no longer replaces the Blizzard profession window by default.** Opening a profession *at a station* now opens **Blizzard's own crafting window**, with the **TOGPM** button on it to switch to the Crafting tab whenever you like — so TOGPM no longer takes over every profession open. Two new **Settings → Crafting** toggles, both **off by default**: *"Open the TOGPM Crafting tab automatically"* restores the old takeover (opens straight into the TOGPM tab), and *"Remember the last crafting UI used"* reopens whichever UI — Blizzard window or TOGPM tab — you last used, overriding the first toggle (saved per character). The takeover setting moved from per-character to account-wide (`profile`); `/togpm craft on|off` still flips it. **Conversely, navigating to the TOGPM Crafting tab itself now auto-opens your selected profession straight into TOGPM** (no `Open <profession>` button click needed) — going to that tab is an explicit choice to craft there, so it overrides the default-to-Blizzard rule. Location: `Modules/Crafting/CraftingEngine.lua`, `GUI/CraftingTab.lua`, `GUI/Settings.lua`.

### Bug Fixes

- **Missing Recipes (and the Professions browser) no longer list Season of Discovery recipes on Era / Hardcore / Anniversary.** SoD runs on the same 1.15 client as Era, so its recipes live in the shared client tables — and therefore in LibProfessionDB's Vanilla set — even though they can't be learned on a non-SoD realm (e.g. *Enchant Weapon - Grand Crusader*, *Sigil of Innovation*, *Blackfathom Mana Oil*, *Scroll of Spatial Mending*). v0.8.0 had dropped TOGPM's client-side recipe gates (trusting the version-scoped lib data), which let them through. SoD content sits in a distinct spell-ID range (**400,000+**) far above any real Vanilla recipe (under ~30,000), so a Vanilla client that isn't running Season of Discovery now hides IDs ≥ 200,000. SoD itself is detected via the rune-engraving system (`C_Engraving`), so actual SoD players keep their recipes. Location: `Compat.lua`, `GUI/MissingRecipesTab.lua`, `GUI/BrowserTab.lua`.

- **Enchanting's Craft button enable now covers both crafting APIs.** v0.8.1 made the Craft button derive its craftable count from reagents for the Vanilla/TBC Craft window (since `GetCraftInfo`'s `numAvailable` reads 0 for enchants, which produce no item). That repair now also applies to the trade-skill API as a fallback (`GetTradeSkillInfo` `numAvailable == 0` → mats-based count), so Enchanting's Craft button enables when you hold the materials regardless of which API the client routes Enchanting through. A disabled button was why clicking did nothing / never put up the apply-to-item cursor; once enabled, `DoCraft`/`DoTradeSkill` raises that cursor — the same call TradeSkillMaster makes from its own UI. (Still pending community confirmation — no enchanter on the test account.) Location: `Modules/Crafting/CraftingEngine.lua`.

- **The "TOGPM" button now appears on Blizzard's profession window whenever it's open — not only when you switch to it from TOGPM.** It's hooked to the frame's `OnShow`, so it rides along even when a coexisting addon (TSM, Skillet) or the auto-open-into-TOGPM flow is what put the Blizzard window up, and even if that addon shows the frame after our handler runs (immediate-show-if-visible covers the event-order race). That guarantees there's always a way back into TOGPM after you close its window. Previously the button was only injected on our own `ShowDefaultUI` path, so it was missing in those cases. Location: `Modules/Crafting/CraftingEngine.lua`.

- **Recipe tooltips no longer stretch across the screen.** The Professions tab builds a recipe's hover tooltip by scraping the crafted item's tooltip lines; long ones (e.g. a flask's verbose `Use:` text, or a six-school resistance line) were added unwrapped and blew the tooltip out to full screen width. They're now word-wrapped, so the tooltip sizes to its header/stat lines. Location: `GUI/BrowserTab.lua`.

### Improvements

- **Window scale slider.** A new **Settings → Display → "Window scale"** control (50%–150%) scales the entire TOG Profession Master window. It lets the Crafting tab — and every tab — take far less screen space than the resize floor (820×540) allows: scaling shrinks the text, recipe columns and queue panel together instead of squeezing the layout, so nothing overlaps. Independent of size, so the window still resizes and remembers its dimensions; the on-screen footprint is size × scale. Stacks with corner-dragging for full control. Location: `GUI/MainWindow.lua`, `GUI/Settings.lua`.

- **Recipe search now matches the crafted item's full tooltip text.** Beyond the recipe name and stat line, the Crafting and Professions searches fold in the *whole* crafted-item tooltip — use/proc text, durations, requirements, flavor — so any word matches (e.g. `hour` finds a 1-hour elixir, `chance on hit` finds a proc weapon, `requires level 40` works). LibItemDB stores stat *values*, not the prose, so this text is scraped from the live client item tooltip and cached per item; an item the client hasn't loaded yet becomes searchable once its data arrives. Location: `TOGProfessionMaster.lua` (`GetItemTooltipSearchText`), `GUI/CraftingTab.lua`, `GUI/BrowserTab.lua`.

- **Clearer reagent counts in the Crafting detail panel.** v0.8.1's `bank / bags / needed` triple was easy to misread — the "needed" figure looked like part of an inventory count. The needed quantity is now a **prefix on the reagent name** ("12x Greater Eternal Essence"), and the count column is just your inventory, in **bags / bank** order. Same green/red colouring (green when bags + bank covers the need). The needed prefix carries no tooltip. Location: `GUI/CraftingTab.lua`.

---

## [v0.8.1] (2026-05-31) — Crafting tab: Enchanting craft, queue completion, resizable window, bank counts & smarter search

> Reported from **Classic Era Hardcore** play-testing. The Enchanting / craft-queue fixes could not be verified locally (no enchanter on the test account) — pushed for community testing.

### New Features

- **Crafting tab reagents now show bank / bags / needed.** The Missing Materials column previously showed only bags-on-hand against the needed amount; each reagent now reads `bank / bags / needed`. **bank** is the count from your last visit to your personal bank — a cached snapshot persisted between sessions (it reuses the existing Reagent Watch bank scan taken on `BANKFRAME_CLOSED`), so it can be slightly stale until your next bank visit; **bags** is live. A reagent you've stashed in the bank no longer reads as missing — the row turns red only when **bank + bags together** fall short of what's needed. Location: `GUI/CraftingTab.lua`, `Modules/ReagentWatch.lua`.

- **Optional: clear the craft queue when switching professions.** The queue is intentionally **kept** across profession switches (so you can bounce between professions toward a single goal without rebuilding it). A new **Settings → Crafting** toggle — *"Clear craft queue when switching professions"*, **off by default** — empties the queue each time you change the Crafting tab's profession dropdown, for players who prefer a clean slate per profession. Location: `GUI/Settings.lua`, `GUI/CraftingTab.lua`.

### Bug Fixes

- **Enchanting (and any Vanilla/TBC Craft-window profession) couldn't be crafted from the Crafting tab — the Craft button stayed greyed out, the Have-Materials filter hid every enchant, and the craftable-count column read blank.** Root cause: the tab gated craftability on `GetCraftInfo`'s `numAvailable`, which is **unreliable on the classic Craft API** — it returns 0 for enchants even with reagents in hand (item-making professions like Alchemy were fine, which is why the bug looked Enchanting-specific). Confirmed against TradeSkillMaster, which ignores `numAvailable` entirely and derives the craftable count from materials. Fix: `CraftingEngine:GetRecipeList` now computes `num` for Craft-window recipes from reagents (`min(floor(have/need))`, matching TSM's `GetNumCraftable`), so the Craft button enables when you hold the mats, the Have-Materials filter keeps those enchants, and the count column is correct — all from one corrected number. The enchanting rod is a spell-focus (not a reagent), so it never skews the count. Trade-skill professions keep their reliable `numAvailable` and are unchanged. Location: `Modules/Crafting/CraftingEngine.lua`.

- **Switching professions via the Crafting-tab dropdown closed the TOGPM window when another profession addon (e.g. Skillet) was loaded.** Root cause: two addons both hijack the trade/craft window, so a profession switch fires a window `CLOSE` immediately followed by a `SHOW`, and we tore down synchronously on the `CLOSE` — collapsing our window in that gap before the `SHOW` reopened it (disabling Skillet made it stop). Fix: the teardown is now debounced (`CraftingEngine:ScheduleClose`) — on a `CLOSE` we wait 0.2s and only fold the window up if **both** the trade-skill and craft sessions are still closed, so a profession-switch handoff (or a rival addon's event churn) can no longer close us. Location: `Modules/Crafting/CraftingEngine.lua`.

- **Finished crafts didn't always drop off the craft queue.** Two gaps: (1) completion tracking only ran for the queue's **Craft Next** button — crafting a queued recipe with the detail-panel **Craft** button left the made item stuck in the queue, because that path never told the queue a craft had started; (2) on the Vanilla/TBC Craft window (Enchanting), the queue expected one `UNIT_SPELLCAST_SUCCEEDED` per item in the batch even though `DoCraft` makes exactly one item per call, so an enchant entry never counted down to zero. Fix: both craft buttons now route completion tracking through the single `CraftingEngine:Craft` chokepoint (new `CraftQueue:TrackCraft`), and the Craft window registers a single expected success — so a queued recipe decrements as it's made no matter which button started it. Location: `Modules/Crafting/CraftQueue.lua`, `Modules/Crafting/CraftingEngine.lua`.

### Improvements

- **The Crafting tab is now resizable.** It previously opened at a fixed 820×600 with the resize grip removed entirely. It now has a draggable grip (minimum 820×540, no maximum) and the layout reflows to fit: the recipe list grows in both directions while the detail panel stays pinned full-width along the bottom and the queue panel stays pinned to the right. The chosen size is remembered (shared with the Browser tab's resizable size). Reported in-game. Location: `GUI/CraftingTab.lua`, `GUI/MainWindow.lua`.

- **Crafting and Professions search now matches each term independently across name + effect.** Effect text ships stat-first (e.g. `Agility +5`, `Weapon Damage +5`), so the old single-substring match couldn't find natural queries like `5 agi` or `5 agility` — `"5 agi"` simply isn't a substring of `"agility +5"`, which is why an Enchanting search for `5 agi` came back empty even though the effect-search feature was working. Search now splits the query on spaces and requires **every** term to appear somewhere in the recipe's name + effect, in any order, so `5 agi`, `agi 5`, `5 agility`, and `weapon damage` all match regardless of how the effect text is worded. Reported in-game. Location: `GUI/CraftingTab.lua`, `GUI/BrowserTab.lua`.

---

## [v0.8.0] (2026-05-30) — Crafting tab, cost-to-craft, and the LibProfessionDB data library

> **Heads-up:** this release moves the recipe database into the new standalone **LibProfessionDB** library and depends on it. It cannot load until LibProfessionDB is installed (it's a required dependency in the TOC / `.pkgmeta`), so it must not ship before that library is published.

### New Features

- **Crafting tab.** A full fourth tab modeled on TradeSkillMaster's crafting screen but in TOGPM's own style (AceGUI widgets, brand colour, shared tooltip handler). It **replaces the native profession window** when you open a profession — with a toggle button to drop back to the Blizzard UI — pre-populates a dropdown from your known professions, and lists every recipe with a difficulty-coloured name and an orange→yellow→green→grey skill-tier column. Local single-character crafting; a virtual-scroll raw-frame row pool keeps it instant on large recipe sets. Location: [GUI/CraftingTab.lua](GUI/CraftingTab.lua), [Modules/Crafting/CraftingEngine.lua](Modules/Crafting/CraftingEngine.lua).

- **Craft queue.** Queue recipes and craft them top-down, with click-drag to reorder so you can stack-rank what gets made first. Completion-tracked (watches `UNIT_SPELLCAST_SUCCEEDED`) and persisted as a proper per-character table. Location: [Modules/Crafting/CraftQueue.lua](Modules/Crafting/CraftQueue.lua).

- **Cost-to-craft.** A per-recipe **Crafting Cost** total (on the recipe-name row, above the Missing Materials label) plus a per-reagent **Cost** column, summed by a unified price provider. Sources, in priority order: the Auction House (TOGPM's own scan, or Auctionator when you opt in) then a shipped vendor-price table. Markers: `*` = a reagent has no price yet (total is a lower bound), `~` = a contributing price is stale, `—` = nothing priced. Location: [Modules/Price.lua](Modules/Price.lua), [GUI/CraftingTab.lua](GUI/CraftingTab.lua).

- **Built-in Auction House scan — no Auctionator required.** Opening the Auction House auto-fires a one-pass full scan (legacy `getAll` on Era/TBC/Wrath, `C_AuctionHouse.ReplicateItems` on Cata/MoP) that builds TOGPM's own price DB — no button to click. Modeled on Auctionator's FullScan: a dedicated scan frame silences every other `AUCTION_ITEM_LIST_UPDATE` listener during the getAll so the Blizzard AH UI can't corrupt the result set; lowest per-unit buyout per item, batched across frames. Honours the server's ~once/15-min getAll throttle, and the scan is cached for the whole session so re-opening the AH inside the cooldown reuses it. Location: [Modules/AHScanner.lua](Modules/AHScanner.lua).

- **Auto-populated `[AH]` buttons.** Because the full scan knows every listed item, the per-row `[AH]` buttons across the Professions / Crafting / Missing / Cooldowns / Shopping List tabs now light up straight from it — no per-recipe "Scan AH" click. Location: [Modules/AHScanner.lua](Modules/AHScanner.lua) `GetListingsFor`.

- **Optional Auctionator integration (off by default).** A "Use Auctionator pricing" toggle under Settings → Auction House. Off by default so the addon uses its own scanned + vendor prices first; tick it to prefer Auctionator's price database when installed. Auctionator is an `OptionalDeps`, never required. Location: [GUI/Settings.lua](GUI/Settings.lua), [Modules/Price.lua](Modules/Price.lua).

- **Shipped vendor-price table.** A generated [Data/VendorPrices.lua](Data/VendorPrices.lua) gives thread, dyes, vials, flux and other vendor-bought reagents a cost out of the box — gated to genuinely vendor-sold items (emulator `npc_vendor`, unlimited-stock + gold-only, so drop/farmed mats are never mis-priced) and priced from wago ItemSparse.

### Changes

- **Recipe data now comes from the standalone LibProfessionDB-1.0 library.** TOGPM no longer bundles its own all-version-merged `Data/Recipes/*.lua`; those are removed and replaced by a small bridge ([Data/RecipeDB.lua](Data/RecipeDB.lua)) that points `addon.recipeDB` at the library's **point-in-time** recipe set for the running game version + locale. Because the library data is already version-scoped, the per-client expansion gates in BrowserTab / MissingRecipesTab (`minExpansion`, the `spellId > 25000` heuristic, the skill cap) now step aside for it — which also fixes the class of bug where legitimate high-ID Classic recipes were wrongly hidden. ProfessionDB is declared in `## Dependencies` and `.pkgmeta required-dependencies`.

- **Enriched, searchable effect text.** Enchanting recipes carry their effect (`+5 Weapon Damage`, `+1 All Stats`, …). The Crafting and Professions tab searches now match recipe **name OR effect** (so `5 damage`, `agility`, `mining` all find recipes), and both tabs' tooltips show the effect. Search boxes lost the non-functional AceGUI "okay" button and got clearer tooltips. Location: [GUI/CraftingTab.lua](GUI/CraftingTab.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua).

### Localization

- **Crafting tab is fully localized.** Every crafting-tab string is a locale key (no hardcoded text), defined in `Locale/enUS.lua` and present in all 15 shipped locale files so translators can localize in place — English fallback until then. The per-reagent **Cost** column also right-aligns cleanly (coin strings no longer wrap to a second line). Location: [Locale/](Locale/), [GUI/CraftingTab.lua](GUI/CraftingTab.lua).

- **Dutch (`nlNL`) native-speaker review.** Reviewed by a Dutch speaker: game-mechanic terms (profession / reagent / Auction House / cooldown names, etc.) kept in English, "watch" → "in de gaten houden", "characters" → "personages". Location: [Locale/nlNL.lua](Locale/nlNL.lua).

---

## [v0.7.6] (2026-05-29) — GetTradeSkillLine signature bug — every Classic scan was writing maxRank as skillRank

### Bug Fixes

- **"Can learn now" filter on Missing Recipes was comparing recipes' required-skill against the character's MAX skill instead of their current rank.** Reported in-game: a 267/300 Vanilla Blacksmith named Genguin with the filter on still saw 116 missing recipes including every 290 / 295 / 300 Plan (Volcanic Hammer, Thorium Leggings, Imperial Plate Chest, Runic Plate Shoulders, etc.) — recipes that were clearly above his actual rank. Root cause: [Scanner.lua](Scanner.lua) `ScanTradeSkillInto` read the trade-skill window header as `local skillName, _, skillRank, skillMax = GetTradeSkillLine()` — a 4-return signature with `texture` discarded in position 2. That's the **modern WoW (pre-`C_TradeSkillUI`) signature**, but on **every Classic version** (Vanilla / TBC / Wrath / Cata / MoP) `GetTradeSkillLine()` returns just `(name, rank, maxRank)` — 3 values, no texture. Confirmed against AllTheThings (`src/UI/Windows/Tradeskills.lua:167`) and MissingTradeSkillsList (`ui/event_handler.lua:168`), both of which run on every Classic expansion and use the 3-return signature. So our read was misaligned by one position: the `_` discarded the actual current rank, `skillRank` picked up `maxRank` instead, and `skillMax` came back nil and got defaulted to 300 inside `MergeRecipesIntoGdb`. Net effect for every Classic trade-skill scan since the addon was written: `gdb.skills[charKey][profId].skillRank = the character's MAX skill`, `skillMax = 300` regardless of cap. Nothing read these fields until v0.7.4's "Can learn now" filter, so the bug stayed invisible for the entire pre-v0.7.4 history. Then the filter compared each recipe's `requiredSkill` against a `skillRank` that was silently pinned to the player's max forever, and every recipe up to that max passed through. **Fix:** changed the read to `local skillName, skillRank, skillMax = GetTradeSkillLine()`. Existing affected players need to open each trade-skill window once post-update to overwrite their stale `gdb.skills` entries with the correctly-read rank — same self-healing model as the v0.7.5 `ScanCraftSkillInto` fix for Vanilla Enchanters. Location: [Scanner.lua](Scanner.lua) `ScanTradeSkillInto`.

---

## [v0.7.5] (2026-05-29) — "Can learn now" follow-ups + Browser cross-version gate + RecipeMaster crash sidestep + Alchemy data tidy

### Bug Fixes

- **"Can learn now" filter on Missing Recipes resurrected every recipe the character already knew.** Reported in-game: with the filter OFF a Vanilla Leatherworking char showed 33 missing recipes; flipping the filter ON jumped that to 155, because every recipe the char already knew (and the unfiltered list was correctly hiding) suddenly reappeared. Root cause was a structural bug in v0.7.4's first cut: the `canLearnOnly` branch was wired as another `elseif` in the existing skip-rule chain inside `BuildMissingList`, sitting BEFORE the `elseif knownByChar(spellId)` / `elseif knownByChar(data.teaches)` / `elseif knownByChar(data.craftedItemId)` checks. `elseif` short-circuits the rest of the chain once any branch's condition is true — so as soon as `canLearnOnly` was on, the chain landed in MY branch, set `skip` based purely on the skill-rank comparison, and never ran the known-by-char checks at all. Net effect: "known" recipes stopped being filtered out the moment the toggle came on. **Fix:** pulled the filter out of the `elseif` chain entirely. It now runs as a separate `if not skip and canLearnOnly then ... end` guard AFTER the elseif chain finishes — so all the existing skip rules (minExpansion, requiredSkill cap, season, knownByChar variants, rank-book caps, unknown-spell gate) get a chance to mark a row skipped first. The "Can learn now" filter only ever tightens the visible set; it never relaxes earlier rules. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `BuildMissingList`.

- **Vanilla Enchanters saw an empty "Can learn now" list — every Enchanting recipe got hidden.** [Scanner.lua](Scanner.lua) `ScanCraftSkillInto` is the legacy Craft-API scan path Vanilla uses for Enchanting (and a couple of similar trade-skill-like Crafts) instead of the modern TradeSkill API. v0.7.4 and earlier only read the SKILL NAME from `GetCraftDisplaySkillLine()` and hardcoded `skillRank = 0, skillMax = 300` when calling `MergeRecipesIntoGdb`. The actual API returns `(name, rank, maxRank)` — the 2nd and 3rd return values were just being discarded. v0.7.4's "Can learn now" filter then compared every recipe's `requiredSkill` against the persisted `skillRank = 0`, and since virtually every recipe has `requiredSkill > 0`, every Enchanting recipe got hidden when the filter was on. **Fix:** read all three return values from `GetCraftDisplaySkillLine` and pass the real rank/max through. Existing Vanilla Enchanters need to open their Enchanting window once post-update to overwrite the stale `gdb.skills[charKey][333].skillRank = 0`; the next scan re-populates correctly. Location: [Scanner.lua](Scanner.lua) `ScanCraftSkillInto`.

- **"Can learn now" still let high-skill Blacksmithing / Tailoring / etc. recipes through for low-rank chars.** Coverage gap in the shipped recipeDB: ~13% of Blacksmithing entries, ~16% of Tailoring entries, smaller fractions across other professions ship without an explicit `requiredSkill` field — because the upstream sources (recipe scroll's `RequiredSkillRank`, trainer SQL's `ReqSkillRank`) didn't supply a value. v0.7.4's filter only checked `data.requiredSkill`, treated nil as "unknown → keep visible" per the original spec, and let those high-tier recipes through; a 267 Blacksmith with the filter on still saw 300-skill recipes in their list. **Fix:** when `requiredSkill` is nil, fall back to `data.difficulty[1]` — the orange threshold, which IS the lowest skill rank the recipe can actually be cast at. Better proxy than "unknown" for the recipes our DB has incomplete `requiredSkill` coverage for. Recipes with NEITHER field still pass (true unknowns — same intentional permissive behaviour as v0.7.4). Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `BuildMissingList` gate resolution.

- **"Show all recipes" on the Browser tab leaked cross-expansion content on Vanilla / TBC clients.** The shipped `addon.recipeDB` is a universal union of every recipe across Vanilla / TBC / Wrath / Cata / MoP (built from wago.tools' MoP build, which inherits every earlier expansion's SkillLineAbility entries), so iterating it unfiltered on a Vanilla client surfaced Wrath / Cata / MoP recipes — both via the "Show all recipes" toolbar checkbox AND via guild view when a peer in a different-version guild had broadcast their data. The MissingRecipesTab already applied a per-client gate (`minExpansion` + spell-ID-greater-than-25000 defensive rule + `requiredSkill > clientMaxSkill` cap + season flag), but BrowserTab had no such gate. **Fix:** pulled the rule set into a `passesClientGate(profId, recipeId)` helper inside `BuildRecipeList` and applied it to every view path — `guild`, `mine`, `missing`, and the `showAll` toggle alike. Browser now agrees with MissingRecipesTab on what's reachable on the current client. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua) `BuildRecipeList`.

- **RecipeMaster's tooltip hook caused a 100+ error storm every time you opened Missing Recipes.** RecipeMaster's `TooltipHandler.lua:165` and `:176` register `OnTooltipSetItem` and `OnTooltipSetSpell` handlers on `_G.GameTooltip` via `GameTooltip:HookScript`. On Vanilla their `cachedRecipes` table is empty, so `getRecipeInfo` returns nil for every recipe-scroll tooltip; `getAllCharactersRecipeStatus` then hands the nil into `isSkillLearnedByCharacter` which nil-indexes `recipe.teaches` at `RecipeHandler.lua:43`. Every mouseover threw. v0.6.1 tried wrapping our `SetItemByID` call in `pcall` — script-handler errors are dispatched by WoW outside the caller's stack, so pcall never saw them. v0.7.5's first attempt swapped `geterrorhandler()` for a no-op during the call — BugGrabber (BugSack's capture lib) hooks at a deeper level than `seterrorhandler` reaches, so it still logged them. **Final fix:** lazy-create a private `TOGPMMissingRecipeTip` GameTooltip frame inheriting from `"GameTooltipTemplate"` (the same virtual template `_G.GameTooltip` itself is built from — see [Blizzard_GameTooltip/Mainline/GameTooltip.xml](file) line 4) and route every Missing-Recipes-row tooltip through that instance instead of the global. Same template = full Blizzard appearance, full `SetItemByID` / `SetSpellByID` / `SetText` API. Different frame instance = RecipeMaster's `HookScript` on the global never fires. Zero errors, full rich tooltip preserved. Other tabs continue using the global GameTooltip — they don't surface "Recipe:" / "Pattern:" prefixed items so RecipeMaster's `isItemARecipe` gate never matches and the broken path never runs. Location: new `MissingRecipesTab:GetCustomTip()` lazy-init + every `GameTooltip:` call in the row-OnEnter handler swapped for `tip:`. [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

### Data

- **Recipe: Elixir of Tongues (spell 2336) and Recipe: Cowardly Flight Potion (spell 6619) removed from the Alchemy recipeDB.** Player-confirmed not obtainable in current Classic Era / Anniversary. Were showing as missing on every alchemist with no source data because the underlying recipe scrolls (item 2556 / 5641) genuinely don't drop / spawn. Cleaner to drop them than show with "Unknown" source forever. Location: [Data/Recipes/Alchemy.lua](Data/Recipes/Alchemy.lua).

- **Source categories added for Recipe: Restorative Potion (spell 11452) and Recipe: Greater Holy Protection Potion (spell 17579).** Both were showing "Unknown" in the Missing Recipes Sources column. Restorative Potion tagged as `quest` (rewarded by Uldaman Reagent Run / Badlands Reagent Run / Badlands Reagent Run II). Greater Holy Protection Potion tagged as `drop`. UI only reads category presence, never the specific NPC/quest IDs, so the inner ID tables are intentionally empty — backfill specific IDs later if a tooltip ever surfaces them. Location: [Data/Sources/Alchemy.lua](Data/Sources/Alchemy.lua).

---

## [v0.7.4] (2026-05-29) — "Can learn now" filter on the Missing Recipes tab

### New Features

- **"Can learn now" checkbox on the Missing Recipes toolbar.** Player request. Hides recipes the selected character isn't skilled enough to train yet — strict comparison: only shows rows where the character's current skill rank (from `gdb.skills[charKey][profId].skillRank`) is at or above the recipe's `requiredSkill`. Recipes with unknown skill requirement (where neither the recipe scroll's `RequiredSkillRank` nor the trainer SQL's `ReqSkillRank` supplied a value — `requiredSkill` is nil) stay visible regardless of the filter, so officers scanning gaps don't miss anything we can't classify. Sits next to the existing "Include trainer-only" checkbox in the toolbar; off by default; state survives tab switches but resets on UI reload (same pattern as `_includeTrainer`). Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) — new `canLearnOnly` parameter on `BuildMissingList`, new state field `MissingRecipesTab._canLearnOnly`, new locale keys `MissingCanLearnOnly` / `MissingCanLearnOnlyDesc` in [Locale/enUS.lua](Locale/enUS.lua). Other locales fall back to English via AceLocale writeproxy until translations land.

---

## [v0.7.3] (2026-05-28) — Salt Shaker banker exclusion actually works now

### Bug Fixes

- **Salt Shaker banker exclusion shipped broken in v0.7.2.** The v0.7.2 fix added `addon.Bank.IsBanker(charKey)` in `Compat.lua` that rolled its own check: walk `TOG:GetBanks()`, compare each entry against `charKey:match("^([^-]+)")` (the short name without the realm suffix). On connected-realm guilds — which is to say, virtually all live Classic Era / TBC / Wrath realms — `TOG:GetBanks()` returns roster `member.name` values which are `"Name-Realm"` because cross-realm clusters report the realm suffix on every roster entry. My short-name comparison stripped the realm before comparing, so the LHS was always `"Name"` while the RHS was always `"Name-Realm"` — no entry ever matched, every banker fell through as non-banker, and the Salt Shaker filter never fired. **Fix:** delegate to TOGBankClassic's own canonical `TOG:IsBank(name)` method (in `TOGBankClassic/Modules/Guild.lua`) instead of rolling our own loop. `TOG:IsBank` accepts any name format, normalizes via its `NormalizeName` helper, and does an O(1) `memberRoster` lookup against the live banker set — bypassing all of the format-mismatch hazards. Location: [Compat.lua](Compat.lua) `addon.Bank.IsBanker`. The caller in [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua) is unchanged — same signature, just a working implementation behind it.

---

## [v0.7.2] (2026-05-28) — Bogus cooldown entries (mage talents, portals) evicted + transmute popup correctness + banker exclusion

### Bug Fixes

- **Non-profession spells (e.g. Impact rank 5 / spell 12360, Portal: Undercity) rendered as cooldown rows under alchemist / other profession characters.** Root cause was a missing whitelist on two paths: (1) `GUI/CooldownsTab.lua`'s `BuildRows` walked every spell ID in `gdb.cooldowns[charKey]` and fell through to `GetSpellInfo`/`GetItemInfo` for the row label, so any spell ID happily rendered as a "cooldown" — including Mage talents and class spells with no profession meaning. (2) `Scanner:OnGuildDataReceived`'s `cooldown:` leaf handler accepted any spell ID from a peer broadcast with no validation against the addon's known cooldown set. Stale entries from old v0.6.x code paths or buggy peer broadcasts therefore stuck around forever, displaying nonsense rows on every reload. **Fix:** two-part. (a) `BuildRows` now guards the single-spell branch with `data.cooldowns[spellId] or spellId == data.saltShakerItem` — anything not in `Data/CooldownIds.lua`'s whitelist gets silently skipped. Same defensive-display pattern as `IsVisibleCrafter`. (b) A one-shot `addon:RemoveBogusCooldowns` sweep runs at every `OnInitialize` after migration — walks `gdb.cooldowns`, strips any spell ID not in the whitelist (`data.cooldowns` / `data.transmutes` / `groupBySpell` / `saltShakerItem`), and stops the entries from re-broadcasting forward. Idempotent. Existing affected players see their cooldown DB cleaned on the next `/reload`; the display guard catches any new ones that arrive via future inbound payloads.

- **Transmute popup showed transmutes the alchemist doesn't know.** The cooldown-derived emit branch in `GUI/CooldownsTab.lua` accepted any spell ID in `tg.spellIds` whose live `GetSpellInfo` name matched `"Transmute"` — even when the alchemist's `gdb.recipes[171]` cross-reference returned no hit. Stale cooldown records (transmutes they had on CD before unlearning, or pre-v0.7.0 leftovers, or peer-broadcast pollution under wrong charKey) therefore surfaced as phantom popup rows for transmutes the char no longer knows. **Fix:** the cooldown-derived branch now requires `recipeBySpellId[sid]` to resolve (i.e., the spell ID is one the char actually owns per the recipe DB cross-reference). The "Transmute"-name fallback is removed — anything not backed by current recipe knowledge is silently filtered.

- **Transmute popup showed different per-row timers for spells that share one cooldown.** In Classic Era / TBC / Wrath, all alchemy transmutes share a single ~20-hour cooldown — but the game only records the CD under the spell ID the alchemist actually cast. The popup's per-row time column used `charCds[spellId]` to look up the time per entry, so the cast spell showed (e.g.) "5h 17m" while every other transmute in the same popup showed "Ready" — visually inconsistent and misleading (the others aren't actually castable). **Fix:** transmute-group popup rows now use the group's shared `row.expiresAt` (the max future expiry across every transmute spell the char knows) for every entry. Non-transmute group popups (Mooncloth tier, etc.) still resolve per-spell — those CDs are genuinely independent. Location: `GUI/CooldownsTab.lua` `ShowGroupPopup`.

- **TOGBankClassic banker alts surfaced spurious Salt Shaker cooldown rows.** A bank toon with no cooking skill had a stale Salt Shaker (item 15846) CD record in `gdb.cooldowns` — most likely from a pre-repurposing scan, or peer-broadcast pollution under the wrong charKey, or pre-v0.7.0 data that survived migration. The CD was display-only noise (bankers can't cast Salt Shaker anyway), but it cluttered the Cooldowns tab with a row that always read "Ready" and could never actually go anywhere. **Fix:** added `addon.Bank.IsBanker(charKey)` helper in `Compat.lua` that compares the charKey's short-name against `TOGBankClassic_Guild:GetBanks()`. The Salt Shaker branch of `BuildRows` in `GUI/CooldownsTab.lua` now skips emit when the row's charKey is a banker. No-op when TOGBank isn't loaded. **NOTE:** this first-pass implementation was broken on connected-realm guilds — see v0.7.3 for the fix.

---

## [v0.7.1] (2026-05-28) — Vanilla / Classic Hardcore scan-key bug + minimap position persistence

### Bug Fixes

- **Vanilla / Classic Hardcore recipes scanned but didn't display.** On TBC and later, `GetTradeSkillRecipeLink` returns `|Henchant:SPELLID|h…` for every profession, so `Scanner:ExtractTradeSkillId` returns the spell ID — which is the same key `addon.recipeDB` is built around, and the cross-reference at display time works. On Vanilla (and 1.15.x Classic Hardcore which inherits the same APIs), the link format is `|Hitem:ITEMID|h…` for everything except Enchanting, so `ExtractTradeSkillId` returns the crafted item ID instead. The scanner then wrote `gdb.recipes[197][2996] = { crafters = … }` (Bolt of Linen Cloth's item ID) while BrowserTab / DumpRecipe / every consumer looked up `gdb.recipes[197][2963]` (the spell ID). Same recipe, two different keys, lookup misses, UI shows nothing. A character could scan 60 Tailoring recipes and see none of them. Enchanting always worked because it uses `enchant:` links on Vanilla too; BS only "worked" on TBC for the same reason. **Fix:** a reverse lookup `addon:GetSpellIdForCraftedItem(profId, craftedItemId)` (built lazily per profession from `addon.recipeDB[profId].craftedItemId`). `MergeRecipesIntoGdb` and `MergeCraftersIntoGdb` now resolve item IDs to spell IDs before storing, so future scans + peer broadcasts land on the right key. Plus a one-shot recovery pass `addon:RemapItemKeysToSpellIds` runs at every OnInitialize — idempotent, walks `gdb.recipes`, and moves any item-ID-keyed entry whose value matches a `craftedItemId` in the shipped DB onto the corresponding spell-ID slot (unioning crafter sets when both keys carry data). Existing affected users get their data recovered on the next `/reload`. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua) (helper + recovery), [Scanner.lua](Scanner.lua) (`MergeRecipesIntoGdb` + `MergeCraftersIntoGdb`).

- **Minimap button always reset to its default angle (220°) on every `/reload`.** [GUI/MinimapButton.lua](GUI/MinimapButton.lua)'s `SetupMinimapButton` was passing a FRESH local table (`minimapData = { hide = ..., minimapPos = ... }`) to `LibDBIcon:Register` on each load. LibDBIcon does write the new angle back into the table when the user drags the button — but the throwaway local goes out of scope at function end and the updated `minimapPos` never reaches `Ace.db.profile`. On the next reload, SetupMinimapButton reads the original default value and re-pins the button there. **Fix:** give LibDBIcon a sub-table that lives directly on the AceDB profile (`Ace.db.profile.minimap`). LibDBIcon's writes now land in a persisted location, so the button stays where you put it across reloads, character switches, and full client restarts. The legacy `profile.minimapPos` field stays in place as a one-time seed for existing users so nobody loses their last-set position on the first v0.7.1 launch.

---

## [v0.7.0] (2026-05-28) — Flat universal recipe DB + libguildroster visibility gate + slim sync protocol (backwards-breaking)

This is a major architectural rework. The SV schema flattens from per-guild buckets to a single universal recipe table, the sync protocol drops the recipe-metadata leaf entirely (metadata lives in the shipped `addon.recipeDB` now), and crafter visibility is gated against libguildroster so departed members get swept out automatically. **Wire-protocol incompatible with v0.6.x and earlier** — the DeltaSync namespace bumps from `TOGPmv2` to `TOGPmv3`, so old clients and new clients silently don't sync with each other during the transition window.

### Architectural rework

- **Flat universal recipe table.** `TOGPM_GuildDB.global.guilds[guildKey]` is gone. Recipes live in a single `gdb.recipes[profId][recipeId] = { crafters = { [charKey] = guildTag } }` table — one row per recipe, every crafter (across every guild) tagged inline with the guild they were sync'd via. Per-character data (`cooldowns`, `skills`, `specializations`, `factions`, `accountChars`, `altGroups`, `syncTimes`) moves to the top level (charKey is globally unique, no guild scope needed). The recipe-metadata fields (name, icon, reagents, itemLink, recipeLink, isSpell, spellId) that used to be stored per recipe are **no longer in the SV at all** — they're looked up from the shipped `addon.recipeDB` at render time via the new `addon:GetRecipeName / GetRecipeIcon / GetRecipeReagents / GetRecipeCraftedItemId` helpers. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua) (new `GUILD_DB_DEFAULTS`, recipe-meta accessors).

- **Guild registry with FNV-1a tags.** Each guild gets registered in `gdb.guildRegistry[tag] = { name, faction, key }` where `tag` is a 6-hex-char FNV-1a-32 hash of the guildKey ("Faction-GuildName"). Deterministic — every client computes the same tag for the same guild, so a crafter sync'd from Alice's client and Bob's client gets the same tag locally. The reserved tag `"personal"` covers guildless own alts (only visible to the owning player). Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua) (`fnv1aHash6`, `GetGuildTagFor`, `GetCurrentGuildTag`).

- **libguildroster visibility gate at every display site.** New `addon:IsVisibleCrafter(charKey, crafterTag)` rule:
  1. Own alts (tracked via `accountChars`) are ALWAYS visible regardless of guild.
  2. Tag mismatch with the player's current guild → hidden AND queued in `gdb.pendingPurge` for the timed sweep.
  3. Tag matches but charKey isn't in `GuildCache:IsInGuild` → hidden + queued, unless they're an alt of someone in the roster (bank alts of in-guild mains stay visible via `IsAltOfInRosterCharacter`).
  Covers the "left the guild" + "switched guilds" cases symmetrically: when the user is guildless or in a new guild, every old-guild crafter fails rule 2 and gets queued for purge. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua).

- **Timed purge sweep on `OnRosterReady + 60s`.** `GuildCache:RegisterCallback("OnRosterReady", ...)` schedules `addon:RunPendingPurge()` 60 seconds after the initial guild roster scan completes. The 60-second buffer covers straggler `GUILD_ROSTER_UPDATE` events on large rosters (>500 members) where the roster trickles in over multiple ticks. The sweep walks `gdb.pendingPurge` and for each charKey strips every reference across `gdb.recipes` (crafter sets), `cooldowns`, `skills`, `specializations`, `factions`, `syncTimes`, and `altGroups` (own entry + sibling references). Empty `guildRegistry` entries get dropped as their last crafter is removed. Net effect: the DB stays trimmed to active guild members forever, no long-term bloat. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua) (`RunPendingPurge`), OnEnable wires the callback.

- **Slim sync protocol.** DeltaSync namespace bumps from `TOGPmv2` to `TOGPmv3`. The `recipemeta:<profId>` leaf is REMOVED entirely (every byte of name/icon/reagents/links was redundant since receivers already have it in `addon.recipeDB`). The `crafters:<profId>` leaf shrinks to bare `{[recipeId] = {[charKey] = true}}` — guild tags are derived locally at receive time from the receiver's own current guild context (inbound data always arrives through the receiver's guild channel, so all crafters in the payload share the receiver's tag). Per-recipe payload drops by ~90%; hash-leaf negotiation gets much faster. Cooldowns leaf is unchanged. Location: [Scanner.lua](Scanner.lua) (`BuildLeafPayload`, `OnGuildDataReceived`, `MergeCraftersIntoGdb`).

- **Receiver hides unknown recipeIds silently.** If a sender's addon DB knows a recipe the receiver's (older or different-version) DB doesn't ship, the receive path skips it — no "Unknown #N" placeholder, no SV pollution. The right answer is "ship an addon update" rather than "sync metadata at runtime."

### New Features

- **Dutch (nlNL) locale added.** Same override-only mechanism as Thai and Filipino — `nlNL` isn't a WoW-recognized locale code (Dutch-speaking players play on enGB or enUS clients), so AceLocale never auto-selects it. Dutch users opt in via the Settings "UI Language Override" dropdown which now lists "Nederlands" alongside the existing 14 languages. Best-effort translation; native-speaker review welcome. Location: [Locale/nlNL.lua](Locale/nlNL.lua), [GUI/Settings.lua](GUI/Settings.lua).

- **"Show all recipes" toggle on the Browser tab toolbar.** Default off (today's behavior — only recipes someone in the guild knows appear). When on, every recipe in the shipped `addon.recipeDB` appears in the list with no-crafter rows rendered greyed out, so officers can scan the gaps at a glance.

- **"Show Missing" entry in the View dropdown.** Surfaces ONLY recipes nobody in the guild knows (across the selected profession or all professions). The dropdown entry is hidden until "Show all recipes" is on, so the two controls operate independently — toggle "Show all recipes" to see what's missing inline, switch View to "Show Missing" for a focused gap list. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua) (new toolbar checkbox + View dropdown entry, `BuildRecipeList` accepts `{ showAll = bool }` opts + new `missing` view-mode).

### Migration

- **v0.6.x → v0.7.0 is one-shot at first OnInitialize.** `MigrateGuildDb()` runs once when `gdb.schemaVersion` is missing or < 7. Cooldown timers are preserved (merged out of every old `gdb.guilds[guildKey].cooldowns` table into the new flat `gdb.cooldowns`) — those are time-sensitive and re-scanning loses the active expiry. Everything else is wiped: recipes / skills / specializations / hashes / lastScan all rebuild organically on the next trade-skill scan and DeltaSync exchange (cheap now that we're not syncing metadata). The old `gdb.guilds` tree is dropped. `accountChars` and `syncLog` survive in place (already top-level). **There is no rollback** — going back to v0.6.x on a v0.7.0-migrated SV would see an empty DB.

- **Bugs caught during pre-ship testing:**
  1. *UI Language Override was completely broken.* `ApplyLocaleOverride` read `self.db.profile.uiLanguageOverride`, but `self` is `addon` and the AceDB instance lives on the AceAddon object (`addon.lib`), so the read was always `nil`. The function fell through to `"auto"` and never applied the override — so picking Spanish, French, anything in Settings did nothing. **Fix:** read from `addon.lib.db` correctly. This bug pre-dated v0.7.0 (introduced in v0.6.2 when the override was added) and was just never noticed until a user tested with a non-default locale during v0.7.0 pre-ship.
  2. *`addon.PROF_NAMES` froze English strings at module load.* The table was populated with `[171] = L["ProfAlchemy"], ...` at file-load time, before `ApplyLocaleOverride` had a chance to mutate the AceLocale table. So even with the override fixed, profession dropdowns + tooltips would still show English. **Fix:** `PROF_NAMES` is now rebuilt via `addon:RebuildLocalizedTables()` (driven by a `PROF_LOCALE_KEYS` lookup), and `ApplyLocaleOverride` calls the rebuild after mutating the locale table.
  3. *`TAB_DEFS` in `GUI/MainWindow.lua` had the same module-load-time L capture problem.* Tab labels stayed English even when the AceLocale table had been mutated to Spanish. **Fix:** converted to a `getTabDefs()` function that reads `L["..."]` at tab-creation time.
  4. *`schemaVersion` was wrongly in defaults.* AceDB applies defaults BEFORE `OnInitialize` runs, so on the first v0.7.0 launch the default `schemaVersion = 7` got written into the SV before `MigrateGuildDb` could run — the migration's early-return check then tripped, the cooldown-merge walk never executed, and active cooldown timers appeared wiped (the data was still in `gdb.guilds[X].cooldowns` but stranded). **Fix:** removed `schemaVersion` from defaults so it's set ONLY at the end of a successful migration. Migration trigger also widened to re-run when `gdb.guilds` still exists, so SVs that hit the first-launch bug recover their cooldown data on the next reload after patch.
  5. *Thai entry in the UI Language Override dropdown rendered as boxes.* WoW's default fonts only ship glyphs for Blizzard's officially supported locales (Latin / Cyrillic / Han / Hangul) — Thai script falls outside that set, so the native-script label `ไทย` couldn't render. Cyrillic (`Русский`), Korean (`한국어`), and both Chinese variants all work because those scripts have native WoW font support. **Fix:** dropdown label changed to the Latin-script `Thai`. The Thai UI strings themselves are unaffected — selecting `Thai` still applies the `thTH` locale; only the dropdown LABEL changed.
  6. *`accountChars` / `altClaims` collision.* The flat schema collapsed two formerly-separate `accountChars` semantics — the local-only boolean flag set (`{[charKey] = true}` for `IsMyCharacter`) and the per-broadcaster sync'd alt-group array (`{[broadcasterKey] = [...]}`) — into one table. When the same charKey was both an own char AND a broadcaster, the array stomped the boolean for its own slot but other charKeys stayed as `true`, causing a runtime crash in `BuildLeafPayload` when broadcasting `accountchars:<charKey>` for those entries (`#group` on a boolean). **Fix:** split the two semantics into separate fields — `gdb.accountChars[charKey] = true` (local flag, unchanged) and the new `gdb.altClaims[broadcasterKey] = [...]` (sync'd array). All read/write sites (`OnPlayerEnteringWorld`, `BuildLeafPayload`, `OnGuildDataReceived`, `RebuildAltGroups`, `HashManager.ComputeAccountCharsHash`, `HashManager.HasContent`, `HashManager.RebuildOnFirstLoad`) updated to use `altClaims` for the array semantics. The DeltaSync leaf key (`accountchars:`) is unchanged on the wire — only the internal field name moved.

- **`ForEachGuildBucket` + `FindBucketForChar` compatibility shims** — both old helpers now operate over the single global table, so any GUI consumer that hadn't been migrated yet keeps working without code changes. The walk-every-bucket model collapses to a single virtual "bucket" that exposes the same field names (`recipes`, `skills`, `cooldowns`, etc.).

### Cleanup

- **Dead-code removal.** `recipemeta:<profId>` hash + leaf handlers removed from HashManager. `MergeRecipeMetaIntoGdb`, `BackfillBogusRecipeNames`, `BackfillReagentItemIds`, `ScrubObsoleteRecipeNames`, `isObsoleteItemName`, `isBogusName`, `cleanRecipeName`, `GetReagentScraper`, and the namespace-collision/obsolete-name guards in Scanner are now dead — left in place but unreferenced (will be stripped in a follow-up patch once we're confident the new path is stable). `/togpm backfill` is now a no-op that just prints a notice ("metadata lives in addon.recipeDB").

### Multi-version safety

The new schema and visibility gate are entirely additive on every supported client (Vanilla / TBC / Wrath / Cata / MoP). The shipped `addon.recipeDB` already loads per-game-version via the TOC includes, so each client sees the right recipe metadata at render time. The libguildroster gate falls back to "visible" if `GuildCache:IsInGuild` is unavailable (defensive: better to over-display than to hide a real crafter).

---

## [v0.6.3] (2026-05-28) - Profession-spec bonus-output indicator on the Cooldowns tab (TBC + Wrath) + every supported WoW locale + Thai/Filipino via UI Language Override

### New Features

- **8 new locale files + UI Language Override.** Locale coverage now spans every WoW-supported locale (`enUS`, `enGB`, `deDE`, `esES`, `esMX`, `frFR`, `itIT`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW`) plus two community-contributed locales that Blizzard's client doesn't natively support but TOGPM ships translations for (`thTH` Thai, `filPH` Filipino). The new **UI Language Override** dropdown in Settings (default `Auto`) lets any player force the TOGPM UI into any of the 14 languages regardless of their WoW client's actual locale — so a German player on an enUS Anniversary client can run the addon UI in German, and a Thai-speaking player on any client can run it in Thai. In-game item / spell / recipe / NPC names still come from Blizzard's APIs and render in the WoW client's actual language since those aren't shipped by this addon — only TOGPM's own UI strings get overridden. Dropdown labels show each language's name in its native script (`한국어`, `简体中文`, `ไทย`, etc.) so they're recognizable regardless of the current UI language.
  - **How it works:** new [Locale/_init.lua](Locale/_init.lua) defines `addon.NewLocale(code)` which writes every `L["key"] = "value"` to BOTH AceLocale's standard table (for the auto-detect path) AND a parallel `addon.Locales[code]` store (for the override path). At `OnInitialize`, `addon:ApplyLocaleOverride` mutates AceLocale's L table in place — so every existing `local L = LibStub("AceLocale-3.0"):GetLocale(...)` reference picks up the override without code changes elsewhere. A `/reload` hint prints on change since some captured strings may already be formatted into widgets. Existing 5 locale files (enUS / deDE / esES / esMX / frFR / ruRU) were migrated to the new helper — header-line swap only, body of `L[...] = "..."` assignments untouched.
  - **Bug fix bundled in:** v0.6.2's esES → esMX mirror block was broken (it lived inside esES.lua AFTER an `if not L then return end` guard, so on an esMX client the file exited at line 7 before reaching the mirror — net effect: esMX clients fell back to enUS, not Spanish, despite us claiming Spanish support for esMX). v0.6.3 ships a dedicated `Locale/esMX.lua` with identical content to esES, so esMX clients now get Spanish at addon load just like esES clients do. Divergence can be introduced later if any LATAM phrasing differs.
  - **Translation quality:** all 8 new locales (and the 2 community ones) are best-effort following the German-locale precedent — official Blizzard glossary for the 15 profession names per language, best-effort everywhere else. Native-speaker review welcome on every one.
  - **Multi-version safety:** all 5 TOCs (`TOGProfessionMaster.toc`, `_TBC`, `_Wrath`, `_Cata`, `_Mists`) updated to load the full 14-locale set + the `_init.lua` bootstrap. The override mechanism's runtime cost is one table mutation at OnInitialize (and again on each Settings change) — zero per-frame overhead, zero impact on the auto-detect path.

- **Spec-bonus indicator on the Cooldowns tab.** Small spec icon (12×12, sourced live from `GetSpellTexture` so no new art assets) renders to the left of the crafter name on cooldown rows where the crafter's profession spec gives bonus output on that specific cooldown. Hovering the icon shows a tooltip with the spec name (auto-localized via `GetSpellInfo`) and whether the bonus is **guaranteed 2x output** (tailoring cloth specs) or a **chance to proc extra output** (Transmutation Master). The detection works from any single TBC/Wrath alt running the addon — `IsSpellKnown` writes `gdb.specializations[charKey][profId] = specSpellId` and the value piggybacks the existing `crafters:` DeltaSync leaf for guild-wide propagation (same opportunistic-merge model as skill ranks, no extra hash leaves). Coverage:
  - **Transmutation Master** (Alchemy spec 28683) → indicator on every TBC + Wrath transmute row, including the collapsed transmute-group row.
  - **Mooncloth Tailoring** (spec 26797) → indicator on Primal Mooncloth (spell 26751).
  - **Shadoweave Tailoring** (spec 26801) → indicator on Shadowcloth (spell 36686).
  - **Spellfire Tailoring** (spec 26802) → indicator on Spellcloth (spell 31373).
  - **Intentionally out-of-scope:** Elixir Master and Potion Master procs apply to elixirs/flasks/potions, none of which are shared-cooldown crafts (no row on the Cooldowns tab to indicate on). Engineering Gnomish/Goblin specs gate exclusive recipes rather than producing bonus output. The TBC cloth-spec proc was changed to a flat 2x at patch 2.1 — listed as "guaranteed" in the tooltip rather than "chance".
  - **Multi-version safety:** the indicator render is gated on `addon.isTBC or addon.isWrath` only. Vanilla never had the proc system; Cata 4.0.1 removed it. On non-applicable clients the icon slot isn't reserved and column widths are unchanged (additive). Detection runs on all versions (writes empty `specs = {}` on Vanilla/Cata/MoP since no `IsSpellKnown` hits) so the addon never errors there.
  Location: [Data/CooldownIds.lua](Data/CooldownIds.lua) (new `SPEC_BONUSES` map exposed via `addon:GetCooldownData().specBonuses`), [Scanner.lua](Scanner.lua) (new `Scanner:DetectSpecializations` + `SPEC_SPELLS` catalog, wired into login deferred scan and `OnTradeSkillEvent`; `specializations` payload added to the `crafters:` leaf in `BuildLeafPayload` and parallel merge logic in `OnGuildDataReceived`), [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua) (new `getSpecBonus` helper + 14px reserved icon column in `DrawRow`).

### Code Reuse

- **Re-introduced the spec detection infrastructure that v0.6.0 ripped out.** v0.6.0's cleanup deliberately preserved the `gdb.specializations` AceDB schema entry and the purge logic in [GUI/Settings.lua](GUI/Settings.lua) as "zero-cost plumbing for re-introducing spec-aware filtering as a proper feature later" — that bet paid off this patch. The new `SPEC_SPELLS` catalog mirrors the structure of the previous one but trims out the speculative dead code (no profession filter side, no SPEC_SPELLS-as-filter-input wiring); just detection → store → render.

---

## [v0.6.2] (2026-05-27) - Three new EU locales: Spanish (esES), French (frFR), Russian (ruRU)

### New Features

- **Three new EU locale files shipped.** Extends v0.6.0's AceLocale-3.0 infrastructure with `esES` (Spanish — Spain), `frFR` (French), and `ruRU` (Russian). Each file mirrors the 265-key structure of [Locale/enUS.lua](Locale/enUS.lua) so any missing key falls back to English automatically. Profession display names use the official Blizzard glossary for each language (Alchemy → Alquimia / Alchimie / Алхимия, Tailoring → Sastrería / Couture / Портняжное дело, etc., all 15 professions). The `esES` file also mirrors its translations into the `esMX` (Latin-American Spanish) locale slot so esMX clients pick them up directly instead of falling all the way back to enUS — same Blizzard glossary, no need for a parallel file. Translations for the rest of the UI are best-effort following the German precedent (ship + iterate from player feedback); native-speaker review welcome. Location: [Locale/esES.lua](Locale/esES.lua), [Locale/frFR.lua](Locale/frFR.lua), [Locale/ruRU.lua](Locale/ruRU.lua).

### Improvements

- **All four non-English locales now load on every supported expansion.** v0.6.0 wired German only into the main (`TOGProfessionMaster.toc`) Classic Era TOC — the four variant TOCs (`_TBC.toc`, `_Wrath.toc`, `_Cata.toc`, `_Mists.toc`) still only included `Locale\enUS.lua`, meaning a German player on TBC Anniversary or Wrath got the English UI even though `Locale/deDE.lua` was sitting right there in the addon folder. Backfilled the `Locale\deDE.lua` include in all four variant TOCs alongside the three new EU locale entries; all five TOCs now ship the same 5-locale load list (`enUS`, `deDE`, `esES`, `frFR`, `ruRU`).

---

## [v0.6.1] (2026-05-26) - Defensive pcall around SetItemByID + German profession-name validation + manual TBC phase-override mechanism

### Data Quality

- **Manual TBC content-phase override mechanism** ([tools/manual_phase_overrides.json](tools/manual_phase_overrides.json)) — corrects recipes the ATT-derived phase map (v0.5.4) misclassified. ATT sometimes derives a recipe's phase from an `awp` patch tag or reputation gate that reflects when the recipe's DATA was last touched rather than when it became obtainable, so world-drop formulas available since TBC launch can wrongly end up gated behind a later phase. The override wins over the ATT value in `build_authoritative_data.py`'s `emit_recipe_file`; a `phase=1` override strips the phase field entirely so the recipe is always visible. First entries (user-reported by a TBC player): **Enchant Boots - Cat's Swiftness** (spell 34007) and **Enchant Boots - Boar's Speed** (spell 34008) — both BoE world-drop formulas available since TBC launch (Phase 1) but ATT had tagged them Phase 4, hiding them from the Missing Recipes tab on Phase 2. Now always-visible. Future phase misclassifications get the same one-line-JSON-entry treatment (report → add → regenerate) rather than re-deriving the whole ATT dataset.

### Improvements

- **All 15 German profession names now native-speaker validated.** v0.6.0 shipped with 9 names provided by the German contact and 6 my-best-guess standard WoW-DE terms (Herbalism, Skinning, Jewelcrafting, Inscription, Fishing, Smelting). Native-speaker review confirms all 6 guesses were correct as-shipped (Kräuterkunde, Kürschnerei, Juwelenschleifen, Inschriftenkunde, Angeln, Verhütten) — and corrected one of the original 9: **Tailoring** changes from `Schneiderkunst` to `Schneiderei` (the noun form for the profession). Updated [Locale/deDE.lua](Locale/deDE.lua) `L["ProfTailoring"]` and the `FilterProfessionDesc` example string accordingly.

### Bug Fixes

- **88x error storm in BugSack when opening Missing Recipes tabs against broken peer addons.** User report after v0.6.0 ship: opening the Leatherworking Missing Recipes tab generated 88 RecipeMaster errors (`RecipeHandler.lua:43: attempt to index local 'recipe' (a nil value)`) in BugSack. Investigation: RecipeMaster's `TooltipHandler` globally hooks the tooltip-set event chain, then calls `getAllCharactersRecipeStatus` which iterates the character's known spell IDs and indexes its own `recipeDB[spellId]` without nil-checking. When RecipeMaster's `recipeDB` isn't initialised for the current profession context (the locals dump showed `rm.recipeDB = {}`, `rm.displayedProfession = ""`), every lookup returns nil and the hook crashes. The bug exists in RecipeMaster, not in TOGPM, but our `GameTooltip:SetItemByID` call at [GUI/MissingRecipesTab.lua:821](GUI/MissingRecipesTab.lua) is what fires the tooltip-set event chain that RecipeMaster's broken hook listens on. v0.6.0's Missing Recipes accuracy fixes (the `craftedItemId` known-recipe fallback in particular) changed *which* recipes appear in the missing list — recipes the user genuinely doesn't have are now correctly shown instead of recipes they already knew. That shifted the set of hover targets toward exactly the subset RecipeMaster's broken nil-check trips over, exposing a latent bug at high volume.
- **Fix:** narrowly `pcall`-wrap the `GameTooltip:SetItemByID(f._itemId)` call only — same defensive pattern as the existing comment block at the same site contemplated for `LoonBestInSlot`. Blizzard's C-level `SetItemByID` runs to completion before third-party hook callbacks fire, so the tooltip itself still populates correctly; the pcall catches errors that bubble back up from the hook chain so they don't pile up in BugSack. Other call paths (`SetSpellByID`, text fallback, the surrounding `OnEnter`/`OnLeave` scripts) are unchanged. Tradeoff: pcall would hide future errors from our own code if we ever break the SetItemByID call site, but the pcall is narrowed to that single line to keep the blast radius small. The underlying RecipeMaster bug still needs reporting upstream — fix on their end is a one-line nil-check at `RecipeHandler.lua:43` before indexing `recipe`.

---

## [v0.6.0] (2026-05-26) - Multi-language support: German (deDE) is the first translation + Classic Era Missing Recipes accuracy fixes + spec dead-code cleanup

### New Features

- **Multi-language support; German (`deDE`) is the first translation.** Wired AceLocale-3.0 through every user-facing string in the addon — 265 keys covering the main window, all four tabs (Professions, Cooldowns, Reagents, Missing Recipes), the settings panel, all tooltips (column headers, button hovers, recipe rows, minimap), the supply-mail composer (subject + body), the bank-request dialog, every error / status print, slash-command help output, and every alert. Recipe names / item names / reagent names come back from the WoW client's `GetItemInfo` / `GetSpellInfo` localized for free because they're keyed by ID — zero work to ship those. The German `Locale/deDE.lua` mirrors the structure of `Locale/enUS.lua` exactly; any missing key falls back to English automatically via AceLocale's default-locale mechanism. The 9 core profession names (Alchemy → Alchimie, Blacksmithing → Schmiedekunst, Cooking → Kochkunst, Enchanting → Verzauberkunst, Engineering → Ingenieurkunst, First Aid → Erste Hilfe, Leatherworking → Lederverarbeitung, Mining → Bergbau, Tailoring → Schneiderkunst) were provided by a German-native contact; the remaining 6 (Herbalism, Skinning, Jewelcrafting, Inscription, Fishing, Smelting) use standard WoW-DE terminology pending native-speaker review. Native-speaker review for the full string set is also welcome. Adding additional locales (`frFR`, `esES`, `ruRU`, `zhCN`, etc.) is now a copy-template-and-translate task — no further code changes needed. Location: [Locale/deDE.lua](Locale/deDE.lua), [Locale/enUS.lua](Locale/enUS.lua), [TOGProfessionMaster.toc](TOGProfessionMaster.toc).

- **Profession names propagated through the locale table.** `addon.PROF_NAMES` (in [TOGProfessionMaster.lua](TOGProfessionMaster.lua)) now reads from `L["ProfAlchemy"]` etc. instead of carrying hardcoded English. The table is the single source of truth for profession display names across the entire addon — every dropdown (Profession Browser, Cooldowns filter, Missing Recipes filter), the `[TOGPM]` item tooltip line, and the crafter-online alert text all pull from it. One locale change propagates to every site automatically.

### Bug Fixes

- **Missing Recipes on Classic Era flagged recipes you already know as missing.** User report on a Cooking character: 82 recipes shown as missing despite knowing ~99% of them. Same on Leatherworking: 243 missing despite knowing nearly all of them. Two distinct issues stacked:
  1. *Known-recipe detection mismatch.* For non-Enchanting professions, `gdb.recipes[profId]` is keyed by **crafted-item ID** (e.g. Charred Wolf Meat lives at key 2679, the item id, not key 2538, the spell id). The match against the authoritative `addon.recipeDB` then relies on `rd.spellId` being populated on the scanned entry. `BuildSpellNameCache` in [Scanner.lua](Scanner.lua) walks the player's spellbook to map recipe-name → spell-id, but on Classic Era this enumeration misses some profession recipe spells (they're not flagged as "spell" spellbook items the way TBC+ flags them), leaving `rd.spellId` nil. Without `rd.spellId`, `knownByChar(spellId)` returned false for recipes the player actually knows, and they showed up as "missing."
  2. *Post-Vanilla recipes leaking onto Era clients.* The recipe DB has `minExpansion` coverage gaps — Vanilla baseline recipes correctly carry no tag (intentional, they show on every client), but a handful of TBC / Cata / SoD recipes were also untagged in v0.5.7 (Crystal Throat Lozenge spell 30047 TBC, Smoked Redgill 470370 post-Cata, Prowler Steak 1225758+ SoD/Anniversary, etc.) and slipped past the existing cross-expansion gate.
  Fixes in [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `BuildMissingList`:
  - **`craftedItemId` fallback in the known-recipe check.** When iterating `addon.recipeDB[profId]` by spell ID, also check `knownSpells[data.craftedItemId]` — since the gdb table key IS the crafted-item ID for non-Enchanting professions, the lookup hits via the table key even when `rd.spellId` is nil. Sits alongside the existing `data.teaches` fallback.
  - **Defensive cross-expansion gate for untagged recipes on Classic Era.** When `data.minExpansion` is nil AND `clientExp == 1` (Vanilla) AND the recipe's spell ID is > 25000, hide it. Every Vanilla recipe spell ID sits in the 2000–25000 range; anything higher with no tag is post-Vanilla content the Era client can't learn. Belt-and-suspenders to the existing `requiredSkill > clientMaxSkill` filter, which only catches reqSkill > 300 (low-skill TBC recipes like Crystal Throat Lozenge slip past that check).
  Both fixes are purely additive (`elseif` branches in the existing skip-decision chain) — TBC / Wrath / Cata / MoP behavior is unchanged because the defensive gate is `clientExp == 1` only, and the `craftedItemId` fallback only adds matches, never removes them.

### Data

- **1 additional never-shipped recipe excluded:** Leatherworking spell 19106 "Onyxia Scale Breastplate" — the planned matching chest piece to the shipped "Onyxia Scale Cloak" (spell 19092, Onyxia attunement reward). The Breastplate was cut before going live; recipe scroll item 15780 and crafted item 15141 also never shipped. Removed from [Data/Recipes/Leatherworking.lua](Data/Recipes/Leatherworking.lua) and added to `MANUAL_EXCLUDED_SPELLS` in [tools/build_authoritative_data.py](tools/build_authoritative_data.py) so future rebuilds don't reintroduce it. User-reported on Classic Era.

### Code Cleanup

- **Removed unused specializations filter infrastructure.** Identified during the subclass-aware-filtering investigation that `data.specialization` is never populated on any recipe in the shipped DB — the filter line in `BuildMissingList` that checked it, along with the `playerSpec` / `specs` / `skillsBucket` local lookups feeding it, plus `Scanner:DetectSpecializations` and its `SPEC_SPELLS` catalog, was speculative future-proofing with no data source behind it. The dead-code path created a *latent* bug too: when `playerSpec` was nil (Vanilla, or any character pre-spec-quest on TBC+), the filter `data.specialization ~= playerSpec` would have hidden every spec-tagged recipe — except it never fired because no recipe was tagged. Ripped out the read path in [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) and the write path in [Scanner.lua](Scanner.lua). The `gdb.specializations` AceDB schema entries and the purge logic in [GUI/Settings.lua](GUI/Settings.lua) are *kept* in place — zero-cost plumbing for re-introducing spec-aware filtering as a proper feature later (would need a per-recipe spec data source that doesn't currently exist in any upstream source we mine).

### Known Gaps (intentional, deferred)

- **Profession-subclass filtering (LW: Tribal / Elemental / Dragonscale, Engineering: Goblin / Gnomish, BS: Armorsmith / Weaponsmith, Alchemy TBC: Potionmaster / Elixir / Transmutation, etc.) is deferred to a follow-up patch.** Requires authoring per-recipe spec tags that aren't in any upstream data source we currently mine (wago.tools `SkillLineAbility` doesn't expose spec gating). The dropdown UI infrastructure can be wired up cheaply once the data exists. User-driven dropdown (with auto-detect default via `IsSpellKnown`) is the intended UX shape.
- **Specific NPC names in the Missing Recipes "Sources" tooltips still render in English on a deDE client.** Recipe / item / reagent names already localize automatically via the WoW client's API (keyed by ID), but creature names aren't in any DBC (they're server-side data). Phase 2 work: extend [tools/build_authoritative_sources.py](tools/build_authoritative_sources.py) to emit a `Data/NPCNames_deDE.lua` from the `creature_template_locale` tables that ship in the AzerothCore / TrinityCore TDB dumps we already have. Same template covers `frFR` / `esES` / `esMX` / `ruRU`.
- **A few diagnostic slash-command outputs stay English** (`/togpm status`, `/togpm versioncheck`, `/togpm spellcache`, `/togpm dumprecipe`). These reference internal protocol terms (DeltaSync, P2P sessions, namespace, hash-cache, etc.) that don't translate cleanly and are power-user / maintainer tools.

---

## [v0.5.7] (2026-05-26) - Per-profession manual curation pass — 100% TBC Phase 2 requiredSkill coverage + 8 expansion-rebalance corrections + 9 never-shipped recipes excluded

### Data Quality

- **TBC Phase 2 visible recipes: 100% authoritative `requiredSkill` coverage across all 10 craftable professions** (2,271 recipes; was 94.9% / 117 gaps in v0.5.6). Filled via a per-profession manual review pass with cited values — every entry in [tools/manual_skill_overrides.json](tools/manual_skill_overrides.json) carries the `reqSkill`, the `source` attribution (Apprentice auto-grant / TRAINER_SHOW capture / Wowhead / quest reward / SoD content / etc.), the `verified_by` user, and the recipe's `name` for human readability when grepping the file. Coverage now stops at the edge of the in-game data — every recipe the player can see in their Missing Recipes tab on TBC Phase 2 has an authoritative skill requirement.

- **8 expansion-rebalance corrections.** TBC Anniversary's trainers enforce HIGHER `ReqSkillRank` values for several Vanilla Mining / Engineering recipes than the emulator SQL (AzerothCore Wrath + TrinityCore Cata) we pull from — Blizzard rebalanced trainer requirements between Vanilla and TBC and the emulators carry the pre-rebalance values. Validated via the v0.5.6 `TRAINER_SHOW` capture on Galdof; corrections now ship via `manual_skill_overrides.json` at top priority over the emulator SQL: Smelt Iron 100→125, Smelt Gold 115→155, Smelt Steel 125→165, Smelt Mithril 150→175, Smelt Truesilver 165→230, Smelt Thorium 200→250, Coarse Blasting Powder 65→75, Coarse Dynamite 65→75.

- **9 never-implemented spells removed from the recipe DB entirely.** Blizzard's DBC retains some planned-but-cut recipes that never shipped in any live patch. Previously these appeared as un-learnable rows in the Missing Recipes tab. Added to `MANUAL_EXCLUDED_SPELLS` at the build pipeline so they're filtered out before emit:
  - Enchanting: 22434 "Charged Scale of Onyxia" (sibling of the v0.5.5-excluded Refined Scale of Onyxia)
  - Alchemy: 11447 "Elixir of Waterwalking" (DBC tagged as Alchemy but actually a daily quest reward)
  - Engineering: 12719 "Explosive Arrow", 12720 (truncated placeholder name), 12722 "Goblin Radio", 12900 "Mobile Alarm", 12904 "Gnomish Ham Radio", 30561 "Goblin Tonk Controller", 30573 "Gnomish Tonk Controller"

- **119 hand-curated requiredSkill entries shipped.** Up from 12 in v0.5.6. Breakdown:
  - 27 Apprentice auto-grants across all 10 professions (Linen Cloak, Linen Bandage, Bolt of Linen Cloth, Light Leather, Handstitched Leather Boots, Rough Sharpening Stone, Copper Bracers, Smelt Copper, Rough Blasting Powder, Rough Dynamite, Minor Healing Potion, Elixir of Lion's Strength, Charred Wolf Meat, Roasted Boar Meat, Runed Copper Rod, Delicate Copper Wire, etc.) — all reqSkill=1 (Apprentice tier).
  - 6 Mining smelt rebalance corrections + 2 Engineering powder rebalance corrections (see above).
  - 11 Vanilla mid-tier Mining / BS / LW / Tailoring / Cooking / Engineering / Alchemy quest / drop / vendor recipes (Smelt Dark Iron 230, Mooncloth Boots 290, Gordok Ogre Suit Tailoring+LW 285, Crafted Light Shot 30, The Mortar: Reloaded 205, Dimensional Ripper - Everlook 285, Ultrasafe Transporter - Gadgetzan 285, Tranquil Mechanical Yeti 250, Goldthorn Tea 175, Smoked Desert Dumplings 285, Crystal Throat Lozenge 300, Restorative Potion 215, Gurubashi Mojo Madness 315, Enchant Bracer - Minor Health 70).
  - 6 TBC Alchemy primal transmutes (all 385).
  - 6 TBC Alchemy flasks + Super Rejuvenation Potion (all 390).
  - 5 TBC Alchemy Major Protection cauldrons — the Discovery-system recipes (all 360).
  - 47 SoD / Anniversary Phase 1-7 content recipes across all professions — values from Wowhead / community sources, tagged with the SoD phase in the JSON source field.

- **Inscription stays out of TBC visibility scope.** Inscription was introduced in Wrath; its recipes are correctly filtered out by `minExpansion ≥ 3` for TBC clients. The 50.5% Inscription coverage from v0.5.6 doesn't affect what TBC users see (it's all hidden). Future manual curation passes can extend the overrides to Wrath/Cata/MoP-visible recipes as Anniversary advances expansion content.

### Manual Override Workflow (for future maintainers)

When a user reports a missing-skill recipe:

1. Check the Missing Recipes tab — note the spell ID from the `[TOGPM] itemId=... spellId=...` debug line on the tooltip (enable via Settings → Item tooltip).
2. Look up the real requirement on Wowhead / trainer / in-game.
3. Add to `tools/manual_skill_overrides.json` with `reqSkill`, `source`, `verified_by`, and `name` fields. Group with the appropriate `_comment_*` separator for readability.
4. Re-run `python tools/build_authoritative_data.py` and verify with a quick coverage probe.
5. For recipes that are in DBC but never shipped in live, add to `MANUAL_EXCLUDED_SPELLS` in `build_authoritative_data.py` instead.

---

## [v0.5.6] (2026-05-25) - Recipe-skill data quality pass — name-match scroll linker + hand-curated overrides + in-game trainer observation capture + tooltip toggles off by default

### New Features

- **Recipe-scroll name-match supplemental linker in build pipeline.** Closes a long-standing data gap: many WoW recipe scrolls implement their teach effect via a generic "Learning" spell (spell 483) whose effect is then chained server-side to grant the specific craft spell. Blizzard's `ItemEffect` table only captures the item→Learning link, NOT the item→specific-craft link — so our pipeline previously missed ~80-100 recipe-scroll links per profession (e.g. Pattern: Mooncloth Robe → Craft Mooncloth Robe spell). The new linker exploits WoW's predictable recipe-scroll naming convention ("Pattern:" / "Plans:" / "Recipe:" / "Formula:" / "Schematic:" / "Design:" / "Manual:" / "Technique:" + craft name), strips the prefix, and matches the remainder against `SpellName`. 97% hit rate on Vanilla (1,047 of 1,082 recipe scrolls match a spell). The 35 unmatched are mostly singular/plural mismatches, legacy "Imbue X" enchant naming, and skill-rank books that aren't recipes. Validated at the recipe level: every name-matched scroll now flows its `ItemSparse.RequiredSkillRank` into the recipe's `requiredSkill`, AND the scroll's item ID becomes the recipe's `itemId` (so MissingRecipesTab can render the scroll icon + chat-insert link). Coverage on TBC-visible recipes jumped from ~80% to **94.9%** (only 117 of 2,280 visible recipes still show `-` for unknown skill requirement). Location: [tools/build_authoritative_data.py](tools/build_authoritative_data.py) `spell_by_name` lookup + recipe-prefix walk + `items_by_spell` augmentation.

- **Hand-curated `manual_skill_overrides.json` as top-priority `requiredSkill` source.** For the residual recipes whose data isn't in ANY DBC dump OR emulator SQL source (true apprentice auto-grants like Linen Cloak / Smelt Copper / Delicate Copper Wire, plus a few quest-direct-grants whose scrolls don't exist in the current DBC like Smelt Dark Iron / Gordok Ogre Suit). Each entry includes `reqSkill`, `source` (e.g. "Apprentice JC auto-grant"), `verified_by` (whose call), and `name` (for human readability when grep-ing the JSON). Wired as the top of the priority chain: manual override > scroll `RequiredSkillRank` > trainer SQL `ReqSkillRank` > `-` (unknown). Lets the maintainer correct any of the lower-tier sources by adding a single JSON entry without rebuilding the whole pipeline. Initial seed (JC apprentice auto-grants): Delicate Copper Wire 25255, Braided Copper Ring 25493, Woven Copper Ring 26925, Rough Stone Statue 32259 all = 1. Per-profession curation pass to follow incrementally. Location: [tools/manual_skill_overrides.json](tools/manual_skill_overrides.json), [tools/build_authoritative_data.py](tools/build_authoritative_data.py) `_load_manual_skill_overrides`.

- **In-game trainer observation capture (`gdb.trainerObservations`).** New `TRAINER_SHOW` / `TRAINER_UPDATE` event hook in [Scanner.lua](Scanner.lua) `OnTrainerShow` that captures the EXACT `ReqSkillRank` Blizzard's server enforces for every spell a trainer offers (via `GetTrainerServiceSkillReq(i)` — same numeric value as the trainer's "Requires Tailoring (100)" tooltip line). One trainer visit captures every spell that trainer teaches in a single event. Stored as `gdb.trainerObservations[spellId] = { reqSkill, moneyCost, profId, observedBy, observedAt }` — top-level table, deliberately named to be grep-able in SavedVariables for easy extraction by the maintainer. Three-tier link resolution from the trainer service link: (a) direct spell-ID extraction from `enchant:` / `spell:` link prefixes; (b) reverse-lookup via `craftedItemId` against shipped `recipeDB` when the link is an `Hitem:` (the TBC pattern — service link is the produced item, not the spell); (c) name match for spells with no craftedItemId (Enchanting recipes). Single-user validation across 9 trainers (BS / Tailoring / LW / Engineering / Alchemy / Mining / Cooking / Enchanting / JC) captured 369 entries: 361 confirmed agreement with shipped values, 8 revealed legitimate TBC-era Blizzard rebalances on Mining smelts (Smelt Iron 100→125, Smelt Mithril 150→175, Smelt Truesilver 165→230, Smelt Gold 115→155, Smelt Thorium 200→250, Smelt Steel 125→165) plus 2 Engineering powders. DeltaSync wireup so observations propagate guild-wide is **deferred to a later patch** — the apprentice / quest-grant gap doesn't close via trainer visits anyway (trainers don't list those), so the marginal value of full guild propagation is low until we fill more of the manual override file. Setting toggle for opt-out also deferred. Location: [Scanner.lua](Scanner.lua) `OnTrainerShow`, [TOGProfessionMaster.lua](TOGProfessionMaster.lua) schema doc.

### UX Changes

- **Both `[TOGPM]` tooltip lines (crafters list + item/spell IDs) now default OFF.** Previously v0.5.5 shipped them ON, which added two lines to every item tooltip the user hovered (bags / AH / chat links / vendors / mailbox). Default flipped to off so the addon stays silent on tooltips until the user opts in via Settings → Item tooltip section. Existing users who installed v0.5.5 keep their explicit value (AceDB doesn't overwrite already-saved profile entries). New users / fresh profiles get the off-default. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua) `SETTINGS_DEFAULTS`.

### Investigation Notes (for future v0.5.x work)

- Confirmed dead-ends for the residual `requiredSkill` gap: DBC `SpellLearnSpell` table doesn't exist on wago, `SpellEffect[Effect=36]` (LEARN_SPELL) has no rows linking profession-train spells to their auto-granted apprentice recipes, AllTheThings `Professions.lua` only lists recipes with notable sources (drops/quests), Blizzard's Battle.net Game Data API exists for Classic namespaces but the recipe endpoint isn't implemented (and even retail's recipe endpoint exposes no `required_skill` field). The auto-grant logic lives entirely in emulator C++ source (e.g. AzerothCore's `LearnDefaultProfessionRecipes`). Hand-curation via `manual_skill_overrides.json` is the path forward — small per-profession passes as the maintainer has bandwidth.
- Per-recipe coverage diagnostics added: TBC Phase 2 visible breakdown shows JC at 100%, BS 97.7%, Cooking 95.9%, LW 95.1%, Tailoring 95.1%, First Aid 94.1%, Enchanting 93.8%, Engineering 93.1%, Mining 90.5%, Alchemy 86.2% (laggard, 27 of 196 still `-`).

---

## [v0.5.5] (2026-05-25) - TBC tooltip rewrite + recipe icons + shift-click link insert + authoritative skill requirements + obsolete-name scrub + cross-expansion bleed + "My Characters" crafter list

### New Features

- **Recipe rows in the Profession Browser now show the actual crafted-item icon.** Previously the rows displayed whatever `rd.icon` happened to hold — historically populated by stub creation paths that often stored a generic spell icon (blue spell-scroll for BS, net for Tailoring, `?` for JC, violin/bag for LW, NPC face for Black Dragonscale, etc.). Icon resolution now goes: (1) crafted item ID parsed from `rd.itemLink` (`Hitem:N`) — this works for both Classic Era item-keyed entries AND TBC spell-keyed entries where the recipe key is the spell ID but the itemLink still carries the produced item's `Hitem:N`. (2) `GetItemIcon(recipeId)` for Classic Era item-keyed fallback. (3) cached `rd.icon` last-resort. Spell-id/item-id collision detection: when the parsed itemLink ID equals the recipe's spell ID (common for Enchanting where stub creation poisoned the link with an unrelated item — e.g. spell 13522 / Enchant Cloak got `Hitem:13522` = "Recipe: Flask of Chromatic Resistance", spell 13868 / Enchant Gloves got `Hitem:13868` = "Frostweave Robe"), the collision is rejected and we fall back to the proper enchant scroll icon. Locations: [GUI/BrowserTab.lua](GUI/BrowserTab.lua) `BuildRecipeList` icon block.

- **Recipe rows now produce a working chat-insertable link on shift-click.** Previously shift-click silently did nothing on trainer-taught recipes and any stub-created entry where `rd.itemLink` and `rd.recipeLink` were both nil. New `ResolveRecipeLink(entry)` helper falls through `itemLink → recipeLink → GetItemInfo(id) → GetSpellLink(spellId) → synthetic "item:<id>"`. Applies to both the recipe-row hover handler in the list AND the drilldown header button. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua) `ResolveRecipeLink`.

- **Global item tooltips now append a TOGPM IDs line as a second branded line under the existing crafters line.** The new line shows `[TOGPM] itemId=N spellId=N` (in the addon brand color) so users can paste IDs into Wowhead etc. to troubleshoot icon/link issues. Appears on hover anywhere an item tooltip shows — bags, AH, vendors, chat links, mailbox. Two new Settings toggles in the Game Options panel let users disable each line independently: **"Show guild crafters on item tooltips"** and **"Show item ID / spell ID on item tooltips"** (both default on). The same brand-color lines also appear at the bottom of the Profession Browser's recipe-row and drilldown-header tooltips for consistency across every TOGPM tooltip surface. Locations: [Tooltip.lua](Tooltip.lua) `AppendCraftersNow` / `AppendBrandIdsLine`, [GUI/Settings.lua](GUI/Settings.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua) `AppendBrandTooltipLines`.

- **New per-recipe `craftedItemId` field shipped in the recipe DB.** Populated at build time from `SpellEffect[Effect=24].EffectItemType` — the canonical "this spell creates this item" mapping. Lets trainer-taught crafts (which have no scroll item) render the produced item's icon in the Missing Recipes tab instead of falling to a generic spell icon. Example: Heavy Weightstone (spell 3117) now ships with `craftedItemId=3241` and renders the actual stone icon; Coarse Sharpening Stone with `craftedItemId=2863`; Silver Rod with `craftedItemId=6338`; etc. Location: [tools/build_authoritative_data.py](tools/build_authoritative_data.py) `created_item_by_spell`, [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) trainer-only icon branch.

- **Skill column in Missing Recipes now shows the literal "Requires Blacksmithing (175)" tooltip value, sourced from authoritative data.** Three-tier resolution: (1) recipe-scroll `ItemSparse.RequiredSkillRank` — the LITERAL value the in-game tooltip shows on the scroll. (2) Trainer SQL `trainer_spell.ReqSkillRank` — the LITERAL value the trainer NPC enforces; sourced from AzerothCore Wrath + TrinityCore Cata + NEW CMaNGOS Classic emulator data. (3) When neither source has data, the column shows `-` so the gap is visible — we explicitly do NOT fall back to SLA `MinSkillLineRank` (which is the placeholder `1` for many recipes) or the green-threshold proxy (which runs 0-5 points off the real value). Coverage: 80% of 5,864 recipes (4,693) have authoritative values; the remaining 20% (1,171, mostly auto-learned Apprentice-tier and a chunk of Inscription) show `-`. Validation against known recipes: Silver Rod=100, Silver Skeleton Key=100, Golden Rod=150, Arcanite Rod=275, Heavy Weightstone=125, Coarse Sharpening Stone=65, Adamantite Cleaver=330 — all match the in-game trainer/scroll tooltips exactly. Locations: [tools/build_authoritative_data.py](tools/build_authoritative_data.py) `required_skill` resolution, [tools/extract_emulator_trainers.py](tools/extract_emulator_trainers.py) `extract_all_skill_ranks` + new CMaNGOS Classic flat-layout parser, [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

- **Cooldowns tab cloth-spec icons fixed.** Primal Mooncloth / Spellcloth / Shadowcloth were showing a generic net icon because `GetSpellTexture` returns a placeholder for those craft spells. Added per-spell entries to `ICON_OVERRIDES` mapping each cloth spec spell to its produced bolt's item icon (Primal Mooncloth → Bolt of Primal Mooncloth item 21845, Spellcloth → Bolt of Spellcloth 24272, Shadowcloth → Bolt of Shadowcloth 24271). Location: [Data/CooldownIds.lua](Data/CooldownIds.lua) `ICON_OVERRIDES`.

### Bug Fixes

- **TBC Anniversary global item tooltip — the `[TOGPM] crafter1, crafter2` line never appeared.** Two distinct issues:
   1. **Hook never fired in TBC.** The legacy `OnTooltipSetItem` hook was registered only in the `else` branch when the modern `TooltipDataProcessor` API wasn't available. TBC Anniversary advertises `TooltipDataProcessor` (so `hasModern=true`) but never actually fires the PostCall — so we registered ONLY the modern hook, which never ran, and the legacy hook was skipped. Fix: register `OnTooltipSetItem` UNCONDITIONALLY alongside the modern path; the `_togpmAppended` dedup in `AppendCrafters` keeps the dual registration from double-appending. Location: [Tooltip.lua](Tooltip.lua) PLAYER_LOGIN handler.
   2. **`FindCrafters` returned nil for every item hover even when the crafters were present in `gdb.recipes`.** On TBC, `GetTradeSkillRecipeLink` returns `|Henchant:SPELLID|h[...]|h|r` links for EVERY profession (not just Enchanting). `Scanner:ExtractTradeSkillId` matches the `enchant:` prefix first and returns `(spell_id, isSpell=true)`, so every TBC recipe gets stored in `gdb.recipes` keyed by spell ID with `isSpell=true`. `FindCrafters` filtered `if not rd.isSpell and recipeId == itemID` — which matched nothing because EVERY TBC recipe has `isSpell=true`. Validated: user's Anniversary SavedVariables has 1,494 recipes with `isSpell=true` vs 11 with `isSpell=false` (Classic Era is the inverse). Fix: new `ResolveRecipeForItem(profRecipes, itemID)` helper tries the fast item-keyed lookup first (Classic Era pattern), then falls back to walking the spell-keyed entries and matching via the `Hitem:N` ID parsed out of `rd.itemLink` (TBC pattern). Non-destructive — doesn't require rescan or breaking sync hashes. Verified: Roasted Kodo Meat (spell 6414, isSpell=true, itemLink contains `Hitem:5474`) now resolves crafters when hovering the Roasted Kodo Meat item 5474. Location: [Tooltip.lua](Tooltip.lua) `ResolveRecipeForItem` / `FindCrafters`.

- **Settings panel — clicking the gear icon's close button threw a Lua error**: `AceConfigRegistry-3.0:ValidateOptionsTable(): TOGProfessionMaster.args.tbcAnniversaryPhase.sortByValue: unknown parameter`. The v0.5.4 TBC Anniversary phase dropdown used `sortByValue = true` which isn't a valid AceConfig field. Replaced with `sorting = {1, 2, 3, 4}` — explicit order array — so the dropdown lists Phase 1 → 4 instead of AceConfig's default alphabetical-by-label sort. Location: [GUI/Settings.lua](GUI/Settings.lua).

- **Missing Recipes — Classic-Era-exclusive recipes (Season of Discovery / Anniversary content) appeared on TBC/Wrath/Cata/MoP clients with broken icons.** Examples: spell 427061 "Mantle of the Second War" (`?` icon, no scroll), spell 1224639 "Scarlet Soldier's Stompers" (`#238329 (loading…)` placeholder, scroll item that doesn't exist in TBC's client DB). These are 1.15.x-only recipes that ship in our unified recipeDB because they appear in Vanilla's SkillLineAbility, but the older-expansion clients have no record of the spells OR the scroll items. Filter added in `BuildMissingList`: skip any recipe where `GetSpellInfo(spellId)` returns nil (the spell isn't in this client) AND the scroll item is also missing from the client (`GetItemInfoInstant(itemId)` returns nil — synchronous, distinguishes "item doesn't exist on this client" from "cache cold"). Conservative — only fires when BOTH spell AND item are unknown to the client. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `BuildMissingList`.

- **Missing Recipes trainer-only icon improvement.** When a trainer-taught recipe has no scroll, `GetSpellTexture(spellId)` often returned a generic/wrong icon. Now uses `entry.craftedItemId` (newly shipped in the recipe DB — see New Features) as the authoritative icon source via `GetItemIcon`. Falls back to `GetSpellTexture` only when no `craftedItemId` is available (Enchanting craft spells with no produced item — correctly shows the enchant scroll icon). Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `FillList` trainer-only branch.

- **Dev-sync PowerShell script (`wow-version-replication.ps1`) was copying `tools/`, `.claude/`, `CLAUDE.md`, and `.markdownlintignore` to non-source WoW installs.** The script's hardcoded `SkipPatterns` list had drifted from `.pkgmeta`'s authoritative `ignore:` list — `tools/`, `.claude/`, `**/*.bat`, `.markdownlintignore`, and `CLAUDE.md` were never excluded. Fix: aligned `SkipPatterns` to mirror `.pkgmeta` (so anything excluded from the CurseForge package is also excluded from local dev sync). Cleanup pass deleted previously-replicated artifacts from `_classic_` and `_anniversary_` installs. Includes a note that future ignores need to be added to BOTH files. Location: [wow-version-replication.ps1](wow-version-replication.ps1).

- **Recipe rows display obsolete Blizzard internal item names like "59 TEST Green Shaman Chest", "ZZOLD Design: Bracing Earthsiege Diamond", "DEPRECATED Formula: Enchant Chest - Exceptional Mana", "Manual: Crystal Infused Bandage [PH]"** — user reported "Green Shaman Chest" displaying as "59 TEST Green Shaman Chest" with "tens of recipes like this". Two distinct root causes:
   1. **Data side (~29 shipped recipes):** [tools/build_authoritative_data.py](tools/build_authoritative_data.py) collects `items_by_spell` from Blizzard's `ItemEffect` table then picks `items[0]` as the recipe's `itemId`. For many recipes Blizzard's DBC retains an obsolete variant of the recipe scroll (ZZOLD/TEST/DEPRECATED/UNUSED/[PH]) with a *lower* item ID than the live version — so sorted `items[0]` returned the obsolete one. Worst offender: 20 Wrath Jewelcrafting designs whose itemId pointed at `ZZOLD Design: ...` items (41403-41422) instead of the live 41397-41396 set. Fix adds an `is_obsolete_item_name()` filter (patterns: `\bTEST\b`, `\bQA\b`, `\bDEPRECATED\b`, `\bUNUSED\b`, `^ZZ`, `\[PH\]`, `\bOLD$`) that drops the bad item from the per-spell set *before* picking items[0]. Build pipeline now reports e.g. `skipped 386 obsolete item-teach rows (ZZOLD/TEST/DEPRECATED variants)` per build. Re-emitted `Data/Recipes/*.lua` — only 1 of ~29 bad entries survives (Crystal Infused Bandage, item 23689, whose [PH] suffix exists only in Wrath+ DBC; on Vanilla/TBC clients `GetItemInfo(23689)` returns the clean name).
   2. **Runtime side (spell-id / item-id namespace collision + cross-guildmate poison spread):** [Scanner.lua](Scanner.lua) `MergeCraftersIntoGdb` creates a stub recipe entry when `crafters:<profId>` arrives before `recipemeta:<profId>`, and `BackfillBogusRecipeNames` runs at PEW to heal `"? <id>"` placeholders. Both call `GetItemInfo(recipeId)` where `recipeId` is a **spell** ID — and the spell-ID namespace overlaps the item-ID namespace. Example: spell 26926 = "Heavy Copper Ring" (Jewelcrafting) but item 26926 = "59 TEST Green Shaman Chest" in TBC/Wrath/Cata/MoP ItemSparse. `GetItemInfo` happily returns the TEST name and we cached it as `stub.name`, so every render shows the bad name forever. **Worse:** once cached, the bad name was broadcast via `recipemeta:<profId>` and every other client's `MergeRecipeMetaIntoGdb` stamped it in too — one poisoned guildmate could re-infect every other user every time they synced. Fix has four parts:
      - New `isObsoleteItemName()` Lua helper (mirror of Python pipeline patterns: `TEST` / `QA` / `DEPRECATED` / `UNUSED` / `ZZ`-prefix / `[PH]` / trailing `OLD`).
      - `MergeCraftersIntoGdb` stub creation: when `GetItemInfo(spellId)` returns an obsolete-marker name, treat as nil and fall through to `GetSpellInfo` (the correct API for a spell-id stub).
      - `BackfillBogusRecipeNames` recovery: same `GetItemInfo` guard so the recovery pass doesn't re-stamp the TEST name.
      - `MergeRecipeMetaIntoGdb` (sync receive): drop incoming obsolete names from peers; treat existing local obsolete names as bogus and re-heal them. Kills the cross-guildmate re-infection loop — even if one guildmate is still running a pre-v0.5.5 version and broadcasts poisoned `recipemeta`, our merge no longer accepts it.
      - New `ScrubObsoleteRecipeNames()` one-time PEW pass: walks `gdb.recipes` and clears `rd.name` / `rd.icon` / `rd.itemLink` on any entry whose cached name matches an obsolete marker (left over from pre-v0.5.5 stubs in SavedVariables). Runs BEFORE the backfill schedule so the next `BackfillBogusRecipeNames` pass repopulates the cleared names via `GetSpellInfo`. Self-heals on `/reload` — no `/togpm purge` required. Logs `Scrubbed N obsolete recipe names (TEST/ZZOLD/DEPRECATED/[PH]) from cache` when something is actually cleaned.
      Locations: [Scanner.lua](Scanner.lua) `isObsoleteItemName` / `MergeCraftersIntoGdb` / `BackfillBogusRecipeNames` / `MergeRecipeMetaIntoGdb` / `ScrubObsoleteRecipeNames`, [tools/build_authoritative_data.py](tools/build_authoritative_data.py) `_OBSOLETE_NAME_PATTERNS` / `is_obsolete_item_name`.

- **"My Characters" view on the Profession Browser shows guildmate crafter names in each recipe's crafter list, making it look like the addon is treating guildmates as your alts** — user reported seeing "Gumshots and 29+ others for anti-venom" with the view set to My Characters. Root cause is NOT in the visibility filter (`mineVisible` correctly requires at least one MY-character crafter on line 207-213) and NOT in `IsMyCharacter` / `accountChars` (a new `/togpm myalts` diagnostic confirmed `global.accountChars` is clean: only the logged-in toon is flagged as MINE, every guildmate correctly returns `false`). The bug is that the CRAFTER LIST RENDER on each visible recipe still iterates every entry in `rd.crafters` and adds non-mine entries as plain crafter names alongside the user's own alts — so a recipe that one of YOUR alts knows AND that 30 guildmates also know renders with 30 guildmate names next to your alt. Reads exactly like "TOGPM thinks these guildmates are my alts" even though they're not. Fix: in `BuildRecipeList`'s render loop, the `else` branch that appends guildmate crafters is now gated on `viewMode ~= "mine"` — in `mine` view, only own-alt crafters render. `guild` view shows everyone as before. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua) `BuildRecipeList`.

- **Recipes from later expansions leaking into earlier clients' Missing list** (Wrath transmute spell 53771 "Transmute: Eternal Life to Shadow" showing on TBC; Wrath/Cata/MoP recipes generally surfacing as unobtainable rows on TBC Anniversary). Root cause exposed by user testing: the v0.5.3 cross-expansion filter (`requiredSkill > clientMaxSkill`) **wasn't working** because `requiredSkill` is sourced from `MinSkillLineRank` in wago.tools' `SkillLineAbility`, which defaults to `1` for many recipes (it represents the "becomes orange" threshold, NOT the learn requirement). The check `1 > 375` is never true, so nothing got filtered. Recipes were leaking because the build pipeline unions data forward across all 5 expansion builds (Vanilla → MoP), and wago.tools' MoP-build SkillLineAbility contains every spell ever shipped — meaning Wrath/Cata/MoP recipes ended up in the merged DB with no per-expansion gate. The fix adds an explicit `minExpansion` field per recipe (1-5 indexing Vanilla through MoP) set during the build-time merge to the EARLIEST build index where the spell first appeared in SkillLineAbility. A new `BuildMissingList` filter hides any recipe whose `minExpansion > clientExp` regardless of skill cap or phase tag — that's the primary cross-expansion gate now, with the skill-cap check kept as a belt-and-suspenders fallback. Validation: spell 53771 → `minExpansion=3` (Wrath), correctly hidden on TBC. Inscription drops to 0 visible recipes on TBC (it didn't exist pre-Wrath). Total: 3,388 of 5,865 recipes hidden on TBC clients that were previously visible. Locations: [tools/build_authoritative_data.py](tools/build_authoritative_data.py) (`merge_expansions` + `emit_recipe_file`), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `BuildMissingList`, `Data/Recipes/*.lua` re-emitted.

- **Hand-curated `MANUAL_EXCLUDED_SPELLS` exclusion list in the build pipeline** for recipes that exist in wago.tools / DBC data but were never actually obtainable in the live game (planned-but-cut content, leftover dev entries). First entry: spell 22430 "Refined Scale of Onyxia" — Alchemy recipe planned for Vanilla AQ40 but never implemented (would have bottlenecked Onyxia loot turn-ins). User-reported; verified non-obtainable via Wowhead comments + community sources. Removed entirely from `Data/Recipes/Alchemy.lua` at emit time (count drops 363 → 362). Future user reports of similar phantom recipes get appended to the list with a `# source` comment so the next maintainer can audit the entry. Location: [tools/build_authoritative_data.py](tools/build_authoritative_data.py) `MANUAL_EXCLUDED_SPELLS`.

### Known Gaps

- **Alchemy cauldron recipes show source "Unknown"** when they should show "Discovery" (made via Major Protection Potion discovery). Needs a new source kind + small hardcoded list. v0.5.6 candidate.

---

## [v0.5.4] (2026-05-25) - TBC Anniversary phase filter (hide future-phase recipes like Sunwell on Phase 2)

### New Features

- **TBC Anniversary phase filter on the Missing Recipes tab.** TBC Anniversary is currently live on Phase 2 (Serpentshrine Cavern + Tempest Keep), but the recipe DB we ship contains every TBC recipe including Phase 3 (Black Temple, Hyjal), Phase 3.5 (Zul'Aman), and Phase 4 (Sunwell, Magisters' Terrace, Shattered Sun). Users on Phase 2 were seeing Sunwell jewelcrafting designs and Black Temple drops in their Missing list with no way to actually obtain them. New Settings entry **"TBC Anniversary phase"** (visible only on TBC clients via `addon.isTBC`) lets the user pick the current live phase; `BuildMissingList` then hides any recipe whose `phase` field exceeds the selected value. Default = 2 (matches Anniversary live state on v0.5.4 release date). Users bump the setting as Blizzard advances phases. Locations: [GUI/Settings.lua](GUI/Settings.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua), [Locale/enUS.lua](Locale/enUS.lua), [TOGProfessionMaster.lua](TOGProfessionMaster.lua) (default).

- **Per-recipe phase data sourced from AllTheThings at build time.** Phase numbers are derived in a dev-only Python pipeline that reads ATT's per-expansion Lua data files via `lupa` (an embedded Lua VM in Python — chosen over regex-based parsing because executing ATT's actual Lua code is more reliable than trying to re-implement Lua semantics for ATT's compressed nested-call format). The pipeline merges recipe fields across **5 ATT files** (`Professions.lua`, `Instances.lua`, `Zones.lua`, `WorldDrops.lua`, `Craftables.lua`) since the phase-relevant data (`minReputation`, `awp`) is scattered — e.g. spell 42588 (Design: Kailee's Rose) has only basic fields in `Professions.lua` but its Shattered Sun reputation gate `minReputation={935: 9000}` only appears in `Zones.lua`. Phase derivation combines three signals in confidence order: (1) boss-drop containment inside a known TBC raid `inst()` wrapper (Karazhan→1, SSC→2, Tempest Keep→2, Hyjal→3, Black Temple→3, Magisters' Terrace→4, Sunwell Plateau→4); (2) faction reputation gate (Shattered Sun Offensive→4, Scale of the Sands→3, Ashtongue Deathsworn→3); (3) ATT's `awp` patch-added tag (≥2.4.0→4, ≥2.3.0→3). Fallback: no `phase` field emitted, addon treats as always-visible. Coverage on the 2,252 shipped TBC recipes: 16 tagged Phase 2, 109 tagged Phase 3, 87 tagged Phase 4. Locations: [tools/att_probe.py](tools/att_probe.py), [tools/att_extract_phase.py](tools/att_extract_phase.py), [tools/build_authoritative_data.py](tools/build_authoritative_data.py), `Data/Recipes/*.lua` re-emitted.

### Known Gaps

- **Recipes ATT doesn't tag with phase signals default to Phase 1 (always shown).** 88 of our 2,252 shipped TBC recipes have no entry in ATT at all; ATT also doesn't tag every Sunwell-era recipe with `awp` or `minReputation` (their schema only requires phase metadata on a subset). These slip past the filter and remain visible on earlier phases — opposite of the user's complaint, but the failure mode this release is biased toward (show extra rather than hide what shouldn't be hidden) since we can't distinguish "ATT doesn't know" from "ATT knows it's launch content."
- **Phase 3.5 (Zul'Aman) is currently bucketed as Phase 3 or 4** depending on the recipe's other signals — the patch table doesn't separate 2.3.0 (Zul'Aman) from 2.4.0 (Sunwell) cleanly enough for a sub-phase split. When Anniversary advances to Phase 3.5 in autumn 2026 we'll add a separate setting value and re-derive.
- **Wrath / Cata / MoP have no phase tags yet.** Same pipeline will produce them when those Anniversary cycles approach phase changes that matter; v0.5.4 is TBC-scoped because that's the immediate user-reported bug.

---

## [v0.5.3] (2026-05-23) - Cross-expansion recipe bleed + persistent "(loading)" placeholders

### Bug Fixes

- **Recipes from later expansions appearing in the Missing list on earlier-expansion clients** (e.g. MoP First Aid spell 102697 showing for a TBC Anniversary player who can never learn it; Wrath/Cata Jewelcrafting designs on TBC) — v0.5.0's recipe database is a UNION across every expansion's data shipped as a single `Data/Recipes/*.lua` set, loaded by every TOC variant. So a TBC client loads MoP recipes too even though they're unreachable. Fix in [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `BuildMissingList`: hide any recipe whose `requiredSkill` exceeds the current client's expansion cap. Caps: Vanilla 300, TBC 375, Wrath 450, Cata 525, MoP 600. Detected via the existing `addon.isVanilla` / `isTBC` / etc. flags from [Compat.lua](Compat.lua); no Data file changes needed. A future-expansion recipe shows up automatically once the player is on a later TOC variant that supports its required skill. Note: this is an expansion-level filter only — TBC content from later PHASES (e.g. Shattered Sun Offensive recipes during Phase 2 of TBC Anniversary) still surfaces because we don't have per-recipe phase metadata; that's a separate v0.5.4+ problem requiring phase tagging.

- **Rows persistently showing `#22430 (loading…)` instead of the recipe name** — `GetItemInfo` returns nil when an item is not yet in the WoW client cache (triggers an async load) AND returns nil indefinitely if the item id genuinely doesn't exist on the current client (e.g. some Vanilla recipe scrolls were removed from the game over the years even though wago.tools still has the spell). The previous fallback was a static "(loading…)" placeholder that never resolved in the latter case. Fix in [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) FillList: when the item name can't be resolved, fall back to the SPELL name (`GetSpellInfo(entry.spellId)`) and the spell icon (`GetSpellTexture`). The row now shows e.g. "Brown Linen Vest" via the spell name instead of "#22589 (loading…)" via the missing item. When the item later loads from the cache, `GET_ITEM_INFO_RECEIVED` triggers a refresh and we render the proper item display.

---

## [v0.5.2] (2026-05-23) - Skill-rank-up spells in the Missing list + cache-cold item crash

### Bug Fixes

- **Skill-rank-up + utility spells appearing in the Missing Recipes list** ("Master Alchemy", "Find Minerals", "Apprentice Jewelcrafting", etc. surfacing as missing "recipes") — `SkillLineAbility` in wago.tools is wider than just craftable recipes: it also includes the rank-up spells trainers hand out at each tier (Apprentice / Journeyman / Expert / Artisan / Master / Grand Master / Illustrious), profession specialisation spells, and utility toggles like "Find Minerals" / "Find Herbs" / "Find Fish". v0.5.0 / v0.5.1 emitted every SLA row, so these non-recipes leaked into the list. Filter in [tools/build_authoritative_data.py](tools/build_authoritative_data.py)'s `emit_recipe_file`: skip any spell where `reagents` is empty AND no `items` (recipe-scroll items) exist. Every real craft has at least one reagent (you need materials); every scroll-taught recipe has at least one teaching item. Anything missing BOTH is by definition not a craftable recipe. Re-ran Phase A; 149 non-recipe spells filtered across all professions (Mining -23, Engineering -14, Tailoring -13, Inscription -13, Blacksmithing -13, Cooking -9, etc.). New recipe total: 5,865 (was 6,014).

- **`Blizzard_ObjectAPI/Classic/Item.lua:320: table index is nil` crash storm STILL firing at higher spell IDs (e.g. 27667, 33209, 35752+) even after v0.5.1's nil-itemId fix** — different root cause this time: we now correctly pass a real, valid item ID to `GameTooltip:SetItemByID`, but when the item is not yet in the WoW client's item cache, `LoonBestInSlot`'s post-hook (AceHook-3.0 wrapper around SetItemByID) reads `GameTooltip:GetItem()` and gets back nil — the cache hasn't populated yet — then crashes calling `ContinueOnItemLoad(nil)`. Symptom: `Tooltip: fallback Show-hook fired for itemID = N` appears in chat (proving the item id IS valid) but BugSack still shows 289x Item.lua errors from LoonBestInSlot's stack. Fix in [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `OnEnter` handler: use `GetItemInfo(itemId)` as both a cache-presence test and an async-load trigger BEFORE deciding to call `SetItemByID`. When cached → call `SetItemByID` as before. When not cached → fall back to spell tooltip (`SetSpellByID`) AND the GetItemInfo call queues the item for fetch, so the next mouseover on the same row succeeds. Effectively the row "warms up" on first hover then renders the proper item tooltip on subsequent hovers. No more SetItemByID on cache-cold items, no more crash in LoonBestInSlot.

---

## [v0.5.1] (2026-05-23) - Lua error storm in Missing Recipes from passing spell ids to item-id APIs

### Bug Fixes

- **`Blizzard_ObjectAPI/Classic/Item.lua:320: table index is nil` Lua error firing 148-247x per Missing Recipes session, with the stack rooted in `TOGProfessionMaster/GUI/MissingRecipesTab.lua:683` (the row `OnEnter` handler calling `GameTooltip:SetItemByID`)** — v0.5.0 rebuilt the recipe DB keyed by recipe SPELL id (was the crafted-item id in the legacy PS data). The row code in [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) still treated `entry.spellId` as an item id and passed it to every item-id API: `GameTooltip:SetItemByID(spellId)`, `GetItemInfo(spellId)`, `GetItemIcon(spellId)`, `GetItemQualityColor`. Blizzard's `SetItemByID` silently sets an empty tooltip when given an id that doesn't match an item — but downstream addons that hook `SetItemByID` (e.g. LoonBestInSlot's tooltip-update path) then crash trying to load the empty item, surfacing as the storm of `table index is nil` errors in BugSack. Fix has three parts:

   1. **Add a real `itemId` field to the runtime recipe DB.** [tools/build_authoritative_data.py](tools/build_authoritative_data.py) was already capturing `items` (list of recipe-scroll item ids that teach the spell, via `ItemEffect`) but stripping the field from `emit_recipe_file`. Now keep the first id as `entry.itemId` (or omit when the recipe has no scroll — trainer-taught entries like "Brown Linen Vest" spell 2385 are correctly nil). Re-ran Phase A; verified e.g. Red Linen Robe (spell 2389) → itemId 2598 (Pattern: Red Linen Robe).

   2. **Route every item-id API call through `entry.itemId` with a spell-id fallback.** [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) `FillList`, `OnEnter`, `OnMouseDown`, the AH-scan `getItems` collector, and the search filter all updated. When `itemId` is nil (trainer-only recipe with no scroll), fall back to `GetSpellInfo` for the row name, `GetSpellTexture` for the icon, `GameTooltip:SetSpellByID` for the hover tooltip, and `GetSpellLink` for the shift-click chat link. Bank + AH buttons hide when itemId is nil (no scroll to bank or auction).

   3. **Guard the row tooltip handler against any nil id.** `OnEnter` now early-returns unless `f._itemId or f._spellId` is non-nil. The previous guard checked only `f._itemId`, which never triggered the early-return for trainer-only rows because we were also storing the spell id IN `f._itemId` (the bug).

   Knock-on benefit: search filter now finds recipes by spell name too, so trainer-taught recipes are searchable by their actual name instead of only by their (non-existent) scroll item name. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua), [tools/build_authoritative_data.py](tools/build_authoritative_data.py), `Data/Recipes/*.lua` (re-emitted with `itemId` field).

---

## [v0.5.0] (2026-05-23) - Authoritative recipe + source data from Blizzard DBCs + emulator world DBs

### Bug Fixes

- **Recipes the player already knows showing up as "Missing" on TBC / Anniversary / MoP (a class of bugs that v0.4.6 / v0.4.7 only partially addressed)** — root cause was a keyspace mismatch between `recipeDB` and `gdb.recipes`. `Scanner:ExtractTradeSkillId` ([Scanner.lua:869](Scanner.lua#L869)) returns the SPELL id for Enchanting (its recipe links carry `enchant:SPELLID`) but the CRAFTED ITEM id for every other profession (Tailoring / BS / LW / Cooking / etc. recipe links carry `item:ITEMID` for the produced item). The scanner stores each row keyed by what that returns, so `gdb.recipes[197][2589] = {...spellId=2385...}` for "Brown Linen Vest". Our `recipeDB[197][2385]` (keyed by recipe spell id) then did a direct `bucket.recipes[profId][2385]` lookup in `knownByChar` — which missed every time because the bucket key is 2589, not 2385. The previous `knownByChar` walked every guild bucket (v0.4.7's cross-bucket fix) but the key was wrong in every bucket. Fix: build a `knownSpells` set once per `BuildMissingList` call that indexes BOTH the table key (Enchanting hit) AND the stored `rd.spellId` field (every other profession's hit). O(N) one-time build, O(1) lookup, works for all professions. The v0.4.7 fix is preserved on top — the new index iterates every bucket too. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

### UX Changes

- **Missing Recipes tab now surfaces recipes even when we don't have a known source for them** — previously the tab filtered out any recipe without a `sourceDB` entry on the assumption that the recipe wasn't actually obtainable. With v0.5.0's authoritative `recipeDB` (sourced from Blizzard's DBC), that assumption is wrong: we KNOW the recipe exists in the game even when no emulator we read from catalogs the NPC. Recipes without source data now display with an "Unknown" source tag (`L["MissingSrcUnknown"]`) instead of being hidden, so the user still sees "I'm missing this" and can look it up externally. This is the main lever closing the visibility gap for MoP-introduced recipes (since we don't have a MoP emulator source yet). The "Include trainer-only" toggle still hides trainer-only entries when off — that's an unchanged UX choice tied to the tab's AH-hunting use case. Locations: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua), [Locale/enUS.lua](Locale/enUS.lua).

### New Features

- **Recipe database rebuilt from authoritative sources — 6,014 recipes (up from ~2,479 in the previous PM/PS-derived ports) across TBC / Wrath / Cataclysm / Mists of Pandaria** — the static `recipeDB` was Vanilla-only inherited from a PersonalShopper port in v0.3.0; intermediate v0.4.x patches considered porting from the ProfessionMaster addon's crowd-sourced data but on per-profession audit PM was missing 44% of the recipe universe (e.g. Cata Tailoring: 540 recipes in Blizzard's DBC vs 292 in PM, +248 missed; MoP Leatherworking: 952 vs 306, +646 missed). v0.5.0 replaces the PM path entirely with a two-phase Python pipeline (dev-only, not packaged) that pulls authoritative data directly from Blizzard:

   1. **Phase A — Recipe metadata** from [wago.tools](https://wago.tools)' API, which exposes Blizzard's actual client-shipped DB2 tables for every Classic build. We hit one build per expansion (Vanilla 1.15.8, TBC 2.5.5, Wrath 3.4.5, Cata 4.4.2, MoP 5.5.3) and join `SkillLineAbility` → `SpellName` → `SpellReagents` → `ItemEffect` → `ItemSparse` for each profession's skill line. Output: recipe name, difficulty thresholds (orange / yellow / green / grey), required skill, reagent list (item id → count), and the item that teaches the spell (recipe scroll). Union-merged across all 5 expansions, latest-wins on rebalanced difficulty.
   2. **Phase B — Source data** from emulator world DBs. Trainer NPCs from AzerothCore WotLK (`trainer_spell` × `creature_default_trainer`) and TrinityCore Cata Classic TDB (`trainer_spell` × `creature_trainer`). Vendor NPCs from each emulator's `npc_vendor`. Drop NPCs from `creature_loot_template` with `reference_loot_template` chain expansion. Game-object drops (nodes / chests) from `gameobject_loot_template` with the same chain expansion. The TrinityCore Cata TDB 7z is downloaded once (~60 MB) and stream-filtered to extract only the 8 tables we need, cached at `tools/emulator_data/trinity_cata_*.sql`. Same approach for AzerothCore via raw GitHub SQL downloads. Recipe item ids from Phase A drive the reverse lookup that converts item-keyed source rows into spell-keyed source entries.

   Total: **3,696 recipes** now ship with at least one source entry (61.5% of the 6,014 recipe universe). Per-profession sourced count / total: Blacksmithing 570/934, Tailoring 462/732, Leatherworking 569/1063, Jewelcrafting 661/995, Enchanting 346/454, Inscription 276/653, Engineering 314/445, Alchemy 248/375, Cooking 200/258, First Aid 21/34, Mining 28/57, Fishing 1/14. Per source kind: 1,780 trainer entries, 1,197 vendor, 796 drop (creature + game-object), 355 container (clams / lockboxes / Crafty Quest Reward Boxes), 74 quest. The remaining ~2,300 recipes lacking sources are MoP-only (no maintained MoP emulator yet; deferred to v0.5.1), have specialization gates we don't yet parse, or sit in emulator-uncatalogued world-drop tables. Data files ship at ~8 MB total (1.4 MB largest, Blacksmithing sources) — Blizzard-authoritative comes with size weight.

   New TOC entries: `Data/Recipes/Inscription.lua`, `Data/Recipes/Jewelcrafting.lua`, and matching `Data/Sources/` files. Wired into TBC (Jewelcrafting only), Wrath / Cata / MoP (both). Vanilla TOC unchanged — neither profession existed pre-TBC. New dev tools: [tools/wago_probe.py](tools/wago_probe.py), [tools/build_authoritative_data.py](tools/build_authoritative_data.py), [tools/build_authoritative_sources.py](tools/build_authoritative_sources.py); existing [tools/extract_emulator_trainers.py](tools/extract_emulator_trainers.py) extended to cover 7 new TDB tables (vendor, loot, container, reference, quest, creature, item_loot) AND a rewritten SQL row parser that's now string-quote-aware — the original regex-based tuple splitter bailed on the first `(` or `)` inside a quoted column (which `quest_template` is full of: descriptions like `$N (level X)`), parsing only 248 of AC Wrath's 9,464 quest rows; the new state-machine walker handles every row cleanly. Locations: [Data/Recipes/](Data/Recipes/), [Data/Sources/](Data/Sources/), [tools/](tools/), all 4 expansion `TOGProfessionMaster_*.toc` files.

### Known Gaps

- **MoP-specific trainer / vendor / drop data is absent** — TrinityCore dropped active MoP support after TrinityCore 5.4.8, so we'd need to locate a maintained MoP emulator fork (PandaCore or similar) to extract its world DB. MoP recipes are present in the recipe DB (so they appear in Browser and Cooldowns), but they won't surface in the Missing Recipes tab without a source entry. This is the single biggest contributor to the remaining 38.5% source-gap and the v0.5.1 priority.
- **Specialization-locked recipes** — `data.specialization` filtering in `BuildMissingList` works against a field we don't yet populate, so specialization gates are effectively off (a non-Transmute Master Alchemist still sees Master Transmute recipes as "missing"). Cosmetic, not functional.
- **Some "world drop" recipes still uncatalogued** — Blizzard puts a chunk of recipe scrolls in generic world-drop loot tables that emulators reference but don't always populate at the leaf level. A future pass on `reference_loot_template` chain depth may close some of this gap.

---

## [v0.4.7] (2026-05-21) - Gear + help-i icons bleeding into other AceGUI addons

### Bug Fixes

- **Help "i" icon and Settings gear icon bleeding from TOGPM into other AceGUI-based addons (TOGBankClassic, PersonalShopper, Grouper, etc.)** — both icons are raw `CreateFrame`s parented to the MainWindow's AceGUI Frame at [GUI/MainWindow.lua:214](GUI/MainWindow.lua#L214) and [GUI/MainWindow.lua:313](GUI/MainWindow.lua#L313). The `OnClose` callback at [GUI/MainWindow.lua:192](GUI/MainWindow.lua#L192) correctly called `addon.GUI.DetachPool` on both icons before `AceGUI:Release`, BUT `OnClose` only fires when the user clicks the X button. Any other exit path — the ESC key (line 119), the `/togpm` toggle slash command, or any programmatic `MainWindow:Close()` — routed through `MainWindow:Close` at line 477 which called `AceGUI:Release(self.frame)` directly without detaching. AceGUI then recycled the frame (with our icons still parented) into the next `AceGUI:Create("Frame")` caller. Fix: extracted the detach + release logic into a shared `MainWindow:_ReleaseFrame(widget)` helper that both the `OnClose` callback and `Close()` now route through, so the icons are `Hide()` + `SetParent(UIParent)` + `ClearAllPoints` regardless of which close path the user takes. The DetachPool helper itself was correct (no change to [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua)) — the bug was that one of the two close paths skipped it entirely. Location: [GUI/MainWindow.lua](GUI/MainWindow.lua).

---

## [v0.4.6] (2026-05-21) - MoP cross-bucket known-recipes fix + packaging cleanup

### Bug Fixes

- **Recipes the user already knows showing up in the "Missing" list on MoP** — `BuildMissingList` pinned its known-recipes lookup to a single guild bucket via `addon:FindBucketForChar(charKey, "skills")`, but a character's recipes can live in a different bucket than where their skills happened to be cached (e.g., skills in the synthetic `NoGuildBucketKey` from a brief no-guild moment while the latest scan landed in the current guild's bucket; or stale skill data in an old guild bucket while current scans are elsewhere). Pinning to one bucket caused recipes the player actually has to show as "missing". Fix: rewrite `knownByChar` to walk EVERY bucket in `addon.guildDb.global.guilds` and return true the moment ANY bucket has this charKey as a crafter for this recipe. Same correctness logic the Cooldowns/Browser tabs already use in their "My Characters" views. `skillMax` lookup also rewritten to walk all buckets and take the max. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

### Improvements

- **`.pkgmeta` cleanup** — added `.claude/`, `CLAUDE.md`, `.markdownlint.json`, `.markdownlintignore`, and `tools/` to the package-ignore list so dev tooling and AI-assist guidance files don't ship in the CurseForge package. Removed a redundant `*.bat` entry (already covered by `**/*.bat`).

---

## [v0.4.5] (2026-05-20) - Modern Auction House API support (Cata / MoP) + TBC tooltip fix

### Bug Fixes

- **Crafter line missing from item tooltips on TBC Anniversary** — the tooltip-hook setup had two paths, a modern `TooltipDataProcessor.AddTooltipPostCall` path (Cata / MoP / Retail) and a legacy `OnTooltipSetItem` script path (pre-modern-engine Classic). On TBC Anniversary, the modern API doesn't behave the same way and the legacy script doesn't fire on the modern client engine, so neither path triggered. Result: hovering an item showed no `[TOGPM] crafters: ...` line. Fix: added a third universal fallback that uses `hooksecurefunc(GameTooltip, "Show", ...)` plus `GetItem()` — fires after the tooltip is fully populated, works on every Classic and Retail client. Also tightened the de-duplication: the previous check (`if tooltip._togpmAppended then return end`) was buggy because on the modern client engine, `OnTooltipCleared` may not fire between tooltips, leaving the flag set from a previous item and silently swallowing every subsequent hover. The check is now `if tooltip._togpmAppended == itemID then return end` — bails only when THIS item was already appended to THIS tooltip frame. Added `/togpm debug` instrumentation showing which tooltip path was wired up at `PLAYER_LOGIN`. Location: [Tooltip.lua](Tooltip.lua).

- **Auction House integration broken on Cata Classic and MoP Classic** — our `Modules/AHScanner.lua` used only the legacy `AuctionFrame` + `QueryAuctionItems` API. Cata Classic and MoP Classic (and Retail) use the modern `C_AuctionHouse` API with `AuctionHouseFrame`, so all the `[AH]` buttons, "Scan AH" controls, and price lookups silently no-op'd on those clients. Vanilla, TBC Classic, and Wrath Classic still use the legacy path and were unaffected. Fix: feature-detect at file-load (`AH._isModernAH = C_AuctionHouse and C_AuctionHouse.SendSearchQuery ~= nil and C_AuctionHouse.MakeItemKey ~= nil`) and branch every dispatch path. `AH.IsOpen()` checks `AuctionHouseFrame:IsShown()` on modern; `AH.SearchFor(itemName)` uses `AuctionHouseFrame.SearchBar` instead of `BrowseName` + `AuctionFrameBrowse_Search`; the scan loop uses `C_AuctionHouse.SendSearchQuery(MakeItemKey(itemId), {}, false)` instead of `QueryAuctionItems`; result collection branches between `ITEM_SEARCH_RESULTS_UPDATED` (unique items) and `COMMODITY_SEARCH_RESULTS_UPDATED` (commodities — most reagents). New `AH._completeCurrentItem(listings)` helper holds the post-scan dispatch logic so both API paths converge on the same continuation. Modern AH's built-in server throttling makes the legacy `CanSendAuctionQuery()` gate irrelevant on that path, but the version-aware `_scanDelay` + Settings override carries over so users on either API can tune scan pacing. Safety timer (delay + 5s) advances the scan if no result event fires, protecting against item-cache misses on modern. Location: [Modules/AHScanner.lua](Modules/AHScanner.lua).

---

## [v0.4.4] (2026-05-19) - Cross-profession sync gap + AH scan stall + Poisons removed

### Bug Fixes

- **Recipes for professions the local character doesn't have were never received from guildmates who do** — the DeltaSync OFFER protocol is broadcaster-driven: a peer only offers data for keys that appear in the broadcaster's hash list. A player who has Enchanting / Tailoring locally syncs that data fine (mismatched hashes → offer → fetch), but never receives Engineering / BS / LW recipes from guildmates who have them, because the broadcaster has no `recipemeta:202` / `crafters:202` entry to advertise. Confirmed by /togpm status on a TBC Anniv user showing 7 profession buckets locally and `catchUpCycles=5` (max retries exhausted) with zero sync events for profIds 164 / 165 / 202 across an entire debug log. Fix: new `HashManager:PadMissingProfessionPlaceholders(DS, map)` injects a placeholder hash entry (the stable hash of an empty table) for every available crafting profession the local player has no content for. Peers see the placeholder mismatch their real hash, offer, we accept, we merge — and on the next broadcast the real computed hash naturally replaces the placeholder. Placeholders live only in the broadcast map, not in `gdb.hashes`, so they don't conflate "I want this" with "I have this." Wired into both broadcast sites (`getMyHashes` in `InitDeltaSync` and `Scanner:BroadcastHashes`). Location: [Modules/HashManager.lua](Modules/HashManager.lua), [Scanner.lua](Scanner.lua).

- **AH scan stalled after the first item on TBC / Wrath / Cata / MoP (Classic Era was unaffected)** — debug logs from a TBC Anniversary user showed query 1 completing instantly, query 2 firing, then no `AUCTION_ITEM_LIST_UPDATE` ever arriving for it. The 1.5s scan delay from v0.4.3 was tuned to Classic Era's looser server throttle; TBC and later servers enforce a stricter window, and the second query was being silently dropped by the rate limiter without firing a response event, stalling the scan. Three-part fix: (1) the scan delay is now version-aware — defaults to 1.5s on Classic Era / Anniversary (where it always worked) and 3.0s on TBC / Wrath / Cata / MoP (matches what other Classic AH-scan addons use as a safe default). (2) Every `QueryAuctionItems` call is gated on `CanSendAuctionQuery()` returning true — when the API says throttled we put the item back at the front of the queue and retry in 0.5s slices until it agrees. This handles the case where the default delay still isn't enough for a particular server's current throttle state. (3) New Settings entry "AH scan delay (seconds)" lets users override the version default in the range 0.5–10s — empty / 0 / "off" uses the version-appropriate default. Lets each guild dial in the right value for their server. Location: [Modules/AHScanner.lua](Modules/AHScanner.lua), [GUI/Settings.lua](GUI/Settings.lua), [TOGProfessionMaster.lua](TOGProfessionMaster.lua), [Locale/enUS.lua](Locale/enUS.lua).

### Improvements

- **Poisons profession removed entirely** — Poisons (skill 40) was Rogue-only and became automatic-from-trainer in Wrath 3.1, so the data was dead weight on Vanilla / TBC and irrelevant on Wrath / Cata / MoP. Removed from `addon.PROF_NAMES`, `addon.PROF_AVAILABILITY`, and `addon.CRAFTING_PROFS`; deleted `Data/Recipes/Poisons.lua` and `Data/Sources/Poisons.lua`; dropped the two Poisons load lines from all five TOC files (vanilla, `_TBC`, `_Wrath`, `_Cata`, `_Mists`); updated docstring references in Browser and Missing Recipes tabs. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua), all TOC files.

---

## [v0.4.3] (2026-05-19) - Profession Browser "My Characters" filter walks all buckets + shared bucket-walk helpers

### Bug Fixes

- **"My Characters" filter on the Profession Browser tab still ignored alts outside the current guild after v0.4.2** — v0.4.2 fixed the same bug on the Cooldowns and Missing Recipes tabs but didn't carry the pattern over to the Browser. `BuildRecipeList` was still reading `gdb.recipes` from the current guild bucket only, so a recipe that an alt in Guild B (or in no guild) could craft never appeared in Main-in-Guild-A's "mine" view. No data migration is needed — the existing scans are already keyed correctly per bucket. Fix: new `CollectRecipesForView(viewMode)` helper that, in `"mine"` mode, walks every bucket in `addon.guildDb.global.guilds` and unions the per-(profId, recipeId) crafter sets across buckets. First bucket's metadata wins on duplicate recipe rows; crafters from every bucket are unioned. In `"guild"` mode and any other view mode the helper returns the current bucket's recipes table unchanged, so guild-view behavior is identical to v0.4.2. Local read only — no sync-protocol implications. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua).

### Improvements

- **Shared cross-bucket walk primitives in `addon` namespace** — v0.4.2 introduced three near-identical bucket-walking helpers (`CollectCooldownsByChar` in CooldownsTab, `FindCharBucket` in MissingRecipesTab, plus an inline walk in the transmute popup) and v0.4.3 was about to add a fourth (`CollectRecipesForView` in BrowserTab). Promoted the common pattern to two reusable primitives in [TOGProfessionMaster.lua](TOGProfessionMaster.lua): `addon:ForEachGuildBucket(callback)` iterates every bucket in `addon.guildDb.global.guilds`, and `addon:FindBucketForChar(charKey, field)` returns the first bucket whose `field` sub-table contains an entry for charKey (works for any per-character sub-table — `"skills"`, `"cooldowns"`, `"specializations"`, etc.). All four call sites refactored to use them: the Browser's `CollectRecipesForView`, the Cooldowns tab's `CollectCooldownsByChar` and transmute-popup lookup, and the Missing Recipes tab's `GetCharactersWithProfessions` / `GetProfessionsForCharacter` / `BuildMissingList`. Future tabs that need the same access pattern can hit the helpers directly instead of reinventing the iteration. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua), [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

---

## [v0.4.2] (2026-05-18) - Dynamic broadcast debounce + "My Characters" filter works for cross-guild and guildless alts

### Bug Fixes

- **"My Characters" filter on Cooldowns and Missing Recipes tabs only showed alts that were in the same guild as the currently-logged-in character** — the whole point of the filter was account-wide visibility, but both tabs only read from `addon:GetGuildDb()` (the *current* guild's bucket). An alt in a different guild had their cooldowns/skills stored in *that* guild's bucket, invisible here. An alt with no guild scanned nothing at all because the scanner early-returned on `if not addon:GetGuildKey() then return end`. Fix has three parts: (1) `addon:GetGuildDb()` now falls back to a synthetic `addon.NoGuildBucketKey = "__noguild"` bucket when the player has no guild, so guildless scans always have somewhere to write. (2) Every broadcast helper (`BroadcastHashes`, `BroadcastLeafToGuild`, `BroadcastSubhashesToGuild`) now gates explicitly on `addon:GetGuildKey()` returning a real (non-nil) value as belt-and-suspenders protection — the synthetic bucket's contents never reach the wire. (3) The Cooldowns tab in `"mine"` view walks every bucket in `addon.guildDb.global.guilds` and merges rows for own characters (latest `expiresAt` wins on duplicates from stale buckets); the transmute-group popup uses the same bucket walk. The Missing Recipes tab gets a `FindCharBucket(charKey)` helper that does the same walk so `GetCharactersWithProfessions`, `GetProfessionsForCharacter`, and `BuildMissingList` all surface cross-guild and guildless alts. Sync protocol is unchanged: only real-guild data ever crosses the wire. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua), [Scanner.lua](Scanner.lua), [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

### Improvements

- **Broadcast debounce now scales with the number of addon users in the guild** — the static 30s floor on `Scanner:BroadcastHashes` was sized for busy guilds, but it suppressed legitimate post-scan recipe broadcasts in any guild small enough that the 10-min periodic catch-up tick couldn't reliably reach an online peer (the bug v0.4.1 worked around with a MoP-only static 3s value). Replaces the MoP gate with a VersionCheck-1.0-driven recount: at `InitDeltaSync` and at the top of every 10-min tick, fires `VC:FireBatch()` and 21 seconds later (after the VC10_REQ broadcast + 8s jitter window + 12s collect period have all settled) sets `Scanner._broadcastSeconds = max(3, min(30, addonUsersOnline))`. Linear scale: a 2-person test guild gets a 3s floor so recipe hashes propagate within seconds; a 30+ active-addon-user guild keeps the original 30s ceiling to protect the GUILD channel from saturation. The new count from each tick's batch applies to the next 10-min cycle; the current cycle uses whatever the previous recount produced (steady state converges in one tick). Falls back to the 30s default until the first recount lands, and degrades to the default if VersionCheck-1.0 isn't loaded. Helper: `Scanner:ScheduleAddonUserRecount`. Location: [Scanner.lua](Scanner.lua).

---

## [v0.4.1] (2026-05-18) - MoP profession availability + MoP guild sync fixes

### Bug Fixes

- **Jewelcrafting and Inscription missing from profession dropdowns on MoP** — `addon.PROF_AVAILABILITY[755]` and `[773]` (the JC / Inscription availability predicates) referenced `addon.isMists`, but [Compat.lua](Compat.lua) only defines `addon.isMoP`. On a MoP client `isCata` is false and `isMists` is nil, so `IsProfessionAvailable(755 / 773)` returned false and every dropdown that filters via that helper dropped both professions. Fix: rename both references to `addon.isMoP` so the predicate matches the flag actually set at load time. Other professions were unaffected (they have no `PROF_AVAILABILITY` entry and default to always-available). Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua).

- **Recipe sync between MoP peers silently blocked by broadcast debounce** — `Scanner._broadcastSeconds = 30` puts a 30s floor on `Scanner:BroadcastHashes`, intended as a guard against bursty rapid-fire `ScheduleBroadcast` calls. On TBC/Classic/Cata with larger guilds, the 10-min periodic catch-up tick at [Scanner.lua:405-409](Scanner.lua#L405-L409) reliably lands while some peer is online, so recipe hashes eventually escape. On MoP Classic with smaller guilds, peers rarely overlap during the 10-min window, and the post-scan broadcast (which is what carries newly-invalidated `recipemeta:<profId>` / `crafters:<profId>` hashes) gets suppressed for the entire 30s wall after every successful broadcast. Result: per-character cooldown sync works (those leaves are keyed by `charKey`, so each broadcaster's first login hash list carries them cleanly), but guild-wide recipe leaves never propagate between MoP peers — both sides only ever see their own scans. The v0.2.0 protocol's offer/handshake dance requires the requesting side's hash list to reach the provider so the provider can WHISPER an OFFER back; with broadcasts suppressed, the dance never starts. Fix: gate the debounce on `addon.isMoP` — 3s on MoP (enough to coalesce TRADE_SKILL_SHOW + TRADE_SKILL_UPDATE pairs beyond the 0.5s `ScheduleBroadcast` coalescer), 30s elsewhere. The `count == 0` differential check at [Scanner.lua:1287-1290](Scanner.lua#L1287-L1290) already provides content-based throttling, so a 3s floor is purely a burst guard. Location: [Scanner.lua](Scanner.lua).

---

## [v0.4.0] (2026-05-18) - Cooldown-ready alerts + Cooldowns view filter + settings gear + scroll-pool / tab-pool fixes

### New Features

- **Per-row "!" cooldown-ready alarm on the Cooldowns tab** — same "!" toggle pattern as the Profession Browser's shopping-list alert, but only renders on your own characters (gated on `addon:IsMyCharacter(row.charKey)`). Cyan when armed, grey when off. When the cooldown becomes ready, the alarm prints a chat line and plays `SOUNDKIT.ALARMCLOCKWARNING_3` (5274) — deliberately distinct from the existing gold-coloured crafter-online alert + `PlaySound(878)` so the two are immediately distinguishable in the heat of guild chat. Toggling "!" on a cooldown that is already ready fires immediately so the user gets a confirmation ping. New engine module: [Modules/CooldownAlerts.lua](Modules/CooldownAlerts.lua), 30-second polling tick driven by `Ace:ScheduleRepeatingTimer`; armed-set persisted in `Ace.db.char.cooldownAlerts` keyed by `charKey:spell:<id>` / `charKey:transmute` / `charKey:group:<groupKey>` with metadata captured at toggle time. Login-time pre-stamp avoids the burst of pings on UI reload. Location: [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [Modules/CooldownAlerts.lua](Modules/CooldownAlerts.lua), [Locale/enUS.lua](Locale/enUS.lua), [TOGProfessionMaster.lua](TOGProfessionMaster.lua).

- **Recurring cooldown-ready reminders** — new setting "Cooldown ready reminder" (free-text minutes, 0/empty/`off` disables, validated 1–1440 range with friendly error). When set, every armed cooldown re-fires the alarm every N minutes while the cooldown stays ready, anchored to the first-fire wall-clock time so the cadence stays regular even if the first ping was delayed (login, instance exit, etc.). Crafting clears the dedup clock so the next ready transition fires a fresh first alert. Implemented by replacing the dedup boolean with a `_lastFiredAt[key]` timestamp in `CooldownAlerts:Check` — same value gates both the initial fire and the recurring re-fire window. Location: [Modules/CooldownAlerts.lua](Modules/CooldownAlerts.lua), [GUI/Settings.lua](GUI/Settings.lua).

- **"Mute alerts in instances" setting** — defaults ON. When the user is inside any `IsInInstance()` instance (raid / dungeon / battleground / arena / scenario) the alarm stays silent. Pending alerts fire the moment the user steps out — `Check` doesn't set `_lastFiredAt[key]` while suppressed, so the next un-suppressed tick treats it as fresh. Capital cities and sanctuaries are deliberately NOT suppressed: the user still gets pinged while AFK in Stormwind. Location: [Modules/CooldownAlerts.lua](Modules/CooldownAlerts.lua), [GUI/Settings.lua](GUI/Settings.lua).

- **Guild / My Characters dropdown on the Cooldowns tab** — mirrors the Browser tab's view-mode dropdown so the two tabs behave the same way when the user wants to focus on their own cooldowns. Sits in the toolbar after the Profession / Cooldown filter dropdowns. Filter applied in `FillRows` after the profession+cooldown filter pass so both compose naturally; the same view filter also gates Scan AH's `getItems` so the scan only walks reagents the user can actually see in the list. State session-only (`CooldownsTab._viewMode`), matching the existing profession/cooldown filter pattern. Location: [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua).

- **Settings gear icon on the main window** — between the help "i" icon and the AceGUI Close button. 20×20 Button with `Interface\Icons\Trade_Engineering` texture + ButtonHilight-Square highlight, anchored to helpIcon's BOTTOMRIGHT + (3, 2) for vertical centring against the 24-tall help icon. Click opens the AceConfig settings panel via `addon:OpenSettings()` — same target as `/togpm settings` and Shift+left-click on the minimap button. Wraps the open call in a `TOGPMEscProxy` save-and-restore so the Blizzard Settings panel's `CloseSpecialWindows()` doesn't slam the main window shut when the panel opens. Bottom strip layout: `[status text...(-183)] -6- [help 24] -3- [gear 20] -3- [Close 100 (-27)]`; statusbg's right edge moved from -163 to -183 to make room. Detached in `OnClose` via `addon.GUI.DetachPool` so it doesn't bleed into the next addon that acquires the recycled AceGUI Frame. Location: [GUI/MainWindow.lua](GUI/MainWindow.lua).

### Bug Fixes

- **Cooldowns tab showed "Veil of Shadow" instead of "Salt Shaker"** — the Salt Shaker item-based cooldown is stored under its item ID `15846`, but spell ID `15846` is a generic NPC ability named "Veil of Shadow." `BuildRows` resolved `cdName` via `data.cooldowns[spellId] or GetSpellInfo(spellId) or GetItemInfo(spellId) or tostring(spellId)`, and `GetSpellInfo(15846)` won the lookup chain before `GetItemInfo(15846)` could be tried. Fix: special-case `spellId == data.saltShakerItem` to go straight to `GetItemInfo`. Location: [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua).

- **Open profession dropdown closed on every guild sync (3-second cadence in active guilds)** — `GUILD_DATA_UPDATED` → `MainWindow:QueueRefresh` → `tabs:ReleaseChildren()` → AceGUI released the toolbar's Dropdown widget mid-interaction, which closes its pullout. Fix: new helper `addon.GUI.IsAnyDropdownPulloutOpen()` walks AceGUI's global pullout pool (`_G["AceGUI30Pullout"..N]:IsShown()`) and `MainWindow:Refresh` defers the redraw by 250ms when one is open, re-queuing itself until the user dismisses the pullout. Same defense protects Cooldowns / Browser / Missing dropdowns for free. Location: [GUI/MainWindow.lua](GUI/MainWindow.lua), [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua).

- **Cooldowns tab scrollbar disappeared after switching from Browser** — Browser's virtual-scroll trick (`scroll.LayoutFinished = function() end` to prevent AceGUI from overwriting its manually-set `content:SetHeight(#recipes * ROW_HEIGHT)`) installs the override on the widget INSTANCE. AceGUI's `ScrollFrame` stores methods as instance fields (`Constructor` copies the `methods` table directly onto each widget), so the override survives `AceGUI:Release` and follows the recycled widget into whichever tab acquires it next. When Cooldowns received the polluted scroll, its AceGUI children laid out fine but the no-op `LayoutFinished` prevented `content.height` from being set, `FixScroll` saw viewheight==0, hid the scrollbar. Fix: `PersistentScroll.Acquire` (the new shared helper) captures the original `LayoutFinished` from a freshly-pulled scroll once per session and restores it on every acquire — Browser's no-op override is wiped before Cooldowns / Missing see the widget. Location: [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua).

- **Cooldowns tab scrollbar ALSO disappeared after Missing → Cooldowns** — different root cause, same symptom. Missing installs `container.LayoutFinished = AnchorAll` on the **TabGroup container** to drive its custom section + scroll-frame anchoring. The TabGroup widget stays alive across tab switches (only its children get released), so Missing's `AnchorAll` closure persisted on it and fired during Cooldowns' subsequent layout passes. The closure referenced Missing's stale `self._scroll.frame` / `self._headerFrame` — and because the AceGUI ScrollFrame pool recycled Missing's released scroll widget into Cooldowns, `AnchorAll` re-anchored Cooldowns' (same widget instance) scroll frame to Missing's hidden header / section frames, collapsing the viewport to ~0 px → no scrollbar. Fix: `MainWindow:DrawTab` clears `container.LayoutFinished = nil` before every tab Draw, wiping the previous tab's override. Missing / Browser still re-set their own anchoring overrides as part of their own Draw. (Earlier attempt to restore the class default failed because TabGroup's class `LayoutFinished` shrinks `content` during intermediate `AddChild` passes via `OnHeightSet`, which collapsed Missing's section to 0 px and made the rows vanish — see the next entry.) Location: [GUI/MainWindow.lua](GUI/MainWindow.lua).

- **Missing tab rows disappeared after the scroll-pool fix above** — Missing had silently been free-riding on Browser's `scroll.LayoutFinished = function() end` pollution. AceGUI's `FixScroll` calls `self:DoLayout()` on every scrollbar visibility transition ([AceGUIContainer-ScrollFrame.lua:108/118](Ace3/AceGUI-3.0/widgets/AceGUIContainer-ScrollFrame.lua)), and `DoLayout` runs the scroll's "List" layout — which calls `scroll.LayoutFinished(_, _, 0)` because Missing's scroll has no AceGUI children (raw frame pool inside `scroll.content`). The class default `content:SetHeight(0 or 20)` was clobbering Missing's manually-set `scroll.content:SetHeight(#list * ROW_HEIGHT)` whenever the scrollbar toggled. Pre-fix this didn't manifest because Browser's pool pollution made Missing's scroll silently inherit the no-op `LayoutFinished` whenever the user had visited Browser first. After `PersistentScroll.Acquire` started restoring the class default on every acquire (correct for Cooldowns, which DOES have AceGUI children), Missing had to install its own no-op explicitly — matches Browser's virtual-scroll pattern. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

- **Missing tab scroll position resetting on every redraw** — same `_scrollStatus` persistence pattern that Cooldowns and Browser already use, applied to Missing via the new shared helper. Includes dropdown / filter / character changes — your scroll position now survives every redraw. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua) via [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua).

### Improvements

- **`addon.GUI.PersistentScroll` shared helper** — three primitives (`Acquire(tab, opts)`, `Restore(scroll, saved, afterFn?)`, `Reset(tab, scroll)`) replacing the previously-duplicated scroll-status plumbing in `BrowserTab`, `CooldownsTab`, and `MissingRecipesTab` (was ~25-40 lines per tab). `Acquire` captures the saved `scrollvalue` into a local BEFORE any synchronous `FixScroll` clobber, resets the status table to zero so `FixScroll`'s implicit writes are harmless, then re-attaches the persistent status; `Restore` does `SetScroll(saved)` + scrollbar visual nudge + optional `afterFn` callback for virtual-pool tabs that need to call `UpdateVirtualRows`; `Reset` is the explicit jump-to-top primitive for filter-change call sites. Also restores the captured class `LayoutFinished` on every acquire (see the Cooldowns scrollbar fix above). Location: [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua).

- **Locale label fixes for truncation** — "Suppress cooldown alerts in instances" (38 chars) → "Mute alerts in instances" (24 chars, matches neighbouring "Suppress alerts on login"). "Cooldown ready reminder (minutes)" (33 chars) → "Cooldown ready reminder" (23 chars), with units moved into the description so the tooltip carries the "1–1440 minutes (24 hours)" detail. Dropped the now-redundant `SettingsCooldownReminderUsage` line so the AceConfigDialog tooltip consolidates onto a single description line. Location: [Locale/enUS.lua](Locale/enUS.lua), [GUI/Settings.lua](GUI/Settings.lua).

- **Gear-icon tooltip arrow swapped to ASCII** — `→` (`\226\134\146`, U+2192) doesn't render in the tooltip font on Classic Era. Replaced with `>` like FastGuildInvite uses, wrapped in `|cffffd700...|r` for visual hierarchy. Location: [GUI/MainWindow.lua](GUI/MainWindow.lua).

---

## [v0.3.5] (2026-05-17) - Browser tab scroll position persists across guild syncs

### Bug Fixes

- **Profession Browser recipe list snapped back to the top every few seconds while scrolling** — in any active guild, peers broadcast sync deltas every few seconds; each `SYNC_RECV` fires `GUILD_DATA_UPDATED`, which `MainWindow:QueueRefresh` debounces into a `MainWindow:Refresh` call that does `tabs:ReleaseChildren()` and re-runs `BrowserTab:Draw()`. The freshly-acquired AceGUI `ScrollFrame` widget always starts at scroll value 0 (its `OnAcquire` does `SetScroll(0)`), so the user got yanked back to the top mid-scroll on every sync. `CooldownsTab` solved this in an earlier release with a persistent `_scrollStatus` table re-attached via `SetStatusTable` on each Draw ([GUI/CooldownsTab.lua:991](GUI/CooldownsTab.lua)), but `BrowserTab` never got the same treatment. Fix applies the same persistent-status pattern, with one extra wrinkle: `BrowserTab:FillList` calls `scroll:FixScroll()` synchronously, and `FixScroll` calls `scrollbar:SetValue(0)` on the recycled widget — if the scrollbar's residual value from a previous use was non-zero, that fires the default `OnValueChanged` → `SetScroll(0)` → writes `scrollvalue=0` into our status table, destroying the saved position before the restore code can read it. So the saved scroll value is now captured into a local at the top of `BrowserTab:Draw()` BEFORE the scroll widget is created (and before any `FixScroll` clobber can happen), then restored via `SetScroll(saved)` + `UpdateVirtualRows()` after `FillList` completes and content height is set. `RefreshList` (profession dropdown + search-box changes) explicitly resets to scroll position 0 — a filter change should always show the top of the new result set, not whatever offset the previous list was scrolled to. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua).

---

## [v0.3.4] (2026-05-05) - Help-icon widget bleed fix + DetachPool single-frame form + consolidated cleanup

### Bug Fixes

- **Help "i" info tooltip on the main window bleeding into other Ace3 addons** — the help icon next to the close button is a raw `CreateFrame("Frame", nil, f.frame)` parented to the AceGUI Frame's underlying frame. The `OnClose` callback released the AceGUI Frame back to its widget pool but never detached our helpIcon, so the icon — texture, mouse handlers, and tooltip body that reads "Profession Browser / Cooldowns Tracker / Missing Recipes" — stayed parented to the recycled Frame. The next addon that called `AceGUI:Create("Frame")` (any Ace3 config window, BigWigs options, etc.) acquired our Frame from the pool with the "i" icon riding on it, visibly inside their UI and serving up TOGPM's tab-help tooltip on hover. Same class of bug as v0.3.3's shopping-list widget bleed, just on a different raw frame. Fix: stash `helpIcon` on `self._helpIcon` at creation and route through the shared `addon.GUI.DetachPool` helper inside the existing `OnClose` callback, before `AceGUI:Release(_widget)`. Location: [GUI/MainWindow.lua](GUI/MainWindow.lua).

- **`_detailOuter` (Browser tab's recipe detail panel) missing `ClearAllPoints` on cleanup** — the inline `OnRelease` block at the recipe-scroll widget did `:Hide()` and `:SetParent(UIParent)` on the detail panel, but not `:ClearAllPoints()`. Old anchors (`TOPRIGHT → headerBar BOTTOMRIGHT`, `BOTTOMRIGHT → container.content BOTTOMRIGHT`) lingered after the detach. If those anchor target frames were the AceGUI parents being recycled, the detail panel could carry a stale point reference into the next addon's frame layout. Now routed through `addon.GUI.DetachPool` which always does the full Hide + UIParent + ClearAllPoints triple. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua).

### Improvements

- **`addon.GUI.DetachPool` now accepts a single raw frame as well as an array** — the helper introduced in v0.3.3 only handled arrays of pooled frames (via `ipairs`). For one-off raw frames parented to AceGUI widgets — like the main window's help icon, the Browser tab's `_headerBar`, and the detail panel's `_detailOuter` — call sites had to inline the same Hide + UIParent + ClearAllPoints triple instead of using the helper. Extended `addon.GUI.DetachPool(poolOrFrame)` to detect a single frame by `type(poolOrFrame.Hide) == "function"` and apply the same cleanup. Result: every raw-frame cleanup site in the codebase now flows through one function. Location: [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua).

- **Consolidated four inline cleanup sites in BrowserTab to use the helper** — `BrowserTab:Draw()` had a defensive `_headerBar` cleanup at the top, the recipe-scroll's `OnRelease` had another `_headerBar` cleanup plus a `_detailOuter` cleanup, all written as 4-5 line `if frame then frame:Hide() ... end` blocks. Each replaced with a single `addon.GUI.DetachPool(self._<frame>)` call. The helper handles the nil check, the right cleanup operations, and matches the surrounding `BrowserTab:DestroyPool` / `BrowserTab:DetachShoppingListPool` / `MissingRecipesTab:DetachPool` / `MainWindow OnClose` call sites — five places in the addon, one helper. Future raw-frame parented to an AceGUI widget = one-line cleanup. Location: [GUI/BrowserTab.lua](GUI/BrowserTab.lua).

---

## [v0.3.3] (2026-05-04) - Shopping-list widget bleed fix + rank-book filter + addon.GUI.DetachPool helper

### Bug Fixes

- **Missing Recipes tab listed Expert / Artisan rank-up books even when the character's skillMax was already above the rank's cap** — Cooking, First Aid, and Fishing have rank-up book entries (`teaches = "Expert"` / `"Artisan"` / etc.) in our static recipe DB. The build pass had no way to filter them: `knownByChar(spellId)` and `knownByChar(data.teaches)` both miss because the rank books aren't in `gdb.recipes` and `data.teaches` is a string, not a spell ID. Result: a First Aid 300 character saw both "Expert First Aid" (raises max 150→225) and "Artisan First Aid" (raises max 225→300) listed as missing — even though the only way they got to 300 was by consuming both. Fix: new `RANK_CAPS` map (`"Expert" = 225`, `"Artisan" = 300`, `"Master" = 375`, etc. — exhaustive across all expansion ranks for future-proofing) plus a skip check in `BuildMissingList` that hides rank-book entries whose cap is at or below the character's `skillMax`. WoW has no API to detect "did the player use this consumable" so `skillMax` is the proxy: if it's at the cap, the book must have been used. Location: [GUI/MissingRecipesTab.lua:BuildMissingList](GUI/MissingRecipesTab.lua).

- **Shopping-list rows on the Profession Browser tab bleeding into other Ace3 addons** — the shopping-list section's `_slPool` and `_slReagentPool` are pooled raw `CreateFrame` rows parented to the AceGUI InlineGroup's content frame (line 533/534 in `FillShoppingListSection`). When the InlineGroup was released back to AceGUI's pool — on tab switch, window close, or empty-list redraw — our pool frames were never detached, so they stayed `SetParent`'d to the InlineGroup. AceGUI then recycled the InlineGroup into another addon's UI with our rows still attached, visibly bleeding into that addon. Fix: new `BrowserTab:DetachShoppingListPool()` method wired to the InlineGroup's `OnRelease` callback. Locations: [GUI/BrowserTab.lua](GUI/BrowserTab.lua), [CLAUDE.md](CLAUDE.md).

### Improvements

- **Consolidated pool-detach into one shared helper** — the same Hide + `SetParent(UIParent)` + `ClearAllPoints` loop was duplicated in three places (`BrowserTab:DestroyPool` for the recipe scroll, the new `BrowserTab:DetachShoppingListPool`, and `MissingRecipesTab:DetachPool`). Extracted to `addon.GUI.DetachPool(pool)` in [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua). All three call sites now route through the shared function so the next pool we add only requires a one-line OnRelease wiring instead of inventing the cleanup loop again. New CLAUDE.md rule documents the pattern: any tab that parents raw `CreateFrame` rows to an AceGUI widget's content frame MUST register `addon.GUI.DetachPool(pool)` on the parent widget's `OnRelease`. Location: [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua), [CLAUDE.md](CLAUDE.md).

---

## [v0.3.2] (2026-05-04) - Multi-version TOC sync (hotfix)

### Bug Fixes

- **Lua error on opening the Profession Browser on TBC / Wrath / Cata / MoP clients** (`attempt to index field 'GUI' (a nil value)` at [GUI/BrowserTab.lua:316](GUI/BrowserTab.lua)) — `TOGProfessionMaster_TBC.toc`, `_Wrath.toc`, `_Cata.toc`, and `_Mists.toc` had been frozen at the v0.2.7 file list and never picked up the v0.3.0 additions. Missing entries on every non-Vanilla TOC: 22 `Data/Recipes/*.lua` + `Data/Sources/*.lua` data files, `Modules/AHScanner.lua`, `GUI/SharedWidgets.lua`, and `GUI/MissingRecipesTab.lua`. Without `SharedWidgets.lua` loading, `addon.GUI` was never created, and BrowserTab's call to `addon.GUI.AttachTooltip(...)` blew up the tab. Synced all four non-Vanilla TOCs to match the Vanilla TOC's file list. Locations: [TOGProfessionMaster_TBC.toc](TOGProfessionMaster_TBC.toc), [TOGProfessionMaster_Wrath.toc](TOGProfessionMaster_Wrath.toc), [TOGProfessionMaster_Cata.toc](TOGProfessionMaster_Cata.toc), [TOGProfessionMaster_Mists.toc](TOGProfessionMaster_Mists.toc).

---

## [v0.3.1] (2026-05-03) - Version-aware profession dropdowns + de-duplicated profession lookup + offline-peer chat spam fix

### Bug Fixes

- **`No player named 'X' is currently playing.` chat spam when guildmates log out** — peers broadcast their L0 hash list on the GUILD channel; our addon (and DeltaSync's internal P2P logic) responded by whispering them OFFER / RequestData messages. If the peer logged out between their broadcast and our reply landing on the wire, the server rejected the whisper and printed the system error to chat. A guild with active sync produced this spam dozens of times per logout event. Two-pronged fix: (1) added a `Scanner.GuildCache:IsPlayerOnline(sender)` gate at every `DS:RequestData(sender, ...)` call site in [Scanner.lua](Scanner.lua) — three sites total: `onSyncAccepted` for both the subhashes-roll-up and the leaf-data branches, plus the per-character leaf-data request inside the subhashes-response handler. Mirrors the TOGBankClassic pattern in `Modules/DeltaComms.lua` where every send site has an `IsPlayerOnline` guard. (2) Added a `CHAT_MSG_SYSTEM` filter via `ChatFrame_AddMessageEventFilter` that swallows `"No player named X is currently playing."` (both quoted and unquoted variants) and `"Player not found"` system messages — race-window safety net for the gap between our online check and the actual send, plus DeltaSync's own internal sends that we don't directly control. Pattern matches the TOGBankClassic implementation in `Modules/Events.lua` including the fast plain-text prefix check before the full pattern match (cheap on the high-volume CHAT_MSG_SYSTEM stream). Trade-off: a manual `/w` to a player who logged off also won't show the error, accepted because the addon generates orders of magnitude more such errors than user typos do, and the lack of typing response in the chat window already signals the failed send. Location: [Scanner.lua:InstallChatFilter / Scanner.lua:Init / Scanner.lua:onSyncAccepted / Scanner.lua subhashes-response handler](Scanner.lua).

- **Jewelcrafting and Inscription missing from the Profession Browser dropdown on TBC / Wrath / Cata / MoP clients** — `BrowserTab.ALL_PROFESSIONS` was a hardcoded static list of 9 Vanilla professions (the comment literally said "Static list of all Vanilla crafting professions"). Users on later clients couldn't filter by JC (added in TBC) or Inscription (added in Wrath) even when guildmates had broadcast recipes for them. Now the Browser dropdown derives from the shared `addon.PROF_NAMES` master table filtered by `addon.IsProfessionAvailable(profId)` and `addon.CRAFTING_PROFS` set, so JC appears on TBC+ and Inscription appears on Wrath+ automatically. Location: [GUI/BrowserTab.lua:GetProfDropdownEntries](GUI/BrowserTab.lua).

### Improvements

- **De-duplicated profession lookup tables** — `PROF_NAMES` was previously copy-pasted in 4 places (`addon.PROF_NAMES` in TOGProfessionMaster.lua, plus local `PROF_NAMES` in CooldownsTab / MissingRecipesTab, plus `ALL_PROFESSIONS` in BrowserTab) and had drifted out of sync (Cooldowns had JC + Inscription, Missing didn't, Browser had neither). Consolidated into one master table on `addon.PROF_NAMES` with all 16 known professions. Adding a profession or fixing a display name is now one edit instead of four, and the three tabs can't drift apart again. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua), [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

- **Version-aware profession dropdowns across every tab** — new `addon.PROF_AVAILABILITY` map declares which client versions a profession exists on (default = always-available / Vanilla). New `addon.IsProfessionAvailable(profId)` helper returns true/false based on the current `addon.is*` flags. Every tab's profession dropdown filters by this:
  - **Jewelcrafting (755)** — TBC, Wrath, Cata, Mists only (hidden on Vanilla)
  - **Inscription (773)** — Wrath, Cata, Mists only (hidden on Vanilla / TBC)
  - **Poisons (40)** — Vanilla, TBC only (hidden on Wrath+ since the WotLK 3.1 patch made Rogue poisons automatic)

  No data migration: profession IDs and saved selections stay valid; the existing "selected profession not in list → fall back to first available" guards in each tab handle stale per-character state silently. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua).

- **New `addon.CRAFTING_PROFS` set** — explicit list of professions that produce learnable recipes (i.e. belong in the Browser / Missing Recipes lists). Excludes pure gathering (Herbalism / Skinning / Fishing). Mining stays in because Smelting produces craftable bars. Used by BrowserTab to filter its dropdown; Cooldowns and Missing have their own implicit category filters (cooldown definitions / character skill data). Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua).

### Known Gaps

- **Missing Recipes data for Jewelcrafting and Inscription** — the dropdown now shows JC on TBC+ and Inscription on Wrath+, but our static `recipeDB` / `sourceDB` (copied from PersonalShopper, which is Vanilla-only) doesn't contain entries for these professions yet. A character with JC / Inscription will see the profession in the dropdown but no scrolls listed. Curating the recipe-scroll universe and source tags for these professions is planned for v0.3.2.

---

## [v0.3.0] (2026-05-03) - Missing Recipes tab + AH scanner + shared widget factories

### New Features

- **New "Missing Recipes" tab** — third tab in the main window, modeled on PersonalShopper's Collector. Picks a character from a dropdown (defaults to the currently logged-in toon, includes any tracked alts on the account), then a profession from a second dropdown (filtered to professions that character has scanned), and renders every recipe scroll the character hasn't yet learned. Each row shows the scroll icon, color-coded item name, required skill, and source tags (Vendor / Drop / Quest / Crafted / Container / Fishing). Hover the icon or name for the standard item tooltip (anchored via `addon.Tooltip.Owner`); shift-click the row to insert the scroll's hyperlink into the active chat edit box. A `[Bank]` button appears at the right of each row when TOGBankClassic reports the recipe scroll in stock — click to open the standard bank-request dialog (matches the BrowserTab / CooldownsTab / ShoppingListTab `[Bank]` pattern). Search box filters by name; "Include trainer-only" checkbox unhides recipes obtainable only from a trainer (off by default to match PS, since trainer-only scrolls aren't AH-buyable). Column headers (count, Skill, Sources) now have hover tooltips explaining each column. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

- **Embedded recipe-universe database** — `Data/Recipes/<Profession>.lua` and `Data/Sources/<Profession>.lua`, copied verbatim from PersonalShopper's curated dataset (11 professions: Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, First Aid, Fishing, Leatherworking, Mining, Poisons, Tailoring). The Lua `local _, addon = ...` upvalue is per-addon, so `addon.recipeDB` and `addon.sourceDB` here are private to TOGPM and don't collide with PS even when both addons are loaded simultaneously. No optional dependency on PS — the tab works fully standalone. Location: [TOGProfessionMaster.lua](TOGProfessionMaster.lua), [Data/Recipes/](Data/Recipes/), [Data/Sources/](Data/Sources/).

- **`ReagentWatch:IsWatching(itemId)` API** — sibling to `RW:Watch` / `RW:Unwatch`. Returns true when the item is currently on the watch list. Lets the new tab toggle the `+` button between "add" and "already watching" states without poking at the underlying SavedVariable directly. Location: [Modules/ReagentWatch.lua](Modules/ReagentWatch.lua).

- **`addon.AH` module** — new shared module that mirrors the `addon.Bank` pattern for the auction house. `addon.AH.IsOpen()` tracks AH visibility via `AUCTION_HOUSE_SHOW`/`AUCTION_HOUSE_CLOSED`; `addon.AH.SearchFor(itemName)` switches the AH to Browse, populates the name field, clears any narrowing filters (level/quality/usable), and fires `AuctionFrameBrowse_Search`. `addon.AH.StartScan(items, opts)` queues `{itemId, itemName}` pairs and walks them at 1.5s intervals (rate-limit-safe), calling `QueryAuctionItems` per item with `exactMatch=true` and collecting results from `AUCTION_ITEM_LIST_UPDATE`; results cache per itemId for the session. Custom `AH_OPEN_STATE_CHANGED` and `AH_SCAN_COMPLETE` callbacks (via `addon.callbacks`) let each tab refresh its UI live as scan state changes. Auto-clears scan results when the AH closes (listings go stale fast). Targets Vanilla → MoP via the legacy `AuctionFrame` UI; retail (8.0+) needs a separate `C_AuctionHouse` path that's out of scope. Location: [Modules/AHScanner.lua](Modules/AHScanner.lua).

- **Scan AH on every tab + per-row `[AH]` button** — Browser, Cooldowns, Missing Recipes, and ShoppingList all gained "Scan AH" toolbar buttons that walk the items relevant to that tab (shopping-list reagents / cooldown reagents / missing recipe scrolls). After scan completes, rows whose item has live listings reveal an `[AH]` button next to `[Bank]`, gated on `addon.AH.GetListingsFor(itemId).count > 0` exactly like `[Bank]` is gated on `Bank.GetStock(itemId) > 0`. Click `[AH]` to jump the AH browse search to that item. Toolbar button label flips to `Scanning N/M` while running and click cancels. The Cooldowns tab's `[+] Transmute` popup also got per-row `[AH]` buttons mirroring its existing `[Bank]` pattern, so multi-reagent transmutes (Arcanite needs Thorium Bar + Arcane Crystal) get one `[AH]` per reagent row. Locations: [GUI/BrowserTab.lua](GUI/BrowserTab.lua), [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua), [GUI/ShoppingListTab.lua](GUI/ShoppingListTab.lua).

- **Cooldowns tab — two-level Profession / Cooldown filter dropdowns** — two new AceGUI dropdowns on the toolbar (next to the Ready Only button) let you narrow the cooldown list by profession then by specific shared-timer cooldown. Profession dropdown lists professions that have cooldowns in the current game version; cooldown dropdown is contextual to the selected profession and is hidden when profession is "All". Selecting a different profession resets the cooldown selection to "All" within it. Full taxonomy across all expansions: **Alchemy** (Transmute group, Alchemy Research), **Tailoring** (Mooncloth, Specialty Cloth — combined for TBC Spellcloth/Shadowcloth/Primal Mooncloth + Wrath Spellweave/Moonshroud/Ebonweave since they're spec-locked and a single tailor only has one, Glacial Bag, Dreamcloth group, Imperial Silk), **Leatherworking** (Salt Shaker — filed here because Refined Deeprock Salt is an LW reagent despite the misleading name, Magnificence group), **Enchanting** (Magic Sphere — Prismatic + Void combined, Sha Crystal), **Jewelcrafting** (Brilliant Glass, Icy Prism, Fire Prism, JC Daily Cut group), **Inscription** (Inscription Research group, Forged Documents — both faction variants combined, Scroll of Wisdom), **Blacksmithing** (Titansteel Bar, Smelting group — Balanced Trillium + Lightning Steel), **Engineering** (Jard's Energy). For alchemists, all transmute spells across all expansions collapse to a single "Transmute" entry (one shared timer per character) so the dropdown doesn't get janky. Driven by `COOLDOWN_BY_PROFESSION` at the top of [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua); the per-profession `match` predicate is the union of its cooldown entries' matches, so adding a new entry automatically extends both the cooldown dropdown options AND the parent profession's coverage with no UI plumbing changes. Location: [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [Locale/enUS.lua](Locale/enUS.lua).

- **Per-tab window sizing** — Cooldowns and Missing tabs are now LOCKED to a fixed 720×500 window (resize grip hidden) so switching between them produces no visible jump; only the Browser tab is resizable. Browser's last user-chosen size persists separately in `frames.mainWindow.browserWidth/browserHeight` so locked tabs can't overwrite it. Each tab declares its size policy as `WINDOW_SIZE = { width=W, height=H, locked=true }` or `{ minWidth=W, minHeight=H }`; `MainWindow:ApplyTabSize` reads the spec on Open and on every tab switch. Locations: [GUI/MainWindow.lua](GUI/MainWindow.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua), [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

- **Shared GUI widget factories** — three reusable factories in a new [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua) collapse what was previously ~240 lines of copy-pasted plumbing across the three tabs into ~10-line call sites: (1) `addon.GUI.MakeScanAHButton(opts)` — owns the Button widget, its label refresh closure, the OnClick handler that drives `addon.AH.StartScan`, the tooltip, and ONE module-level pair of AH callbacks that route via a small `_activeButtons` registry instead of N callbacks accumulating; (2) `addon.GUI.MakeColumnHeader(opts)` — InteractiveLabel + brand color + no-wrap + optional tooltip + optional sort onClick, enforcing the column-header rule from CLAUDE.md structurally instead of by convention; (3) `addon.GUI.AttachTooltip(widget, title, desc)` — standard hover tooltip with the Dropdown/EditBox label-area mouse trick built in (those widgets put their `SetLabel` fontstring above the body and `Control_OnEnter` fires only for the body, so hovering the label produced no tooltip; the helper detects `widget.type == "Dropdown" or "EditBox"` and adds a wrapper-frame mouse handler via `addon.AceGUIFrameScripts`). Location: [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua).

### Improvements

- **Cooldowns tab — fixed-width columns for smooth resizing** — the tab originally tried responsive column widths driven by a `WINDOW_RESIZED` callback, but AceGUI's Flow layout reflowed mid-drag and the user saw rows visibly stacking into 2-3 lines and snapping back when the drag stopped. Switched to fixed widths (Char 140 / Cooldown 360 / Time 80 = 580 total) — same approach as Missing/Browser tabs, which use raw-frame virtual-scroll pools that never reflow. Combined with the per-tab window sizing, the Cooldowns tab is now locked to a single window size, so columns fit perfectly without any responsive math. Removed: `ComputeColWidths`, `GetAvailableWidth`, the `WINDOW_RESIZED` handler. Location: [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua).

- **Cooldowns tab — ready cooldowns now sort A-Z by name within the ready cohort** — every ready row had the same sort value (`-math.huge`) under the time column, and Lua's `table.sort` is not stable, so the ready cohort shuffled into a different order every redraw. With dozens of crafters running the addon, opening the window saw the same set of ready cooldowns appear in unpredictable orders, which was disorienting. Added a tiebreaker (cooldown name → character name, both ascending) that fires whenever two rows compare equal under the active sort column, so the Ready Only view stays in a stable A-Z order across refreshes. Also stabilises ties under the Character and Cooldown column sorts. Location: [GUI/CooldownsTab.lua:SortRows](GUI/CooldownsTab.lua).

- **Tab-routing extended for the new tab** — `MainWindow.TAB_DEFS` and `MainWindow:DrawTab()` now include a `missing` branch wired to `addon.MissingRecipesTab:Draw(container)`. The shared help-icon tooltip gains a `missing` entry describing the filters, trainer toggle, row actions, and source-tag legend so the in-game documentation matches the existing browser/cooldowns help text. Location: [GUI/MainWindow.lua](GUI/MainWindow.lua).

- **TOC load order extended** — 22 new data files (11 recipes + 11 sources) load after `Data/CooldownIds.lua` and before `Scanner.lua`; `Modules/AHScanner.lua` joins the modules group; `GUI/SharedWidgets.lua` loads after `GUI/MainWindow.lua` so all tabs can use the factories; `GUI/MissingRecipesTab.lua` loads after `GUI/ShoppingListTab.lua`. Location: [TOGProfessionMaster.toc](TOGProfessionMaster.toc).

### Bug Fixes

- **Cross-addon AceGUI tooltip leak — TOGPM tooltips appearing in OTHER addons' UIs** — the toolbar dropdown / search / scan-button tooltips, plus the cooldown row's right-click whisper handler, all set `widget.frame:SetScript("OnEnter", ...)` directly on AceGUI widgets. AceGUI clears `widget.events` (the SetCallback registry) on Release but does NOT reset raw frame scripts, and AceGUI pools widgets account-wide across every addon — so leftover scripts kept firing in whatever addon next acquired the recycled widget. Two-part fix: (1) new `addon.AceGUIFrameScripts(widget, scripts)` helper in [GUI/MainWindow.lua](GUI/MainWindow.lua) installs the scripts AND wires up an OnRelease cleanup that RESTORES the prior script (not nils — many AceGUI Constructors install internal `Control_OnEnter` dispatchers there that drive the SetCallback registry, and nilling them would break `widget:SetCallback("OnEnter")` for whoever recycles the widget next). (2) Migrated all toolbar tooltip attachments to use `widget:SetCallback("OnEnter")` instead of frame scripts — Button, Dropdown, EditBox, CheckBox all wire `Control_OnEnter` to fire the SetCallback registry, and AceGUI clears the registry on release for free. The frame-scripts helper is now used only for SimpleGroup right-click handlers (which have no native dispatcher). New CLAUDE.md rule documents the pattern. Locations: [GUI/MainWindow.lua](GUI/MainWindow.lua), [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua), [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua), [CLAUDE.md](CLAUDE.md).

- **Scan AH button stayed greyed when AH opened on the active tab** — each per-tab `AH_OPEN_STATE_CHANGED` handler called `_refreshScanBtnLabel` UNCONDITIONALLY before the active-tab early-out, operating on a stale closure that captured a scanBtn from a prior tab visit (released the moment the user switched away). Calling SetText/SetDisabled on a recycled widget either no-op'd or stomped a pooled widget another addon now owned. Fixed by collapsing all three per-tab handlers into ONE module-level pair of handlers in `addon.GUI.MakeScanAHButton` that route via a small `_activeButtons[tabName]` registry — only the current tab's live button is touched. Locations: [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua), per-tab handlers removed from [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua) / [GUI/BrowserTab.lua](GUI/BrowserTab.lua) / [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

- **Tooltips on dropdown / editbox LABELS (not bodies) didn't fire** — Dropdown and EditBox put their `SetLabel("...")` fontstring at the TOP of `widget.frame` and the actual interactive body (the dropdown button / input field) BELOW it. AceGUI's `Control_OnEnter` is wired only to the body, so hovering the label area produced no callback — the user mouseover on "Profession Filter" / "Search Recipes" labels never showed a tooltip. The new `addon.GUI.AttachTooltip` detects `widget.type == "Dropdown" or "EditBox"` and additionally enables mouse on `widget.frame` + wires a raw OnEnter via `addon.AceGUIFrameScripts` — covering the label area while preserving release-time cleanup. Location: [GUI/SharedWidgets.lua](GUI/SharedWidgets.lua).

- **Cooldowns transmute popup — multi-reagent transmutes collapsed to one row** — the cooldown branch in `BuildRows` used the hardcoded single-reagent `data.transReagents` map for every cast spellId, then marked `seenSpellIds` to block the multi-reagent recipe-DB branch from re-emitting. So Arcanite (Thorium Bar + Arcane Crystal) showed ONE row with whichever reagent the hardcoded map happened to list, instead of TWO adjacent rows. Restructured: the cooldown branch now consults the recipe-DB (which captures multi-reagent data from the alchemist's actual trade-skill scan) FIRST, falling back to `data.transReagents` only when the recipe scan didn't cover that spell. The recipe-DB branch then only runs for spells the cooldown branch didn't already emit. Location: [GUI/CooldownsTab.lua:BuildRows](GUI/CooldownsTab.lua) transmute group section.

- **Cooldowns tab — Scan AH didn't include transmute reagents** — `getItems` iterated `row.reagentItemId`, but transmute group rows have `reagentItemId = nil` because each transmute inside the group has its own reagent (sometimes multiple). The scan only picked up standalone non-transmute cooldowns (Salt Shaker, Mooncloth, etc.) — Arcane Crystal, Thorium Bar, Iron Bar, etc. were never queried. Now iterates `row.transmuteEntries[].reagentId` for transmute group rows so the scan covers everything the user can actually craft. Location: [GUI/CooldownsTab.lua:MakeScanAHButton getItems](GUI/CooldownsTab.lua).

- **Enchanting recipes broadcast as `? <id>` with "Retrieving item information" tooltips, never resolved by `/togpm backfill`** — Enchanting recipeIds are enchant SPELL IDs, but `MergeCraftersIntoGdb`'s stub creation only tried `GetItemInfo(recipeId)`, which returns nil for spell-only IDs. The resulting nameless stub left `isSpell`/`spellId` unset, and `BackfillBogusRecipeNames` then refused to call `GetSpellInfo` on it because its spell branch was gated on `rd.isSpell == true or rd.spellId` (both nil for the stub). BrowserTab's tooltip code fell through to `SetHyperlink("item:<id>")`, which is exactly what surfaces the "Retrieving item information" message in WoW for IDs the client treats as items it doesn't have cached. Two-part fix: (1) `MergeCraftersIntoGdb` now tries `GetSpellInfo` as a fallback when `GetItemInfo` fails, populating the stub's name/icon/isSpell/spellId in one shot. (2) `BackfillBogusRecipeNames`'s spell branch now runs unconditionally (bounded only by the bogus-name + numeric-recipeId guards). `GetSpellInfo` returns nil for non-spell IDs so there are no false positives. Locations: [Scanner.lua:MergeCraftersIntoGdb](Scanner.lua), [Scanner.lua:BackfillBogusRecipeNames](Scanner.lua).

### Performance

- **Missing Recipes tab — virtual-scroll rendering with raw frame pool (35 rows)** — initial implementation rendered every visible missing-recipe row as ~6 AceGUI widgets, so a profession with 500+ missing recipes spawned 3000+ AceGUI children and the layout pass froze the WoW client. Even capping at 100 rendered rows still produced 600 widgets — enough to choke AceGUI's layout. Switched the result body to mirror [GUI/BrowserTab.lua](GUI/BrowserTab.lua)'s pattern: a pool of 35 raw `CreateFrame` rows parented to the AceGUI ScrollFrame's content frame, repositioned and re-skinned as the user scrolls. Total widget count is now bounded at 35 regardless of list size. Pool is persistent across `RefreshList` (search keystrokes / trainer toggle / profession switch) via a new `DetachPool` helper that re-parents to UIParent on ScrollFrame release rather than destroying frames — WoW frames are session-lifetime and never GC'd, so destroying-and-rebuilding 35 frames on every search keystroke would leak. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

- **Missing Recipes tab — build pass no longer calls `GetItemInfo`** — initial implementation called `GetItemInfo(spellId)` inside the build loop to filter rows by recipe-scroll prefix; for Tailoring (~3000 recipes) this triggered thousands of simultaneous async cache loads, locking the WoW client for ~20 seconds and tripping `Script from "Bagnon" has exceeded its execution time limit` warnings (Bagnon registers for `GET_ITEM_INFO_RECEIVED` and re-runs its handler for every cache fill). Restructured: build pass uses `sourceDB` presence as the recipe-scroll proof (no `GetItemInfo`), all `gdb` lookups are hoisted out of the per-recipe loop. Per-row `GetItemInfo` runs only inside `UpdateVirtualRows` for the 35 currently-visible rows, so cache-miss volume is bounded by the visible window. A debounced `GET_ITEM_INFO_RECEIVED` handler refreshes the list 0.5s after the cache-fill burst settles so placeholder names get replaced once items finish loading. Search filtering uses `GetItemInfoInstant` (does not trigger async loads) so typing in the search box never re-fires the cache-miss firestorm. Search keystrokes are debounced 200ms so each character typed doesn't trigger a full rebuild. Location: [GUI/MissingRecipesTab.lua](GUI/MissingRecipesTab.lua).

---

## [v0.2.7] (2026-05-01) - Transmute popup overhaul: known-transmute list, multi-reagent rows, anchored positioning

### New Features

- **The transmute group popup now lists every transmute the alchemist knows, not just the ones currently on cooldown** — clicking the `[+] Transmute` row used to show only the spells with active cooldown records, which meant if Alice had cast Earth-to-Water 3 hours ago and you wanted to send her materials for Iron-to-Gold (which she hadn't cast recently and so had no cooldown record), the row simply wasn't there. The popup now augments the cooldown-derived spell list with every transmute recipe in `gdb.recipes[171]` where `crafters[charKey]=true` — the alchemist's full learned-transmutes set. Each row shows time-remaining when on cooldown, "Ready" in green otherwise, with its own reagent label, `[Bank]`, and mail icon. Location: [GUI/CooldownsTab.lua:BuildRows](GUI/CooldownsTab.lua) transmute group section.

- **Multi-reagent transmutes render as one row per reagent** — Arcanite Bar requires both 1 Thorium Bar and 1 Arcane Crystal; previously the popup collapsed it into a single row showing only one reagent because the hardcoded `data.transReagents` map only stores one reagent per spell. Now each transmute emits one row per reagent from the alchemist's actual `rd.reagents` scan, with name and time-remaining shown only on the first row of the group so the visual grouping stays clean. Each row's `[Bank]` and mail buttons act on its own reagent independently — useful when you have one reagent in stock but not the other. Location: [GUI/CooldownsTab.lua:ShowGroupPopup](GUI/CooldownsTab.lua), entry-build path.

- **`addon.Tooltip.AnchorFrame(frame, source)` helper** — sibling to `addon.Tooltip.Owner` ([Compat.lua](Compat.lua)). Anchors any popup/dialog to a source widget using the same screen-half logic that places GameTooltips: source in upper half → popup below source; source in lower half → popup above source. Accepts either a raw Frame or an AceGUI widget (unwraps via `widget.frame`). The transmute popup uses this to sit adjacent to the row that opened it instead of centering on the screen — the user can mouse straight onto it without losing context. Reusable for any future click-popup that wants tooltip-like positioning.

### Bug Fixes

- **Transmute popup appeared centered on the screen far from the row that opened it** — `popup:SetPoint("CENTER", UIParent, "CENTER", 0, 0)` always anchored to the middle, requiring the user to drag their mouse across the UI to interact with it. Switched to `addon.Tooltip.AnchorFrame(popup, sourceWidget)`, where `sourceWidget` is the AceGUI InteractiveLabel that received the click. The popup now sits directly below the row when the row is in the top half of the screen, and above it when the row is in the bottom half — same ergonomics as a tooltip. Location: [GUI/CooldownsTab.lua:ShowGroupPopup](GUI/CooldownsTab.lua).

- **Reagent label and `[Bank]` button stacked on top of each other in the transmute popup** — both were anchored at `SetPoint("RIGHT", entry, "RIGHT", -(mailW + 2), 0)`, the same offset, so they overlapped. Moved the reagent label `(bankW + 2)` further left so it sits cleanly to the LEFT of the bank button. Also bumped popup width 400→460 for breathing room. Location: [GUI/CooldownsTab.lua:ShowGroupPopup](GUI/CooldownsTab.lua) reagent label SetPoint.

- **Tooltips on the transmute popup rows rendered visually behind the row text instead of on top** — the popup is at `TOOLTIP` strata, which is also `GameTooltip`'s default strata. Same strata means whichever has higher frame level wins, and the popup's child labels/buttons win by default. Added a `showAbovePopup()` helper called after every `GameTooltip:Show()` in the popup that bumps the GameTooltip's frame level above the popup's. Spell, item, [Bank], and mail tooltips all now render on top. Location: [GUI/CooldownsTab.lua:ShowGroupPopup](GUI/CooldownsTab.lua).

- **`[Bank]` buttons missing from the first transmute popup of a session, but appearing in subsequent popups** — TOGBankClassic constructs `_G.TOGBankClassic_Guild.Info.alts` lazily; the first `addon.Bank.GetStock(reagentId)` call during the popup creation loop hit that uninitialized state and returned 0, so no [Bank] button was created for any row. Subsequent popups queried after TOGBank had populated and worked normally. Fixed by always creating the bank button (initially hidden) and registering a per-row visibility refresher that runs on `popup:OnShow` plus a deferred `C_Timer.After(0.1, ...)` tick — so even when TOGBank's data lands asynchronously after our popup opens, the buttons reveal themselves without requiring the user to close and reopen. Also changed `popup:Show()` to follow an explicit `popup:Hide()` after `CreateFrame`, so OnShow fires the actual hidden→shown transition. Location: [GUI/CooldownsTab.lua:ShowGroupPopup](GUI/CooldownsTab.lua) bank-refresher block.

- **Non-alchemist viewers couldn't see proper spell tooltips for transmutes the alchemist had broadcast with `rd.spellId = nil`** — `RefreshTransmuteCatalogueFromRecipes` had only one resolution path: `GetSpellLink(rd.name)`, which only works for spells the local player knows. On a non-alchemist viewer, GetSpellLink returns nil for every transmute, so `rd.spellId` stayed nil and hover tooltips fell through to the output-item link. Added a static-catalogue name-match fallback that runs *first*: walk `data.transmutes` (the cumulative VANILLA / TBC / WRATH / CATA / MOP transmute table), find the entry whose name matches `rd.name`, and assign that spellId. Resolution works for non-alchemists because it's pure string compare against hardcoded data — no spell-knowledge required. Location: [Data/CooldownIds.lua:RefreshTransmuteCatalogueFromRecipes](Data/CooldownIds.lua).

### Improvements

- **Removed the `MINOR>=N` runtime version check on DeltaSync-1.0** — the addon previously gated guild sync on a hard-coded `LibStub.minors["DeltaSync-1.0"] >= N` check in `Scanner:InitDeltaSync`, which made the addon's source contain library version assumptions that drift over time. Library version compatibility is the responsibility of the `## Dependencies` declaration in the .toc, not a runtime check. Removed the check entirely; if a too-old DeltaSync is installed, behavior degrades gracefully via the existing `if not DS then return end` guard. Location: [Scanner.lua:InitDeltaSync](Scanner.lua).

- **Hover tooltip on every popup row, even when no spellId is available** — for transmute rows that propagated with `rd.spellId = nil`, the name zone now falls back to `GameTooltip:SetHyperlink("item:" .. recipeId)` which shows the output item's tooltip (since `recipeId` IS the output item ID for non-spell recipes). Less informative than the spell tooltip, but better than nothing. The static-catalogue name-match fallback above means most rows actually do get the proper spell tooltip now. Location: [GUI/CooldownsTab.lua:ShowGroupPopup](GUI/CooldownsTab.lua) name-zone OnEnter.

- **"Ready" label in green for transmutes castable right now** — replaced the previous `?` placeholder when a spell had no cooldown record. Both "no record" and "expired record" now render as `Ready` in `|cff00ff00` so the user can tell at a glance which transmutes are available to send materials for. Location: [GUI/CooldownsTab.lua:ShowGroupPopup](GUI/CooldownsTab.lua) row time-string formatting.

---

## [v0.2.6] (2026-04-30) - Recipe display recovery + lazy item-cache backfills + sync robustness

### Bug Fixes

- **Tailoring (and other) recipes showed as `? <id>` in the recipe browser** — when a peer's `crafters:<profId>` leaf arrived before the matching `recipemeta:<profId>` leaf, `MergeCraftersIntoGdb` created a stub `{crafters={}}` entry with no name/icon/links. The browser row then rendered the default question-mark icon plus `tostring(recipeId)` as the name — visually "? 10002" — even though hovering the row showed the proper name (BrowserTab falls back to `SetHyperlink("item:<id>")` for tooltips, which WoW resolves from its own item cache). Three-pronged fix: (1) new `cleanRecipeName` helper extracts the real name from the `[...]` portion of itemLink/recipeLink when the raw scan name is a placeholder; (2) `MergeCraftersIntoGdb` now populates name/icon/itemLink from `GetItemInfo(recipeId)` at stub creation so even the first-paint render is correct when the item is cached; (3) `MergeRecipeMetaIntoGdb` self-heals on receive — if the stored name is a placeholder, replace it with the cleaned-up version from the new payload. Locations: [Scanner.lua:cleanRecipeName](Scanner.lua), [Scanner.lua:MergeCraftersIntoGdb](Scanner.lua), [Scanner.lua:MergeRecipeMetaIntoGdb](Scanner.lua).

- **Clicking [Bank] on a reagent row in the recipe drilldown did nothing for some users (the button was visible, the click just didn't open the popup)** — the recipe drilldown's reagent row is a `Button` frame and had `SetScript("OnClick", ...)` for shift-click-to-insert-link. The child `[Bank]` button is also a `Button` with its own OnClick handler. On some WoW builds the parent-Button's OnClick swallows the click before the child-Button's OnClick can fire — explaining why the recipe-row [Bank] button (whose parent uses `OnMouseDown`, not `OnClick`) always worked, while the reagent-row [Bank] button intermittently didn't. Same fix as the recipe row: switch the parent's shift-click handler from `OnClick` to `OnMouseDown`. Different event = no conflict, child's OnClick fires normally. Location: [GUI/BrowserTab.lua:DrawDetail](GUI/BrowserTab.lua) reagent-row mouse-script setup.

- **Transmute on the cooldown tab showed the specific spell name (e.g., "Earth to Water") instead of grouping into a generic "[+] Transmute" row with the per-spell popup, on non-alchemist viewers** — the cooldown tab's `BuildRows` checks `data.transmutes[spellId]` to recognise a cooldown as a transmute. The runtime augmentation that adds Anniversary client spell IDs to `data.transmutes` (`addon:RefreshTransmuteCatalogueFromRecipes`) only ran inside `ScanCooldowns`, which fires off the LOCAL player's scan events. Non-alchemists rarely trigger it, so when an alchemist's transmute spell ID arrived via guild sync it never made it into the catalogue, and the row fell through to a regular per-spell display with no popup, no per-transmute reagents, and no per-transmute mail button. Fixed by calling the augmentation at the start of `BuildRows` itself — idempotent, cheap, runs every render. The recipe DB (populated from the alchemist's broadcast carrying spellIds backfilled via `GetSpellLink`) supplies all the IDs needed. Once augmented, the transmute group + click-to-expand popup with per-spell reagents and `[Bank]` / mail buttons works as designed. Location: [GUI/CooldownsTab.lua:BuildRows](GUI/CooldownsTab.lua).

- **Roll-up sync sessions could stay in ACTIVE state after a subhashes drill-down dispatched its child leaf-data requests** — when our addon received a subhashes response for `guild:cooldowns` or `guild:accountchars` and dispatched per-character leaf-data follow-ups in response, the parent session was never explicitly marked complete; it lingered until the underlying delivery timeout fired. With the parent's lifecycle now bracketed correctly — child leaf sessions are tracked independently and complete on their own data arrival — the roll-up's session slot is freed as soon as its drill-down dispatches, restoring full session-slot availability for the leaf fetches that follow. Location: [Scanner.lua:OnGuildDataReceived](Scanner.lua) subhashes branch.

### Improvements

- **Recipe-name and reagent-itemId backfills now run multiple passes with cache-loading fallback** — both backfills are scheduled at 3s/30s/120s post-login. The reagent backfill adds a third recovery path that calls `GetItemInfo(name)` (cache-loading variant), which returns `nil` on first call but issues an async server-side load — the next retry pass picks up the result via `GetItemInfoInstant` once the load resolves. The recipe-name backfill walks `gdb.recipes` and re-runs the full recovery chain (link `[...]` extract → `GetItemInfo(recipeId)` for items → `GetSpellInfo(spellId)` for spells), so both placeholder names and crafters-only stubs heal as the WoW item cache fills. Each pass logs only when something was actually checked, so silent runs after the data is healed don't spam chat. Locations: [Scanner.lua:BackfillReagentItemIds](Scanner.lua), [Scanner.lua:BackfillBogusRecipeNames](Scanner.lua), [Scanner.lua:Init](Scanner.lua).

- **Diagnostic ENTRY prints in guild-sync handlers** — when `/togpm debug` is on, `Scanner: onDataReceived ENTRY ...`, `Scanner: onDataRequest ENTRY ...`, `Scanner: OnGuildDataReceived ENTRY ...`, and `Scanner: onSyncAccepted ...` fire at every handler entry, plus a `BAIL — <reason>` line on each early-return path of `OnGuildDataReceived`. Without entry-level prints, when a sync handler silently no-op's (malformed payload, own echo, no guild, etc.) nothing is logged — making receive-side failures invisible. Now any future receive-path issue is observable from the user's chat without instrumenting code. Locations: [Scanner.lua:InitDeltaSync](Scanner.lua), [Scanner.lua:OnGuildDataReceived](Scanner.lua).

- **P2P concurrency limits raised for active guilds** — increased inbound and outbound concurrency from 3 to 8 and stretched the offer-collect window from 10s to 30s. In active 30+ member guilds the prior caps saturated within seconds because every peer was at the same limit, queuing requests faster than they drain. Higher caps plus a longer collect window let more sessions dispatch in parallel and accumulate offers from more peers before picking, increasing the odds of finding a peer that isn't at its own cap. Location: [Scanner.lua:InitDeltaSync](Scanner.lua).

- **`/togpm backfill` slash command runs both backfills** — runs the reagent-itemId backfill and the recipe-name backfill back-to-back. Useful for re-attempting on demand after the WoW item cache has had more time to populate (e.g., after opening a few trade-skill windows). Location: [TOGProfessionMaster.lua:RunBackfill](TOGProfessionMaster.lua).

---

## [v0.2.5] (2026-04-29) - GetSpellLink transmute-ID fallback + personal bank / mail in reagent counts

### Bug Fixes

- **Transmutes still didn't show on the cooldown tab on Classic Era Anniversary even with v0.2.4** — the v0.2.4 runtime-augment path required `rd.spellId` to be populated by `BuildSpellNameCache` (spellbook tab iteration via `GetNumSpellTabs` / `GetSpellBookItemInfo`). On Anniversary, transmute spells don't appear in that enumeration, so `ScanTradeSkillInto` stored the recipe with `rd.spellId = nil` and the augment path had nothing to do. Section 5 of `/togpm transmutedebug` showed transmute recipes present but with nil spellIds, confirming the spellbook-scan miss. Fixed by adding a `GetSpellLink(rd.name)` fallback in `RefreshTransmuteCatalogueFromRecipes` — `GetSpellLink` works for any known spell by name regardless of spellbook presentation, returns `|Hspell:NNNNN|h` from which we extract the ID, and the ID is also backfilled onto `rd.spellId` so the rest of the cooldown chain (`knownTransmutes` filter, cooldown-tab grouping) works. Location: [Data/CooldownIds.lua:RefreshTransmuteCatalogueFromRecipes](Data/CooldownIds.lua).

### Improvements

- **Reagent Tracker and Reagent Watch now show personal bank + mail alongside bag count** — the `have` total is now `bags + cached personal bank + cached mail`, where personal bank is scanned on `BANKFRAME_CLOSED` and mail is scanned on `MAIL_CLOSED` (mirroring TOGBankClassic's scan-on-close pattern). COD mail attachments are excluded (not really yours until you pay, matching TOGBank). TOGBankClassic guild-bank stock stays separate, surfaced as a `+<N>` annotation in the row — the user previously asked to keep guild-bank stock visually distinct from "in possession", so personal bank/mail join the `have` side and only TOGBank stays separate. New `Ace.db.char.bankCounts` and `Ace.db.char.mailCounts` cache per-character. First-visit-required: until the user opens their bank or mailbox once with v0.2.5 installed, the caches are empty (same first-time UX as TOGBank). Locations: [Modules/ReagentWatch.lua](Modules/ReagentWatch.lua), [GUI/ReagentTracker.lua:GetPlayerBagCount](GUI/ReagentTracker.lua), [GUI/ShoppingListTab.lua:FillReagentWatch](GUI/ShoppingListTab.lua).

- **Reagent Tracker color coding now reflects bag-vs-bank-vs-shortage** — green = bags alone satisfy the recipe; yellow = bags fall short but bag + bank covers it (request from bank); orange = bag + bank still short, partial; red = nothing in bags or bank. The `+<N>` bank annotation is light blue and always shown when bank stock > 0, deliberately separated from the `have/need` count so the player can read the bank contribution without it being conflated with personal possession. Display widened (`COUNT_W` 48 → 90, `WIN_W` 280 → 320) to fit the new format. Location: [GUI/ReagentTracker.lua:Refresh](GUI/ReagentTracker.lua).

- **Reagent Watch panel applies the same color scheme** — green = in your bags, yellow = only in the guild bank, grey = nowhere. Same `+<N>` annotation pattern. Location: [GUI/ShoppingListTab.lua:FillReagentWatch](GUI/ShoppingListTab.lua).

- **`/togpm transmutedebug` now also runs the runtime augmentation up front** — so the diagnostic reflects post-refresh state, including any spellIds resolved via the new `GetSpellLink` fallback. Prints a confirmation line when new IDs were added. Location: [TOGProfessionMaster.lua:DumpTransmuteDiag](TOGProfessionMaster.lua).

---

## [v0.2.4] (2026-04-29) - Runtime-augmented transmute catalogue + extended transmutedebug

### Bug Fixes

- **Transmutes never showed up on the cooldown tab on Classic Era Anniversary (and any client whose actual spell IDs don't match `VANILLA_TRANSMUTES`)** — the static spell-ID catalogue in `Data/CooldownIds.lua` was the only thing `ScanCooldowns` consulted. If the alchemist's actual transmute spells used different spell IDs than the ones we hard-coded (a real condition on Anniversary, where the recipe DB shows transmutes with spellIds that aren't in our catalogue), `GetSpellCooldown` was called with the wrong IDs, the recipe-DB filter found zero matches, and nothing got stored. New `addon:RefreshTransmuteCatalogueFromRecipes()` walks `gdb.recipes[171]` for any recipe whose name contains "Transmute" and adds its `spellId` to `data.transmutes` at runtime. Idempotent, cheap, runs at the start of every `ScanCooldowns`. The catalogue self-heals against any client-specific or locale-specific ID variation, picks up newly-learned transmutes from guildmate broadcasts, and the rest of the cooldown chain (cooldown-tab grouping, transmute popup, mail integration) works as a side effect. Locations: [Data/CooldownIds.lua:RefreshTransmuteCatalogueFromRecipes](Data/CooldownIds.lua), [Scanner.lua:ScanCooldowns](Scanner.lua).

### Improvements

- **`/togpm transmutedebug` now also dumps the actual alchemy recipe DB and a spellbook walk** — v0.2.3's diagnostic only showed which transmutes matched our catalogue. If the catalogue was stale, the diagnostic showed all zeros without a way to tell *why*. v0.2.4 adds two more sections: (5) total alchemy recipes in `gdb.recipes[171]` for the local char with their actual `spellId` values (filtered to anything whose name contains "Transmute"), and (6) a full spellbook walk for any spell whose name contains "Transmute" with the spell ID the client is actually using. If section 6 prints IDs that aren't in the catalogue, the new runtime augmentation will pick them up automatically; it's still a useful triage signal. Location: [TOGProfessionMaster.lua:DumpTransmuteDiag](TOGProfessionMaster.lua).

---

## [v0.2.3] (2026-04-29) - /togpm transmutedebug diagnostic command

### New Features

- **`/togpm transmutedebug`** — one-shot diagnostic for the transmute-cooldown chain. Prints what the WoW API says is on cooldown, what's in the recipe DB for the local character, what `IsSpellKnown` says, and what's actually stored in `gdb.cooldowns`. No spell IDs to look up — just run it and paste the output. Useful for triaging "transmute isn't showing on the cooldown tab" reports without making the user dig up spell IDs. Location: [TOGProfessionMaster.lua:DumpTransmuteDiag](TOGProfessionMaster.lua).

---

## [v0.2.2] (2026-04-29) - Cumulative cooldown ID loading across expansions

### Bug Fixes

- **Transmute cooldowns from earlier expansions never showed up on Cata/MoP clients** — `Data/CooldownIds.lua:Build()` loaded transmute and cooldown spell IDs version-exclusively: only `CATA_TRANSMUTES` on Cata, only `WRATH_TRANSMUTES` on Wrath, etc. But spell IDs from earlier expansions stay valid on later clients — a Cata alchemist still has the 18 Wrath Eternal transmutes, the TBC primal transmutes, and the Vanilla element transmutes in their spellbook, all sharing the same 24-hour cooldown. Casting any one of them was invisible to our scan because we never iterated those IDs in `ScanCooldowns`. Symptom: Cata alchemist casts Eternal Fire to Water → cooldown tab shows nothing for them. Same root cause for non-transmute cooldowns (Mooncloth, Spellcloth, Icy Prism) on later-expansion clients. Fixed by changing `Build()` to load IDs cumulatively — the current expansion plus every earlier one. Doesn't change behavior on Classic Era (only Vanilla IDs load, same as before). Location: [Data/CooldownIds.lua:Build](Data/CooldownIds.lua).

---

## [v0.2.1] (2026-04-29) - v0.2.0 sync convergence fixes

### Bug Fixes

- **Cooldowns weren't syncing between peers — drill-down chain never fired** — `HashManager:HasContent` returned `false` for `guild:cooldowns` and `guild:accountchars` roll-up keys, on the (incorrect) reasoning that we don't directly serve roll-up data. But DeltaSync's `OnHashListReceived` gates offers on `hasContent(itemKey)` — peers with stale data wouldn't offer for the roll-up because `hasContent` said no, the broadcaster never received an offer for `guild:cooldowns`, `onSyncAccepted` never fired, and the subhashes drill-down never happened. Symptom: PC with 10 cooldowns broadcasting; PC with 3 cooldowns receiving the broadcast but never reporting back. Fixed by returning `true` for `guild:cooldowns` when we have any cooldowns in `gdb.cooldowns`, and similarly for `guild:accountchars`. We don't serve the roll-up *data* — the offer triggers `onSyncAccepted` which calls `BroadcastSubhashesToGuild`, sending the per-character sub-hash list. Location: [Modules/HashManager.lua:HasContent](Modules/HashManager.lua).

- **Idle peers never broadcast — protocol can't push to them** — v0.2.0's broadcasts only fire on event triggers (cooldown scan, recipe scan, login). With differential broadcasting, an idle peer's "no changes since last broadcast" results in a skipped send. Other peers never see the idle peer's hashes, so they never offer fresh data, so the idle peer never receives anything. The protocol doc specified a 10-minute periodic broadcast for exactly this case but the implementation only had event-driven broadcasts. Added a 10-minute repeating timer in `Scanner:Init` that resets `_lastBroadcastHashes = nil` and broadcasts the full L0 hash list (non-differential), guaranteeing every peer is on the wire at least every 10 minutes regardless of local activity. Location: [Scanner.lua:Init](Scanner.lua).

- **Cooldowns tab scroll bar always visible and extending ~2x the window height below the bottom edge** — `CooldownsTab:Draw` set the container's layout to `"List"`, but AceGUI's List layout doesn't honor `child.height == "fill"` — it only manages widths. Only the Flow layout reads `SetFullHeight(true)` and anchors the child's BOTTOM to the parent content. Without that anchor, the AceGUI ScrollFrame's outer frame grew unbounded past the window edge and the scrollbar grew with it. Fixed by switching the container layout from `"List"` to `"Flow"`. Toolbar, headers, and scroll all already had `SetFullWidth(true)`, so Flow stacks them vertically the same way List did — Flow just additionally constrains the scroll's height to fit the remaining space. Location: [GUI/CooldownsTab.lua:Draw](GUI/CooldownsTab.lua).

### How to Force Sync on Already-Stale Data

If you upgraded between PCs and one is missing data, the periodic tick will catch up within 10 minutes. To force immediate sync, run `/togpm forcebroadcast` on the **less-data** PC — that broadcasts its hashes, peers see the mismatch, peers offer, your PC fetches the subhashes and missing leaves, and merges within seconds.

---

## [v0.2.0] (2026-04-29) - Hash-then-fetch sync protocol, content-aware merge, relay-capable cooldowns + recipes

### Major Protocol Overhaul

- **Replaced full-payload broadcast with hash-then-fetch sync** — v0.1.x broadcast each peer's full ~30 KB profession + cooldown payload to the guild every 30 seconds, multiplied by every active broadcaster. v0.2.0 broadcasts a tiny ~600 B leaf-hash list per peer every 10 minutes (differential — only leaves whose content has changed). Peers compare hashes; on mismatch they whisper a short handshake; the chosen sender broadcasts only the differing leaf's data on the GUILD/BULK channel, where every peer with stale data merges for free. Steady-state guild traffic drops by orders of magnitude. See [docs/v0.2.0-protocol.md](docs/v0.2.0-protocol.md) for the full design. Locations: [Scanner.lua](Scanner.lua), [Modules/HashManager.lua](Modules/HashManager.lua).

- **Content-aware merge replaces destructive overwrite** — `OnGuildDataReceived` now merges per leaf type so anyone with cached data can serve it without risk of clobbering fresher data: cooldowns merge with `max(local.expiresAt, incoming.expiresAt)` per (charKey, spellId); recipe metadata merges richest-non-nil per field via the existing `mergeReagents` helper; crafter sets union-add for relayed payloads and wipe-then-re-add when the broadcaster claims an authoritative own-scan; account-char groups replace authoritatively for the broadcaster's own slot and union for relayed slots. Receiving from any peer always converges to the same state. Locations: [Scanner.lua:OnGuildDataReceived](Scanner.lua), [Scanner.lua:MergeRecipeMetaIntoGdb](Scanner.lua), [Scanner.lua:MergeCraftersIntoGdb](Scanner.lua).

- **Cooldowns and recipes now relay through any peer** — `HashManager:HasContent` returns true for any locally-cached leaf, not just owner-owned. If Alice's alchemist is offline, Bob's cached copy of `cooldown:Alice-Realm` can serve the leaf to Carol when she logs in. Recipe metadata + crafter membership relay similarly. Cooldown coverage no longer requires the data owner to be online. Location: [Modules/HashManager.lua:HasContent](Modules/HashManager.lua).

- **Hash + timestamp invariant: both immutable per data state** — Each leaf entry `{hash, updatedAt}` is a co-determined function of the data: both change atomically when content changes, both stay frozen otherwise. `updatedAt` is content-derived from `gdb.lastScan[charKey][scope]`, never `GetServerTime()` at a no-op site. The v0.1.x `HashManager:RebuildAll` re-stamped every leaf's `updatedAt` on every receive — even no-op merges — which was the root cause of the "stale relayer with high updatedAt suppresses fresh owner's offer" routing bug. Replaced with targeted `Invalidate*` helpers that no-op when the new tuple matches existing. Location: [Modules/HashManager.lua:setEntry](Modules/HashManager.lua).

### New Hash Leaf Taxonomy

Replaces v0.1.x's `cooldown:<charKey>` + `recipes:<profId>` + `guild:cooldowns` + `guild:recipes` with:

- `recipemeta:<profId>` — immutable recipe metadata for one profession (rare-change, bootstrap-only after first sync).
- `crafters:<profId>` — crafter membership map for one profession (frequent, deltas).
- `cooldown:<charKey>` — full cooldown bucket for one character.
- `accountchars:<charKey>` — alt group claimed by one broadcaster.
- `guild:cooldowns` and `guild:accountchars` — structured roll-ups over per-character leaves; broadcast at L0 with per-character leaves drilled-down on roll-up mismatch.

L0 broadcast carries 9 + 9 + 2 = 20 hashes × ~30 B per peer ≈ 600 B. Per-character leaves stay out of L0 to avoid 300-500-leaf broadcast bloat for large guilds.

### Channel Allocation

GUILD/BULK for hash list broadcasts and per-leaf data responses (high throughput, throttle-tolerant); WHISPER for handshake control messages only (offers, requests). Whisper throttling no longer constrains bulk transfer.

### Storage Changes

Two new top-level fields on each guild bucket; existing data is preserved verbatim:

- `gdb.accountChars[broadcasterKey] = { charKey, ... }` — per-broadcaster authoritative alt group. `gdb.altGroups` becomes a derived view rebuilt from this.
- `gdb.lastScan[charKey][scope]` — content-derived timestamps (where `scope` is a profId, `"cooldowns"`, or `"accountchars"`). HashManager reads these to compute leaf `updatedAt`.

### Wire Format

Bumped DeltaSync namespace `TOGPmv1` → `TOGPmv2` to prevent v0.1.5 ↔ v0.2.0 cross-talk during rollout. v0.1.5 peers don't see v0.2.0 broadcasts and vice versa; once everyone upgrades, the v0.1.5 namespace dies.

Per-leaf payload format (`payload.leaves[itemKey] = { data, hash, updatedAt }`) carries content + the source's hash tuple. Multiple leaves can ride in one broadcast. Sub-hash drill-down responses (`payload.type = "subhashes"`) carry per-character hashes for one roll-up parent.

### Dependency Bump

Requires DeltaSync-1.0 MINOR>=9 (shipped in DeltaSync v2.0.3, 2026-04-29). The new offer condition (hash-mismatch instead of `updatedAt > peer's`) is required for the relay-capable sync model; older DeltaSync versions still load the addon but `Scanner:InitDeltaSync` refuses to enable sync and prints a clear error. Location: [Scanner.lua:InitDeltaSync](Scanner.lua).

### New Diagnostic Commands

- `/togpm dumphashes` — print the local L0 hash list (itemKey, hash, updatedAt) for cross-peer comparison.
- `/togpm dumpcooldowns [charKey]` — print stored cooldown bucket for a character (no arg = list every character with cooldowns).
- `/togpm forcebroadcast` — bypass the 10-min debounce and broadcast a full (non-differential) hash list immediately.

### Bug Fixes

- **Cooldowns tab letter (mail) icon wrapping under the cooldown name** — AceGUI Flow's wrap math `(framewidth + usedwidth > width)` is strict-greater, but in practice the mail icon was wrapping to a new row even when the inner widget widths summed exactly to col2's 456px. Reserved 12 px of slack in the `cdNameW` calculation so even a small rounding/padding discrepancy in any AceGUI Label widget can't push the row total past col2 width. Location: [GUI/CooldownsTab.lua:611-622](GUI/CooldownsTab.lua#L611-L622).

### Migration Notes

No existing data is destroyed. On first v0.2.0 load `gdb.accountChars` and `gdb.lastScan` initialize empty and populate as scans run + broadcasts arrive. `gdb.altGroups` is rebuilt from `gdb.accountChars` whenever it changes. Old `recipes:<profId>` hash entries become unused garbage in `gdb.hashes` and can be cleaned up in a future version. Existing recipes, cooldowns, and skill ranks remain usable through the merge.

---

## [v0.1.5] (2026-04-29) - Transmute cooldowns, reagent itemId capture, non-destructive merge, Reagent Tracker bag-vs-bank fix

### Bug Fixes

- **Transmute cooldown was detected but never stored — Cooldowns tab showed nothing while the recipe still appeared in the Browser tab** — `Scanner:ScanCooldowns` ran two loops: the first found the active transmute via `GetSpellCooldown`, the second wrote the expiry into `gdb.cooldowns[charKey]`. Both branches of the second loop (active-CD store and Ready seed) were gated on `IsSpellKnown(spellId, false)`. On Classic Era that call returns `false` for transmute spell IDs (documented in [docs/bugs.md DATA-004](docs/bugs.md#L51) — same root cause that bit the upstream ProfessionMaster fork), so `transmuteExpiry` was computed correctly but immediately discarded — the recipe still appeared in `gdb.recipes` from the trade-skill scan, but no cooldown row ever materialised. Fixed by deriving "known transmutes" from `gdb.recipes[171]` (alchemy recipes carry `spellId` from the spellbook scan via `BuildSpellNameCache`) and force-including the spell ID that was actually found on cooldown so the active CD shows even on first login before any trade-skill window has been opened. `IsSpellKnown` is kept as a third fallback path for any client where it does work. Location: [Scanner.lua:731-781](Scanner.lua#L731-L781).

- **Reagent `[Bank]` button and Reagent Tracker silently broken because reagent `itemLink`s were nil** — `GetTradeSkillReagentItemLink` and `GetCraftReagentItemLink` return `nil` on Classic Era for reagents that aren't in the local item cache (e.g. items the player has never owned), even though the equivalent tooltip APIs `SetTradeSkillItem(i, r)` / `SetCraftItem(i, r)` work fine. With no link captured, the bank-stock check in [BrowserTab.lua](GUI/BrowserTab.lua) (drilldown panel + shopping-list expansion) and the Reagent Tracker's `BuildReagentList` ([GUI/ReagentTracker.lua:54](GUI/ReagentTracker.lua#L54)) had no item ID to key off and either hid the row entirely (Reagent Tracker) or skipped the `[Bank]` button (drilldown). Fixed by routing every reagent through a hidden `GameTooltip` scraper (`SetTradeSkillItem` / `SetCraftItem` → `GetItem()`) when the link API returns nil, and by also resolving `itemId` directly via `GetItemInfoInstant(name)` as a third-tier fallback for items that happen to be cached. Both fields are now stored on every reagent. Locations: [Scanner.lua:467-491](Scanner.lua#L467-L491) (TradeSkill), [Scanner.lua:631-655](Scanner.lua#L631-L655) (Craft).

- **One peer with the broken reagent-link API would wipe the rich reagent data guild-wide** — `Scanner:MergeRecipesIntoGdb` was overwriting `existing.reagents` wholesale on every receive: `if rd[6] ~= nil then existing.reagents = asTable(rd[6]) end`. If a peer with `GetTradeSkillReagentItemLink` returning nil broadcast their version of a recipe, every receiver's previously-rich reagent table (with itemLink + itemId populated) got replaced by name+count-only entries — silently breaking the bank lookup, reagent tracker, and tooltip popups for everyone. Replaced with a non-destructive `mergeReagents` that matches incoming entries to existing ones by reagent name and preserves `itemLink` / `itemId` whenever the incoming payload lacks them. Location: [Scanner.lua:580-636](Scanner.lua#L580-L636).

- **Reagent Tracker counted guild bank stock as if it were in your bags — "0 in bags, 945 in bank" displayed as `945/30` green** — `RT:Refresh` set `have = bagCount + bankCount`, so a reagent sitting in TOGBankClassic's bank was indistinguishable from one in your character's bags for satisfaction display. Bank stock is still surfaced separately by the `[Bank]` button on each row (only shown when stock > 0), so collapsing it into `have` was double-signalling. Fixed by setting `have = GetPlayerBagCount(item.id)` only. The colour code (green/yellow/red) now reflects what you actually have on your character; the `[Bank]` button signals that more is available via guild-bank request. Location: [GUI/ReagentTracker.lua:146-149](GUI/ReagentTracker.lua#L146-L149).

### Improvements

- **Login-time reagent backfill** — `Scanner:BackfillReagentItemIds` runs on `PLAYER_ENTERING_WORLD` (3 s after PEW so guild + realm context are stable), walks every recipe's reagent table, and resolves `itemId` from `itemLink` (parse) or `GetItemInfoInstant(name)` for any reagent missing both. Best-effort: items still uncached on this character can't be resolved at login, but they get filled in on the next trade-skill scan via the new tooltip scraper. Location: [Scanner.lua:856-898](Scanner.lua#L856-L898).

- **`BrowserTab` reagent rendering tolerant of missing links** — Two new helpers `ResolveReagentItemId(r)` and `ResolveReagentItemLink(r)` lazy-resolve and cache item identity on each reagent table, so renderers transparently use whichever data is available. The detail-panel reagent row falls back to `GameTooltip:SetItemByID(rItemId)` when `itemLink` is nil, and the bank-stock check keys off the resolved `itemId` rather than only `itemLink`. Location: [GUI/BrowserTab.lua:45-79](GUI/BrowserTab.lua#L45-L79).

- **New diagnostic commands** — `/togpm dumprecipe <name>` prints a recipe's stored fields and full reagent table to chat (used to diagnose the missing-itemLink bug above). `/togpm backfill` runs the reagent backfill on demand and prints `checked=N fixed=N missed=N`. Locations: [TOGProfessionMaster.lua:140-141](TOGProfessionMaster.lua#L140-L141), [TOGProfessionMaster.lua:377-419](TOGProfessionMaster.lua#L377-L419).

---

## [v0.1.4] (2026-04-28) - Hand DeltaSync our AceAddon so sync goes through AceCommQueue

### Bug Fixes

- **`aceComm=false` in `/togpm status` — sync was bypassing AceCommQueue throttling** — When the v0.1.1 externalization moved DeltaSync out of `libs/`, the new external library expects the host addon to pass its AceAddon instance into `Initialize({ aceAddon = ... })`. Without it, DeltaSync falls back to raw `C_ChatInfo.SendAddonMessage` instead of routing through `self.aceAddon:SendCommMessage` — so chunked payloads aren't throttled by AceCommQueue-1.0 and can interleave + CRC-fail silently under sync load. The Scanner's `Initialize` call was missing this key entirely. Fixed by passing `aceAddon = addon.lib` (the AceAddon-3.0 instance with AceCommQueue already embedded onto it at [TOGProfessionMaster.lua:46](TOGProfessionMaster.lua#L46)). After this fix, `/togpm status` reports `aceComm=true` and chunked sync should be reliable. Location: [Scanner.lua:87-93](Scanner.lua#L87-L93).

---

## [v0.1.3] (2026-04-28) - GuildCache consolidation, "You (Alt)" disambiguation, sync-log datestamp

### Improvements

- **`LibGuildRoster-1.0` removed; all guild-roster work now goes through `GuildCache-1.0`** — Deleted the embedded `libs/LibGuildRoster-1.0/` folder (~300 lines) and rewired the `OnMemberOnline` crafter-alert callback at [TOGProfessionMaster.lua:179](TOGProfessionMaster.lua#L179) to register on `LibStub("GuildCache-1.0")` instead. GuildCache-1.0 (bundled inside the standalone DeltaSync addon, MINOR ≥ 2) is now a true superset: query API (`IsPlayerOnline`, `IsInGuild`, `GetOnlineGuildMembers`, `NormalizeName`, `GetNormalizedPlayer`) plus CallbackHandler-1.0 transition events (`OnMemberOnline`, `OnMemberOffline`, `OnMemberJoined`, `OnMemberLeft`, `OnRosterReady`, `OnRosterUpdated`) plus real-time `CHAT_MSG_SYSTEM` parsing plus login-race retry. One library, one source of truth. Requires the `DeltaSync` addon at a build that ships GuildCache-1.0 MINOR=2 (already a hard `## Dependencies` since v0.1.1). Locations: all five `*.toc` files, [TOGProfessionMaster.lua](TOGProfessionMaster.lua), [CLAUDE.md](CLAUDE.md), [docs/FEATURES.md](docs/FEATURES.md), [.luarc.json](.luarc.json).

- **Sync log entries now show full date+time, not just time** — `[14:23:11]` was useful for "what just happened" but not for "did this sync happen today or yesterday?" Switched the format string in [GUI/Settings.lua:317](GUI/Settings.lua#L317) from `"%H:%M:%S"` to `"%Y-%m-%d %H:%M:%S"`. The underlying `e.ts` (UNIX epoch seconds set at `time()`) didn't need any data change.

- **"You" disambiguation when several own alts appear in the same list** — In the Cooldowns tab and the Browser tab's recipe-row crafter list, every one of your characters used to render as a single "You" label. With ten alts that meant ten rows all called "You" — useful for color-coding, useless for telling the alts apart. Now the currently-logged-in character still shows `You`, and every other own alt shows `You (AltName)` (short name without realm). The Browser tab also expands the previously-consolidated single "You" entry into one entry per own crafter so each alt that can craft a given recipe is listed individually. Locations: [GUI/CooldownsTab.lua:550-557](GUI/CooldownsTab.lua#L550-L557), [GUI/BrowserTab.lua:127-172](GUI/BrowserTab.lua#L127-L172).

### Bug Fixes

- **`/togpm status` was silently hiding the online-roster section** — `PrintStatus` runs as `function addon:PrintStatus()` (so `self` is `addon`), but the GuildCache handle is stashed on `Scanner.GuildCache`. The diagnostic read `self.GuildCache` (always nil), the `if GuildCache then` block silently skipped, and the user saw two `----` separators with nothing between them — easy to misread as "0 people online." Fixed by reaching across to `Scanner.GuildCache` explicitly. Location: [Scanner.lua:289](Scanner.lua#L289).

- **`/togpm status` showed `AceComm=nil  AceCommQueue=nil` after the v0.1.1 DeltaSync externalization** — The external DeltaSync no longer exposes `useAceComm` / `useAceCommQueue` as direct fields on the lib handle; that data moved into `DS:GetCommStats()`. Replaced the stale field reads with `aceComm/registered/p2p/guildCache` line built from `GetCommStats()` plus an explicit `Scanner.GuildCache ~= nil` check so it's obvious at a glance whether the GuildCache library actually loaded. Location: [Scanner.lua:246-253](Scanner.lua#L246-L253).

---

## [v0.1.2] (2026-04-28) - Type-guard for malformed recipe wire data

### Bug Fixes

- **Browser tab crashed with `attempt to call method 'match' (a nil value)` on opening** — Six call sites in [GUI/BrowserTab.lua](GUI/BrowserTab.lua) (the recipe-row renderer at line 1466, the shopping-list color line at 594, two tooltip `SetHyperlink` paths at 909/940, and the detail-pane title/header-link block at 1199/1203) called `:match` / `:find` on `entry.itemLink` (and `entry.recipeLink`) after a plain truthy check. If any peer's wire payload landed a non-string at position `[5]` or `[7]` of a recipe array, the merged `gdb.recipes[*][*].itemLink` became non-string, the truthy check passed, and the method call crashed the UI. All six sites now gate on `type(entry.itemLink) == "string"`. Belt-and-suspenders type-guard added at the merge site in [Scanner.lua:530](Scanner.lua#L530) so future malformed wire data is coerced to `nil` instead of being stored as-is — `asString(rd[5])` for `itemLink`, `asTable(rd[6])` for `reagents`, `asString(rd[7])` for `recipeLink`.

---

## [v0.1.1] (2026-04-28) - DeltaSync externalized as a standalone addon

### Improvements

- **DeltaSync-1.0 is now an external dependency, not an embedded copy** — Removed the entire `libs/DeltaSync-1.0/` folder (DeltaSync.lua, GuildCache.lua, DeltaOperations.lua, P2PSession.lua) and switched to loading `DeltaSync-1.0` from the standalone `DeltaSync` addon via `LibStub`. This is the same pattern TOGPM already uses for `AceCommQueue-1.0` and `VersionCheck-1.0`. The benefit: when multiple addons consume DeltaSync, LibStub picks one shared copy at the highest MINOR instead of each addon shipping its own fork — exactly the conflict that the v0.1.0 mod 7 convergence was working around. The standalone DeltaSync also includes a newer `GuildCache-1.0` library and an optional `DeltaSyncChannel.lua` transport (TOGPM doesn't use either directly). Locations: all five `*.toc` files, `.pkgmeta`.

- **Dependency declaration updated everywhere it lives** — `## Dependencies` in `TOGProfessionMaster.toc`, `_TBC.toc`, `_Wrath.toc`, `_Cata.toc`, and `_Mists.toc` now lists `DeltaSync` alongside `Ace3`, `AceCommQueue-1.0`, and `VersionCheck-1.0`. `.pkgmeta` `required-dependencies` adds `deltasync` so CurseForge enforces installation. The 4 `libs\DeltaSync-1.0\*.lua` lines are gone from every TOC.

- **Roster helpers re-routed through the new `GuildCache-1.0` LibStub handle** — In the embedded copy, `GetOnlineGuildMembers`, `NormalizeName`, `GetNormalizedPlayer`, `IsInGuild`, and `IsPlayerOnline` were registered onto the `DeltaSync-1.0` LibStub handle itself (the embedded `GuildCache.lua` declared `local MAJOR = "DeltaSync-1.0"`). The external lib promotes GuildCache to its own LibStub library (`MAJOR = "GuildCache-1.0"`) bundled inside the DeltaSync addon. Scanner now resolves `LibStub("GuildCache-1.0", true)` alongside DeltaSync and stashes it as `Scanner.GuildCache`; all call sites in [Scanner.lua](Scanner.lua), [Modules/HashManager.lua](Modules/HashManager.lua), [Tooltip.lua](Tooltip.lua), [GUI/BrowserTab.lua](GUI/BrowserTab.lua), and [GUI/CooldownsTab.lua](GUI/CooldownsTab.lua) were updated to call through the new handle. Wire format and the rest of the DeltaSync public surface (`Initialize`, `InitP2P`, `BroadcastData`, `RequestData`, `SendData`, `SerializeData`, `ComputeHash`, `ComputeStructuredHash`, etc.) are unchanged.

### Breaking Changes

- **Users must install the standalone `DeltaSync` addon** — Without it, TOGPM still loads (the `LibStub("DeltaSync-1.0", true)` call uses the silent variant), but guild sync silently disables and you'll see "DeltaSync-1.0 not found — guild sync disabled" in the debug log. CurseForge will prompt for the dependency automatically once the v0.1.1 release ships with the updated `.pkgmeta`. Manual installs need to grab `DeltaSync` separately.

---

## [v0.1.0] (2026-04-19) - DeltaSync-1.0 mod 7 convergence

### New Features

- **DeltaSync-1.0 bumped to MINOR=7, merging the TOGPM (mod 2) and PersonalShopper (mod 6) forks into a single shared library** — Previously each addon shipped an incompatible fork at the same `DeltaSync-1.0` MAJOR. LibStub always loaded whichever had the higher MINOR (PS mod 6), so TOGPM's P2P calls into a lib that didn't have them — forcing users to disable one addon. Mod 7 is the superset: kept PS mod 6's `NormalizeSender`, host-supplied `self.aceAddon` model, CHANNEL-distribution hooks, snifferFrame, and `DebugStatus`; ported in TOGPM mod 2's OFFER/HANDSHAKE channel types, `OnComm_OFFER`/`OnComm_HANDSHAKE` handlers, `BroadcastItemHashes`/`SendHashOffer`/`SendHandshake`/`InitP2P` public API, and CRC+stop-marker wire format (`SerializeWithChecksum`/`DeserializeWithChecksum`) with a legacy AceSerializer-only fallback so old mod 2 messages still decode. GuildCache hooks (`GetNormalizedPlayer`, `NormalizeName`, `guildRoster` whisper-offline guard) are soft deps guarded by presence checks so PS can run without `GuildCache.lua`. Location: `libs/DeltaSync-1.0/DeltaSync.lua`.

### Improvements

- **DeltaSync no longer embeds Ace libraries into its own `lib` object** — Mod 2 called `AceSerializer:Embed(lib)` and `AceCommQueue:Embed(lib)` at load time, which coupled DeltaSync to Ace's MINOR upgrades and duplicated methods the host addon already had. Mod 7 references `AceSerializer-3.0` via `LibStub(...)` at call-time inside `SerializeWithChecksum`/`DeserializeWithChecksum` (cached in a file-local upvalue), and delegates throttling to the host addon's own `SendCommMessage`. The library is now a pure consumer of Ace via LibStub, never an embedder. Location: `libs/DeltaSync-1.0/DeltaSync.lua`.

- **AceCommQueue throttling moved from the library to the host addon** — Because DeltaSync mod 7 calls `self.aceAddon:SendCommMessage(...)` instead of its own `lib:SendCommMessage`, the wrap target has to be on the host addon. Added `LibStub("AceCommQueue-1.0"):Embed(Ace)` immediately after `NewAddon(...)` so every DeltaSync send from TOGPM is still queued and throttled — preventing CRC corruption from chunk interleaving under sync load. `## Dependencies: AceCommQueue-1.0` was already listed in every TOC, so no new runtime deps. Location: `TOGProfessionMaster.lua`.

### Breaking Changes

- **Wire format changed for existing TOGPM users on mod 2** — The merged mod 7 format is still AceSerializer + CRC + stop-marker (same as mod 2), but `OnComm_*` receive paths now normalize sender names via `NormalizeSender` and route through the new checksum helpers. Mod 2 ↔ mod 7 messages remain decodable via the legacy fallback in `DeserializeWithChecksum`. No action required for existing users.

---

## [v0.0.17] (2026-04-19) - Global `[TOGPM]` Tooltip & Bank Button Fix

### New Features

- **`[TOGPM]` line on every item tooltip** — Hovering any crafted item anywhere in the game (bags, AH, loot, merchant, chat links, comparison tooltips) now appends a single line at the bottom of the tooltip: `[TOGPM] name1, name2, ...` showing every guildmate (and your own alts) who can craft it. Online names are white, offline are grey. A blank row separates it from the item's own info. Works across all supported clients via `TooltipDataProcessor` (MoP Classic+) or `OnTooltipSetItem`/`OnTooltipCleared` (Vanilla → Cata Classic) on GameTooltip, ItemRefTooltip, and the three ShoppingTooltips. Location: `Tooltip.lua`.

### Bug Fixes

- **Tooltip crafter feature silently disabled since day one** — `AceHook-3.0` was never listed in the `NewAddon` mixins, so `Ace.HookScript` was nil and `Tooltip.lua` early-returned on load. The global tooltip hook never ran in the addon's lifetime. Fixed by adding `AceHook-3.0` to the mixin list. Location: `TOGProfessionMaster.lua`.

- **`FindCrafters` traversing the wrong schema** — Walked `gdb.guildData[charKey].professions[].recipes[].craftedItemId`, which only exists in pre-migration SavedVariables. Rewritten to walk `gdb.recipes[profId][recipeId]` where `recipeId` IS the crafted item ID when `not rd.isSpell`, collecting charKeys from `rd.crafters`. Location: `Tooltip.lua`.

- **`[Bank]` button showing on every recipe row** — The recipe-row bank button was iterating `entry.reagents` and lighting up whenever *any* reagent had bank stock, so ~every row got a button that requested the wrong thing (e.g. Barbaric Belt asked for Leather). Replaced with a single check on `entry.id` so the button only appears when the crafted item itself is in bank stock, and the request dialog receives the crafted item's name/link. Suppressed entirely for enchants (no craftable item). Location: `GUI/BrowserTab.lua`.

- **Custom recipe tooltip missing the `[TOGPM]` line** — The BrowserTab reagent-list tooltip path builds its content manually with `ClearLines()` + `AddLine()`, bypassing all tooltip hooks. Added an explicit `addon.Tooltip.AppendCrafters(GameTooltip, entry.id)` call before `Show()` in that path. Location: `GUI/BrowserTab.lua`.

### Improvements

- **`PROF_NAMES` lookup promoted to addon namespace** — `_PROF_NAMES` was file-local in `TOGProfessionMaster.lua`, which prevented `Tooltip.lua` from showing profession names. Exposed as `addon.PROF_NAMES`. Location: `TOGProfessionMaster.lua`.

- **`AppendCrafters` exposed for explicit callers** — BrowserTab's custom tooltip path bypasses hooks, so `AppendCrafters` is now assigned to `addon.Tooltip.AppendCrafters` and callable directly. A per-tooltip `_togpmAppended` flag prevents the post-hook from double-adding when the custom path also fires a subsequent `Show()`. Location: `Tooltip.lua`.

- **Blank-line separator embedded via `|n`** — Two-line approach (`AddLine(" ")` + `AddLine("[TOGPM]...")`) was being reordered by the tooltip's internal build, landing at the top instead of the bottom. Switched to a single `AddLine("|n[TOGPM]...")` so the blank row can't be repositioned. Location: `Tooltip.lua`.

- **`.luarc.json` globals** — Added `TooltipDataProcessor` and `Enum` so the LSP stops warning on the MoP Classic+ branch. Location: `.luarc.json`.

- **Shopping list tooltips use the smart anchor helper** — Three `OnEnter` callbacks in `GUI/ShoppingListTab.lua` were hardcoding `GameTooltip:SetOwner(frame, "ANCHOR_TOPRIGHT")`, which clipped off-screen when the window was near the top or right edge. Swapped for `addon.Tooltip.Owner(frame)` so the tooltip anchors above or below based on which half of the screen the widget is in. Location: `GUI/ShoppingListTab.lua`.

- **Help tooltip rewritten for the current UI** — Browser and Cooldowns help blocks were written before the master-detail layout, the `!` alert toggle, and the global `[TOGPM]` tooltip line existed, and the `[Bank]` description was stale after the v0.0.17 scoping fix. Rewrote both blocks with current section layout (Filters / Shopping list / Recipe area / Detail area / Everywhere else on Browser; Columns / Row actions / Controls on Cooldowns), consolidated sub-bullets into wrap-friendly paragraphs, and added `GameTooltip:SetMinimumWidth(480)` so the tooltip lays out wide and short instead of tall and narrow. Location: `GUI/MainWindow.lua`.

- **Help-icon tooltip anchor kept as `ANCHOR_TOP`** — The help icon lives in a fixed position at the bottom-right of the main window, so centered-above reads better than the helper's TOPLEFT/BOTTOMLEFT picks. Left the raw `SetOwner` in place and added a comment so it isn't "fixed" back to the helper later. Location: `GUI/MainWindow.lua`.

- **Transmute cooldown scan simplified** — The transmute branch of `ScanCooldowns` had a fragile cross-addon dependency on the global `GetCooldownTimestamp`, which is defined by the separate **ProfessionCooldown** addon (not by WoW). When ProfessionCooldown wasn't loaded, we fell back to `GetSpellCooldown`; when it was loaded, we took a different code path that could behave differently. Removed the `GetCooldownTimestamp` branch entirely so the scan uses `GetSpellCooldown` on every client, matching the simpler pattern known to work in production. Location: `Scanner.lua`.

- **`[Bank]` button added to the transmute popup** — When you click a transmute group row in the Cooldowns tab, the popup lists each individual transmute with its reagent and a Mail icon. It was missing the `[Bank]` button that the main cooldown rows have. Added it (visible only when TOGBankClassic has stock of that specific reagent), wired to the same `addon.Bank.ShowRequestDialog` as the main rows. Widened the popup from 340 → 400 px to fit. Location: `GUI/CooldownsTab.lua`.

---

## [v0.0.16] (2026-04-19) - Enchanting Tooltip Fixes & Crafter Alerts

### New Features

- **Crafter online alerts** — When a guild member who can craft an item on your shopping list comes online, a chat message is printed and (unless suppressed) a sound plays and the screen flashes gold. Each shopping list row has a `!` toggle button (gray = off, gold = on) to arm alerts per recipe. Alt-group awareness: if the online player is an alt of a crafter, the alert still fires with an "(alt of X)" note. Three settings in ESC → Options → TOG Profession Master → Crafter Alerts: master on/off toggle, suppress sound & flash, suppress on login (default on to avoid the login burst). Location: `TOGProfessionMaster.lua`, `GUI/BrowserTab.lua`, `GUI/Settings.lua`.

### Bug Fixes

- **Enchanting tooltip showing wrong item** — On Vanilla Classic Era, enchanting recipes scanned via the Craft frame stored only name and icon (no `isSpell`, no reagents). The tooltip fallback chain would reach the last `else` branch and call `SetHyperlink("item:" .. spellId)`, resolving the enchant spell ID to a random item like "Sentinel's Leather Pants". Fixed by capturing reagents from the Craft frame (`GetCraftNumReagents`/`GetCraftReagentInfo`/`GetCraftReagentItemLink`) and setting `isSpell = true` so the data format matches the TradeSkill path. Location: `Scanner.lua`.

- **Enchanting tooltip not showing reagent list** — The Professions tab tooltip priority checked `recipeLink` before reagents, but enchanting stores an `enchant:SPELLID` link there (not a displayable item link). Added `|Hitem:` guards on `recipeLink` and `itemLink` usage, and moved the `spellId` fallback to after the reagent branch so enchanting now shows the same reagent-list tooltip as leatherworking. Location: `GUI/BrowserTab.lua`.

- **Shopping list alert toggle always staying enabled** — The `!` button on shopping list rows used `cur and nil or true` to toggle, which always evaluates to `true` in Lua because `nil` is falsy. Replaced with an explicit if/else. Location: `GUI/BrowserTab.lua`.

### Improvements

- **VersionCheck-1.0 version field wired correctly** — `Ace.Version` was nil, so VersionCheck-1.0 fell back to `GetAddOnMetadata` to read the version string. Fixed by setting `self.Version = addon.Version` on the Ace object in `OnInitialize` before calling `VC:Enable(self)`, so the library reads the version directly without the fallback. Location: `TOGProfessionMaster.lua`.

---

## [v0.0.15] (2026-04-19) - Reagent Tracker & Professions Tab Master-Detail Layout

### New Features

- **Reagent Tracker window** — Standalone floating window (no backdrop or border) opened by right-clicking the minimap button or `/togpm reagents`. Consolidates every reagent across all shopping list entries (e.g. 1 Runecloth from one recipe + 10 from another = 11 required). Each row shows the item icon, name coloured by item rarity, a have/need count (green = satisfied, yellow = partial, red = none), and a `[Bank]` button when a TOGBankClassic banker alt has stock. "Have" is live player bags + all banker alt stock via `TOGBankClassic_Guild`. Window position is saved per character. Refreshes automatically on `BAG_UPDATE` and whenever the shopping list changes. Location: `GUI/ReagentTracker.lua`.

- **Master-detail split layout in Professions tab** — The floating recipe popup is replaced by a persistent right-side detail panel (268 px wide) inline in the Professions tab. Clicking any recipe row populates the panel without opening a separate window. The panel shows: recipe icon + name (hover for item tooltip, shift-click to insert link), right-justified shopping list qty controls (`−` qty `+` `×`), per-reagent `[Bank]` buttons, and full crafter list with right-click-to-whisper. Location: `GUI/BrowserTab.lua`.

- **`[Bank]` button in recipe list rows** — Each left-column recipe row now shows a `[Bank]` button when any reagent is in TOGBankClassic stock. Recipe name column widened from 150 to 160 px; crafter column narrowed to RIGHT−56 to accommodate. Location: `GUI/BrowserTab.lua` `BuildPool()`, `UpdateVirtualRows()`.

### Bug Fixes

- **Bank buttons missing for ~5 minutes after login** — `TOGBankClassic_Guild.Info` is `nil` until `GUILD_RANKS_UPDATE` fires. Fixed by registering a one-shot event watcher in `FillList()` that triggers a deferred refresh of the recipe list, detail panel, and shopping list section once bank data is ready. Location: `GUI/BrowserTab.lua`.

- **ESC proxy cleanup** — Removed stale popup check from the ESC proxy `OnHide` handler; the recipe popup no longer exists as a floating frame. Location: `GUI/MainWindow.lua`.

---

## [v0.0.14] (2026-04-19) - Restore BrowserTab, CooldownsTab, MainWindow & Compat Work

### Bug Fixes

- **Restored Apr 18 evening work** — A version-sync script bug was self-copying the wrong directory, silently discarding an evening's worth of changes. Recovered and recommitted: BrowserTab virtual scroll pool, CooldownsTab group/transmute popup, MainWindow ESC proxy wiring, and Compat API shims. Location: `GUI/BrowserTab.lua`, `GUI/CooldownsTab.lua`, `GUI/MainWindow.lua`, `Compat.lua`.

- **Version-sync script self-copy bug** — The `wow-version-replication.ps1` sync script was incorrectly including itself in the source glob, causing it to overwrite the destination copy with stale content. Fixed source path exclusion. Location: `.vscode/tasks.json`.

---

## [v0.0.13] (2026-04-18) - P2P Sync, Transmute Scan & Version Check Command

### Bug Fixes

- **P2P sync reliability** — Multiple DeltaSync handshake and delta-apply edge cases fixed: hash mismatches on first contact, offer/response sequencing under concurrent peers, and stale session state after a guild member relogged. Location: `libs/DeltaSync-1.0/`.

- **Transmute cooldown scan** — Transmute spell IDs were scanned against the wrong API path on some client builds, causing all transmutes to report as "Ready" immediately after use. Scanner now validates expiry against `GetSpellCooldown` with a 30-day sanity cap. Location: `Scanner.lua`.

- **`/togpm version` command** — Added `version` subcommand; prints the running addon version and broadcasts a version check request to online guildmates. Location: `TOGProfessionMaster.lua`.

---

## [v0.0.12] (2026-04-17) - BAG_UPDATE Storm, Guild Key Migration & Online Display Fixes

### Bug Fixes

- **`BAG_UPDATE_COOLDOWN` broadcast storm** — Every bag slot change was triggering a full guild broadcast. Added a 30-second coalescing debounce so rapid inventory changes collapse into a single send. Location: `Scanner.lua`.

- **Guild key migration** — Characters whose data was stored under the old `Faction-Realm-GuildName` key were invisible after the key format change in v0.0.11. Added a one-time migration pass on `OnEnable` that moves existing entries to the new `Faction-GuildName` key. Location: `Scanner.lua`.

- **Alt online display** — When a crafter's main was offline but an alt on the same account was online, the alt's name was not being shown in the crafter column. Fixed display logic to show `AltName (CrafterName)` format when the online alt is detected. Location: `GUI/BrowserTab.lua`.

---

## [v0.0.11] (2026-04-17) - Debug Timestamps & Guild Key Format Refactor

### Improvements

- **HH:MM:SS timestamps on debug output** — All `addon:DebugPrint()` calls now prefix output with the current wall-clock time, making it easier to correlate debug lines with in-game events. Location: `TOGProfessionMaster.lua`.

### Internal

- **Guild key format changed** — Guild DB key changed from `Faction-Realm-GuildName` to `Faction-GuildName`. Realm is intentionally omitted so connected-realm clusters share a single key regardless of which realm a member appears on. Location: `Scanner.lua`, `TOGProfessionMaster.lua`.

---

## [v0.0.10] (2026-04-17) - Mining Profession & Reagent Wire Payload

### New Features

- **Mining added to profession browser** — Mining (profession ID 186) added to the profession filter dropdown and static profession list. Location: `GUI/BrowserTab.lua`.

### Bug Fixes

- **Reagent data missing for guild peers** — `itemLink` and `reagents` arrays were not included in the DeltaSync wire payload, so recipients could not show item tooltips or reagent details for recipes learned by guildmates. Both fields now serialized and merged on receipt. Location: `Scanner.lua`.

---

## [v0.0.9] (2026-04-17) - Alt Detection & Account Character Tracking

### New Features

- **Alt detection** — Characters on the same account are now detected and linked. Own characters are shown as `You` (brand-coloured) in the crafter list and are sorted first. When a crafter's main is offline but a known alt is online, the crafter column displays `OnlineAlt (CrafterName)`. Location: `GUI/BrowserTab.lua`, `Scanner.lua`.

### Bug Fixes

- **`accountChars` registration timing** — Account character list was being registered in `OnInitialize`, before `PLAYER_ENTERING_WORLD` had fired and guild data was available. Moved to `PLAYER_ENTERING_WORLD` to ensure the roster is populated before alt matching runs. Location: `TOGProfessionMaster.lua`.

---

## [v0.0.8] (2026-04-17) - Connected-Realm Sender Normalization & Broadcast Storm Fix

### Bug Fixes

- **Connected-realm sender names not normalized** — Guild members appearing on connected realms were stored under their raw `Name-ConnectedRealm` key instead of the canonical normalized realm, creating duplicate entries and breaking online-status detection. All incoming sync messages now pass through `GetNormalizedRealmName()` before storage. Location: `Scanner.lua`.

- **Sync broadcast storm from cross-realm cluster members** — Receiving a sync payload from a cross-realm cluster member was triggering a re-broadcast of the full dataset back to the guild, causing exponential message traffic. Fixed by gating re-broadcast on a "data changed" flag rather than "data received". Location: `Scanner.lua`.

---

## [v0.0.7] (2026-04-17) - AceComm Sync Fixes

### Bug Fixes

- **AceComm handler signature mismatch** — The registered `OnCommReceived` handler had an incorrect parameter order (`prefix, message, channel, sender` vs the actual AceComm dispatch of `prefix, message, distribution, sender`), silently discarding all incoming sync messages. Corrected signature. Location: `Scanner.lua`.

- **AceComm handler parameter shift** — A secondary handler registration was using a closure that shifted all parameters by one, causing the sender field to be read as the channel and vice versa. Fixed parameter binding. Location: `Scanner.lua`.

- **Broken sort indicator on Cooldowns tab headers** — Column header sort arrow textures were referencing a path that doesn't exist on Classic Era, leaving a broken texture visible at all times. Removed the sort indicator until a valid asset is identified. Location: `GUI/CooldownsTab.lua`.

---

## [v0.0.6] (2026-04-17) - HashManager & DeltaSync Stability

### New Features

- **HashManager hierarchical hash system** — New `Modules/HashManager.lua` implements a Merkle-style hash cache: per-member cooldown leaf hashes, per-profession recipe leaf hashes, and guild-level roll-ups (`guild:cooldowns`, `guild:recipes`). DeltaSync uses these hashes to skip transfers when both peers already agree. Location: `Modules/HashManager.lua`, `Scanner.lua`.

### Bug Fixes

- **DeltaSync `Serialize` nil on early send** — AceSerializer-3.0 was being embedded inside `Initialize()`, so any send that fired before `Initialize` completed caused `attempt to call Serialize (nil)`. Moved library embedding to load time. Location: `libs/DeltaSync-1.0/DeltaSync.lua`.

- **`BroadcastItemHashes` nil guard** — A startup timer could fire before the P2P session was fully constructed, causing a nil-access crash in `BroadcastItemHashes`. Added existence guard. Location: `Scanner.lua`.

---

## [v0.0.5] (2026-04-17) - Cooldowns Tab UI Polish

### Improvements

- **Cooldowns row layout** — Fixed column width calculations so character name, cooldown name, reagent, and time-left columns no longer overlap at narrow window widths. Sort arrow positioning corrected. Location: `GUI/CooldownsTab.lua`.

- **Header tooltips and brand color** — Cooldowns tab column headers now show descriptive tooltips on hover and use the addon brand color (`FF8000`) for header text, matching the Professions tab style. Location: `GUI/CooldownsTab.lua`.

- **Header bleed fix** — Column header row was rendering 2 px outside the tab content frame at the bottom, causing a thin line of header background to bleed into the first data row. Fixed via explicit height clamp. Location: `GUI/CooldownsTab.lua`.

---

## [v0.0.4] (2026-04-17) - Package Metadata & TOC Fixes

### Bug Fixes

- **Incorrect CurseForge `.pkgmeta` slugs** — External library slugs in `.pkgmeta` were pointing to wrong CurseForge project paths, preventing the packager from embedding Ace3 and companion libraries correctly on release builds. Location: `.pkgmeta`.

- **TOC interface version mismatches** — `TOGProfessionMaster_TBC.toc`, `_Wrath.toc`, `_Cata.toc`, and `_Mists.toc` had incorrect `## Interface:` values that caused the client to flag the addon as out-of-date on those versions. Corrected to the appropriate build numbers. Location: all `.toc` files.

### Internal

- Added `.gitignore` entries for legacy and copyright-encumbered source files that must not be committed to the public repository.

---

## [v0.0.3] (2026-04-16) - Recipe Browser Tooltip Overhaul

### New Features

- **Rich recipe tooltips** — Hovering a recipe row in the Professions tab now shows a fully custom tooltip: profession name + recipe name header (WoW yellow), reagent list with quantities, and full item data (quality, stats, binding, flavor text) scraped from a hidden `GameTooltipTemplate` frame without triggering other addon hooks. Location: `GUI/BrowserTab.lua`, `Tooltip.lua`.

- **Crafter line in tooltips** — Tooltip footer lists all known crafters with the current player shown as gold `You` sorted first. Online crafters are shown in white; offline in grey. Location: `GUI/BrowserTab.lua`.

- **Centralized UI color palette** — `addon.BrandColor` (Legendary orange `FF8000`), `ColorYou`, `ColorCrafter`, `ColorOnline`, `ColorOffline` defined once on the addon table and used throughout all GUI files and Tooltip.lua. Location: `TOGProfessionMaster.lua`.

- **Smart tooltip anchoring** — Tooltip anchors below the hovered row when in the top half of the screen (`ANCHOR_BOTTOMLEFT`) and above when in the bottom half (`ANCHOR_TOPLEFT`), preventing clipping. `addon.Tooltip.Owner()` helper added to `Compat.lua` for consistent anchoring across all modules. Location: `Compat.lua`.

### Improvements

- **`L["You"]` locale key** — Added to `Locale/enUS.lua` for consistent localization of the self-reference label. Location: `Locale/enUS.lua`.

---

## [v0.0.2] (2026-04-16) - Complete Clean-Room v1.0 Build

### New Features

- **Profession browser** — `GUI/BrowserTab.lua`: virtual-scroll recipe list (35-row pool), profession dropdown filter, text search, Guild/Mine view toggle, shopping list integration. Location: `GUI/BrowserTab.lua`.

- **Cooldowns tracker** — `GUI/CooldownsTab.lua`: displays all guild members' tracked profession cooldowns with character name, cooldown name, reagent, and time remaining. Right-click any row to whisper. Location: `GUI/CooldownsTab.lua`.

- **Shopping list** — Per-character shopping list with quantity controls, reagent expansion, and missing-reagents tracking. Location: `GUI/ShoppingListTab.lua`, `Modules/ReagentWatch.lua`.

- **P2P guild sync via DeltaSync-1.0** — Custom embedded library broadcasting profession recipes, skills, cooldowns, specializations, and alt-group data peer-to-peer over guild addon channels. Full payload on first contact; hash-based delta sync thereafter. Location: `libs/DeltaSync-1.0/`, `Scanner.lua`.

- **Scanner** — Scans `TRADE_SKILL_SHOW`, `BAG_UPDATE_COOLDOWN`, and related events to capture recipe and cooldown data, merges into the guild DB, and fires `GUILD_DATA_UPDATED` callbacks. Location: `Scanner.lua`.

- **AceDB storage** — `TOGPM_GuildDB` (account-wide, guild-scoped): recipes, skills, cooldowns, specializations, altGroups, hashes. `TOGPM_Settings` (per-character): shopping list, reagent watch, alerts, frame positions. Location: `TOGProfessionMaster.lua`.

- **Minimap button** — LibDataBroker + LibDBIcon launcher. Left-click opens profession browser; right-click opens reagents; Shift+Left-click opens settings. Location: `GUI/MinimapButton.lua`.

- **Settings panel** — AceConfig-3.0 options registered under ESC → Options → Addons → TOG Profession Master: minimap button toggle, persist profession filter, debug output, force re-sync, purge data, sync log viewer. Location: `GUI/Settings.lua`.

- **Sync log** — Scrollable log of last 200 sync events (send/recv/request/version) with timestamps and byte counts. Location: `Modules/SyncLog.lua`, `GUI/Settings.lua`.

- **Multi-version TOC** — Supports Vanilla (Classic Era / Anniversary), TBC, Wrath, Cata, and Mists via separate `.toc` files. Version flags (`addon.isVanilla`, `addon.isTBC`, etc.) set at load time from `GetBuildInfo()`. Location: `Compat.lua`, all `.toc` files.

- **Slash commands** — `/togpm`, `/togpm sync`, `/togpm debug`, `/togpm purge`, `/togpm version`, `/togpm minimap`. Location: `TOGProfessionMaster.lua`.

---

## [v0.0.1] (2026-04-16) - Initial Scaffold

### Internal

- Repository initialized. Clean-room project structure established: `libs/`, `Data/`, `GUI/`, `Modules/`, `Locale/`, `docs/`. Core addon frame (`TOGProfessionMaster.lua`), AceAddon skeleton, and placeholder TOC created. No functional game code.
