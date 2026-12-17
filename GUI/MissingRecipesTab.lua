-- TOG Profession Master — Missing Recipes Tab
-- Standalone "what scrolls am I missing?" view, modeled on PersonalShopper's
-- Collector. Compares the static recipe universe (Data/Recipes/<Profession>.lua)
-- against gdb.recipes[profId][recipeId].crafters[charKey] to compute which
-- AH-obtainable scrolls a given character has yet to learn.
--
-- The recipe + source DBs are loaded as plain Lua tables in TOC order; this
-- file consumes them read-only. No new sync traffic, no scanner changes — the
-- "known" half of the comparison reuses the data Scanner.lua already populates.

local _, addon = ...
local Ace    = addon.lib
local AceGUI = LibStub("AceGUI-3.0")
local L      = LibStub("AceLocale-3.0"):GetLocale("TOGProfessionMaster")

-- ---------------------------------------------------------------------------
-- Module
-- ---------------------------------------------------------------------------

local MissingRecipesTab = {}
addon.MissingRecipesTab = MissingRecipesTab

-- Window size policy — resizable, sharing the Professions / Crafting saved
-- size. It was locked at 720x500 to match Cooldowns, which left the Recipe
-- column (the list's auto-width column) about ten characters wide with no way
-- for a player to widen it (Discord report, 2026-10-07). MainWindow reads this
-- on tab switch and on Open.
MissingRecipesTab.WINDOW_SIZE = { minWidth = 720, minHeight = 500 }

-- Profession display names come from the shared addon.PROF_NAMES table
-- in TOGProfessionMaster.lua (covers everything Vanilla through MoP).
-- Per-version filtering happens via addon.IsProfessionAvailable in the
-- dropdown build below — a profession that doesn't exist on the current
-- client (Jewelcrafting on Vanilla, Inscription on Vanilla / TBC) is
-- hidden even if the character somehow has stale skill data for it cached.

-- Source key → locale key, and the order that drives display order on each row.
-- Canonical copies live in GUI/SharedWidgets.lua (loaded earlier per the TOC),
-- because the recipe-detail tooltip block renders the same kinds and the two
-- silently disagreeing is exactly the drift worth avoiding: a source kind added
-- to one list would render as a raw lowercase key in the other.
local SRC_LABELS = addon.ItemLink.SOURCE_LABELS
local SRC_ORDER  = addon.ItemLink.SOURCE_ORDER

-- Tab state — survives tab switches but resets on UI reload.
MissingRecipesTab._scope           = nil      -- "personal" | "guild" sub-tab
MissingRecipesTab._charKey         = nil
MissingRecipesTab._profId          = 0
MissingRecipesTab._searchText      = ""
MissingRecipesTab._includeTrainer  = false
MissingRecipesTab._canLearnOnly    = false
MissingRecipesTab._showAll         = false   -- show every recipe (known + missing)
MissingRecipesTab._vendorOnly      = false   -- only scrolls a vendor of my faction sells
-- Sort state for the clickable Recipe / Skill / Sources headers. Defaults to
-- skill ascending, which matches BuildMissingList's natural order (and shows the
-- arrow on the Skill column on first open). "recipe" sorts by display name,
-- "source" by the formatted sources text.
MissingRecipesTab._sortCol         = "skill"
MissingRecipesTab._sortAsc         = true
MissingRecipesTab._container       = nil
MissingRecipesTab._listSection     = nil
-- v1.0.7: THE PRIVATE TOOLTIP FRAME IS GONE. This tab draws on `_G.GameTooltip`
-- like every other tab.
--
-- What it was: v0.7.5 gave this tab its own `TOGPMMissingRecipeTip` built from
-- `GameTooltipTemplate`, so that third-party `OnTooltipSetItem` handlers — hooked
-- to the global frame instance — would not run on our rows. It was aimed at one
-- addon: RecipeMaster nil-indexed its own `cachedRecipes` on recipe-scroll
-- tooltips, and `pcall` (v0.6.1) and `seterrorhandler` (v0.7.5) had both failed
-- to contain it, because a raise inside a script handler is dispatched by the C
-- layer and never reaches the caller's stack.
--
-- Why it went, and none of these is "the crash is definitely fixed":
--
--   * WE DO NOT USE RECIPEMASTER FOR ANYTHING. Shaping our architecture around a
--     third-party addon we never read from is a cost with no matching benefit.
--   * The crash was cited against `RecipeHandler.lua:43`. In RM 2.14.1 that line
--     is blank, the code has been rewritten, and the surviving unguarded indexes
--     are not reachable: `Cacher.lua:10` populates `cachedRecipes` for EVERY id
--     in `L.professions` at ADDON_LOADED, and every id those functions can reach
--     is in that table. It could not be reproduced from the source.
--   * The frame had stopped doing its job anyway. `AppendRecipeBlocks` replays
--     third-party hook chains onto whatever tooltip it is handed, deliberately —
--     that is how ATT and TSM reach a tooltip we assembled — so other addons'
--     handlers were already executing on the "private" frame.
--   * It cost a second frame that had to be kept visually identical to the
--     game's, and could silently diverge from it.
--
-- If a third-party hook does blow up on a recipe scroll again, the fix is an
-- error report against that addon, not a second tooltip frame here.

-- ---------------------------------------------------------------------------
-- Pure helpers
-- ---------------------------------------------------------------------------

local function HasNonTrainerSource(srcEntry)
    if not srcEntry then return false end
    for k in pairs(srcEntry) do
        if k ~= "trainer" then return true end
    end
    return false
end

-- `borrowed` is truthy when ProfessionDB borrowed these sources from another
-- flavour (WoW Forever, IsBorrowed(id, "sources")): they are shown, marked
-- unconfirmed. "Unknown" carries no mark -- there is no value to doubt.
local function FormatSources(srcEntry, includeTrainer, borrowed)
    -- No source data at all → the recipe is in the universe (wago.tools knows
    -- about it) but no emulator we ship from catalogs where it comes from.
    -- Surface it with an explicit "Unknown" tag so the user still sees the
    -- recipe is missing and can look it up externally. Used heavily for
    -- MoP-introduced recipes since we don't have a MoP emulator source yet.
    if not srcEntry then return L["MissingSrcUnknown"] end
    local parts, seen = {}, {}
    for _, key in ipairs(SRC_ORDER) do
        if srcEntry[key] and (key ~= "trainer" or includeTrainer) then
            table.insert(parts, L[SRC_LABELS[key]] or key)
            seen[key] = true
        end
    end
    -- Catch any source key not in SRC_ORDER (unknown future sources).
    for k in pairs(srcEntry) do
        if not seen[k] and SRC_LABELS[k] == nil and (k ~= "trainer" or includeTrainer) then
            table.insert(parts, L["MissingSrcOther"])
            break
        end
    end
    -- srcEntry exists but every kind in it is filtered (e.g. trainer-only
    -- with the toggle off): fall through to "Unknown" so the row still
    -- displays something rather than an empty cell.
    if #parts == 0 then return L["MissingSrcUnknown"] end
    local text = table.concat(parts, ", ")
    if borrowed then text = text .. " (" .. addon.UnconfirmedText() .. ")" end
    return text
end

-- Shared, not a private copy: this one raised on a nil charKey where
-- AHProfitTab's equivalent returned "?". addon.UI.ShortName takes the safe form.
-- Resolved at call time, not captured at file scope — audit finding 6; see the
-- note in CraftingTab.lua.
local function CharShortName(charKey) return addon.UI.ShortName(charKey) end

-- ---------------------------------------------------------------------------
-- Data helpers
-- ---------------------------------------------------------------------------

-- Return list of charKeys that belong to this account and have any tracked
-- profession data, regardless of which guild bucket the data lives in. The
-- currently-logged-in toon is always included even if it has not opened a
-- trade-skill window yet.
local function GetCharactersWithProfessions()
    -- v0.7.0: gdb.skills is a single flat table keyed by charKey (no more
    -- per-guild buckets). Walk it once.
    local list, seen = {}, {}
    local gdb = addon:GetGuildDb()
    if gdb and gdb.skills then
        for charKey, profMap in pairs(gdb.skills) do
            if not seen[charKey]
               and addon:IsMyCharacter(charKey)
               and profMap and next(profMap) then
                table.insert(list, charKey)
                seen[charKey] = true
            end
        end
    end
    local myKey = addon:GetCharacterKey()
    if not seen[myKey] then table.insert(list, myKey) end

    table.sort(list, function(a, b)
        if a == myKey then return true end
        if b == myKey then return false end
        return a < b
    end)
    return list
end

-- Return profIds the given charKey has tracked skills for, restricted to
-- (a) professions we have a static recipe DB for AND (b) professions
-- that exist on the current client version. The version check guards
-- against stale skill data — e.g. a character whose Wrath-era data
-- lingers in the SavedVariables shouldn't surface Inscription on a
-- Vanilla client.
local function GetProfessionsForCharacter(charKey)
    -- v0.7.0: skills are at the top level (gdb.skills[charKey][profId]).
    local gdb = addon:GetGuildDb()
    local charSkills = gdb and gdb.skills and gdb.skills[charKey]
    if not charSkills then return {} end
    local out = {}
    for profId in pairs(charSkills) do
        if addon.recipeDB and addon.recipeDB[profId]
           and addon.IsProfessionAvailable(profId) then
            table.insert(out, profId)
        end
    end
    table.sort(out, function(a, b)
        return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
    end)
    return out
end

-- Guild scope: profIds any guild character has skill in OR has crafters/recipes
-- for — i.e. professions the guild actually practices — restricted (as above) to
-- professions we ship a recipe DB for and that exist on this client. These are
-- the professions worth showing a guild-wide "what are we missing?" list for;
-- a profession nobody in the guild has would just be its entire recipe universe.
local function GetGuildProfessions()
    local gdb = addon:GetGuildDb()
    if not gdb then return {} end
    local seen = {}
    -- Any character's tracked skills.
    if gdb.skills then
        for _, profMap in pairs(gdb.skills) do
            for profId in pairs(profMap) do seen[profId] = true end
        end
    end
    -- Any profession with at least one known recipe in the guild.
    if gdb.recipes then
        for profId, recps in pairs(gdb.recipes) do
            if next(recps) ~= nil then seen[profId] = true end
        end
    end
    local out = {}
    for profId in pairs(seen) do
        if addon.recipeDB and addon.recipeDB[profId]
           and addon.IsProfessionAvailable(profId) then
            table.insert(out, profId)
        end
    end
    table.sort(out, function(a, b)
        return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
    end)
    return out
end

-- The result list's row height (scale-1.0), handed to the RowList.
local ROW_HEIGHT = 16

-- Skill cap each rank-up book grants. Used to filter rank books out of
-- the missing list when the character's skillMax is already at or above
-- that cap — the only way the character could have raised their cap
-- past a rank's threshold is to have consumed the book. There's no WoW
-- API to detect "did the player use this item" so skillMax is the proxy.
--
-- Currently only Cooking, First Aid, and Fishing have rank-book entries
-- in our static recipe DB (other professions advance via trainer); the
-- map is exhaustive across all expansion ranks anyway in case future
-- data files add more.
-- Blacksmithing weapon sub-spec → parent spec. Master Swordsmith / Hammersmith
-- / Axesmith each build on Weaponsmith, so a sub-spec smith can ALSO learn the
-- general Weaponsmith (9787) recipes. Every other profession spec (LW, Tailoring,
-- Engineering, Armorsmith) is a mutually-exclusive leaf with no parent.
local SPEC_PARENT = {
    [17039] = 9787,  -- Master Swordsmith  → Weaponsmith
    [17040] = 9787,  -- Master Hammersmith → Weaponsmith
    [17041] = 9787,  -- Master Axesmith    → Weaponsmith
}

-- Skill-RANK books (Expert First Aid, Artisan Fishing) are not recipes: they
-- raise the profession's CAP. They must stop being listed as missing once the
-- character has read one, and must keep being listed while they have not.
--
-- The cap ladder is 75 / 150 / 225 / ... / 600. A rank book is usable at the
-- tier at or above its own requiredSkill, and raises the cap by exactly one
-- 75-point step:
--
--   Expert  (requiredSkill 125) -> usable at tier 150 -> grants 225
--   Artisan (200)               -> 225 -> 300
--   Master Fishing (275)        -> 300 -> 375
--   Master First Aid (300)      -> 300 -> 375
--
-- Those four are EVERY distinct requiredSkill on EVERY rank book ProfessionDB
-- ships across all five flavours (measured 2026-08-18 by loading the shipped
-- _core data for Vanilla/TBC/Wrath/Cata/Mists, not by reading titles). Note the
-- last two: a flat `requiredSkill + 100` gets the first three right and Master
-- First Aid wrong, so the ladder is here instead of an arithmetic shortcut.
local CAP_STEP = 75
local MAX_CAP  = 600

local function RankBookGrantedCap(requiredSkill)
    if type(requiredSkill) ~= "number" or requiredSkill <= 0 then return nil end
    local tier = CAP_STEP
    while tier < requiredSkill and tier < MAX_CAP do tier = tier + CAP_STEP end
    local granted = tier + CAP_STEP
    if granted > MAX_CAP then granted = MAX_CAP end
    return granted
end
MissingRecipesTab._RankBookGrantedCap = RankBookGrantedCap

-- One result row. Built here for BuildMissingList and for a character shared
-- in from another account (SharedMissingList), so both look the same.
local function MakeEntry(profId, spellId, data, includeTrainer, known)
    local srcEntry = addon.sourceDB and addon.sourceDB[profId] and addon.sourceDB[profId][spellId]
    return {
        spellId       = spellId,
        -- The profession this row belongs to. Every row in one build is one
        -- profession's. Needed by the recipe-detail tooltip block, which looks
        -- the recipe up by (profId, spellId).
        profId        = profId,
        itemId        = data.itemId,  -- recipe-scroll item id (nil for trainer-only)
        craftedItemId = data.craftedItemId,  -- crafted (produced) item id; used for icon
        teaches       = data.teaches,
        -- requiredSkill: nil when neither the recipe scroll's
        -- RequiredSkillRank nor the trainer SQL's ReqSkillRank
        -- supplied a value. UI renders "-" so the data gap is
        -- visible. Do NOT default to 0 here — that would let
        -- the sort treat "unknown" as "lowest skill" and bury
        -- those recipes at the top of the list.
        requiredSkill = data.requiredSkill,
        tiers         = data.difficulty,  -- {orange,yellow,green,grey} skill breakpoints
        -- Crafted gear/consumable stats (LibItemDB) win; the enchant
        -- effect (ProfessionDB) is the fallback.
        effect        = addon:GetCraftedItemStatText(data.craftedItemId) or data.effect,
        known         = known or false,
        sources       = srcEntry,
        -- Shown only because its "never implemented" flag is
        -- another flavour's (WoW Forever): the row and its tooltip
        -- mark it unconfirmed (RecipeGate:IsUnconfirmed).
        unconfirmed   = addon.RecipeGate:IsUnconfirmed(spellId) or nil,
        sourcesText   = FormatSources(srcEntry, includeTrainer,
                            addon.IsBorrowedValue(spellId, "sources")),
    }
end

-- Build the missing-recipe list for (charKey, profId). Returns the full
-- unfiltered set sorted by required skill — search filtering is applied at
-- render time via GetItemInfoInstant (which does NOT trigger an async load),
-- and the row count is capped during render. Item-name resolution itself
-- happens per-row inside FillList so we only ever pay for the visible slice.
-- scope: "personal" (default) counts a recipe as known when THIS charKey crafts
-- it; "guild" counts it known when ANY guild character crafts it — so the guild
-- list surfaces recipes NObody in the guild has. Guild scope has no single
-- character, so the "Can learn now" skill gate is forced off.
local function BuildMissingList(charKey, profId, includeTrainer, canLearnOnly, showAll, scope)
    local guildScope = (scope == "guild")
    if not profId or profId == 0 then return {} end
    if not guildScope and not charKey then return {} end
    if guildScope then canLearnOnly = false end
    local recipes = addon.recipeDB and addon.recipeDB[profId]
    if not recipes then return {} end

    -- Hoist sources / spec lookups out of the per-recipe loop.
    local sources     = (addon.sourceDB and addon.sourceDB[profId]) or {}

    -- Pre-build a set of every spell-id the character is known to craft for
    -- this profession. There are TWO independent reasons the previous
    -- per-call lookup `bucket.recipes[profId][recipeId]` returned false for
    -- recipes the player actually knew:
    --
    --   1. (v0.4.7 fix) cross-bucket scatter: a character's scanned recipes
    --      live in whichever guild bucket was active at scan time, which
    --      may not be the bucket their skills are cached in. We walk all
    --      buckets here.
    --
    --   2. (v0.5.0 fix) keyspace mismatch: Scanner:ScanTradeSkill at
    --      Scanner.lua:776 stores each recipe row keyed by what
    --      ExtractTradeSkillId returns, which is the SPELL id for Enchanting
    --      (whose recipe links carry enchant:SPELLID) but the CRAFTED ITEM
    --      id for every other profession (whose links carry item:ITEMID for
    --      the produced item). Meanwhile our v0.5.0 recipeDB is uniformly
    --      keyed by recipe SPELL id (from wago.tools SkillLineAbility.Spell).
    --      A direct `profRecipes[spellId]` lookup misses every non-Enchanting
    --      recipe because the stored key is the item id, not the spell id.
    --      Scanner DOES populate rd.spellId as a field on every entry (line
    --      743 + 856 — looked up via spellNameCache during the scan), so we
    --      index both the table KEY and the rd.spellId FIELD into one set.
    --      Lookup against that set is O(1) and works for all professions.
    -- v0.7.0: gdb.recipes is a single flat table (no more per-guild buckets).
    -- crafters[charKey] now holds a guild tag string (truthy) instead of the
    -- old boolean `true`. Either way the presence check is the same.
    local knownSpells = {}
    local gdb         = addon:GetGuildDb()
    local profRecipes = gdb and gdb.recipes and gdb.recipes[profId]
    if profRecipes then
        local function markKnown(id)
            if id ~= nil then
                local n = tonumber(id)
                if n then knownSpells[n] = true end
            end
        end
        for recipeKey, rd in pairs(profRecipes) do
            -- "Known" = this character crafts it (personal) OR anyone in the
            -- guild crafts it (guild scope → any non-empty crafter set). Guild
            -- scope therefore leaves only recipes NObody in the guild has.
            local isKnown
            if guildScope then
                -- "Known" only if a crafter in the CURRENT guild scope has it —
                -- a recipe that merely one of your cross-guild alts (or a stale
                -- foreign crafter) knows must still count as missing for THIS
                -- guild. See addon:IsInCurrentGuildScope.
                isKnown = false
                if rd and rd.crafters then
                    for ck in pairs(rd.crafters) do
                        if addon:IsInCurrentGuildScope(ck) then isKnown = true; break end
                    end
                end
            else
                isKnown = rd and rd.crafters and rd.crafters[charKey]
            end
            if isKnown then
                -- Normalize all known key shapes into one set. Historical
                -- data can contain spell IDs or crafted-item IDs depending on
                -- client/version at scan time.
                markKnown(recipeKey)
                -- If recipeKey is a crafted-item id, map it back to spell id.
                markKnown(addon.GetSpellIdForCraftedItem and addon:GetSpellIdForCraftedItem(profId, recipeKey))
                -- Also index explicit scanner-side ids when present.
                markKnown(rd.spellId)
                markKnown(rd.teaches)
                markKnown(rd.itemId)
                markKnown(rd.craftedItemId)
                -- Legacy cross-reference via recipeDB metadata.
                local meta = addon.recipeDB and addon.recipeDB[profId]
                                            and addon.recipeDB[profId][recipeKey]
                if meta and meta.teaches then
                    markKnown(meta.teaches)
                end
                if meta and meta.craftedItemId then
                    markKnown(meta.craftedItemId)
                end
            end
        end
    end
    local function knownByChar(recipeId)
        return knownSpells[recipeId] == true
    end

    -- skillRank + skillMax from the flat skills table.
    --   skillRank is consumed by the "Can learn now" filter below.
    --   skillMax gates the rank-book RANK_CAPS check (Expert / Artisan / etc.).
    local skillRank, skillMax = 0, 0
    if gdb and gdb.skills and gdb.skills[charKey] and gdb.skills[charKey][profId] then
        skillRank = gdb.skills[charKey][profId].skillRank or 0
        skillMax  = gdb.skills[charKey][profId].skillMax  or 0
    end

    local out = {}

    -- (The TBC content-phase ceiling this tab used to compute here now lives in
    -- addon.RecipeGate, which reads the same Settings value and applies it to
    -- every recipe list rather than only this one.)

    -- Cross-expansion recipes are kept out by the DATA, not by a gate here:
    -- every ProfessionDB file is flavour-scoped (it opens with IsGameVersion),
    -- and none carries the `minExpansion` tag the old merged dataset had, so
    -- RecipeGate's check of that tag is defensive only. The skill cap is not
    -- a gate either; Modules/RecipeGate.lua says why it was removed.
    -- Even with lib-backed recipe data, keep defensive client-validity gates
    -- enabled: Season-of-Discovery and Anniversary content can still leak into
    -- Era/HC clients through shared 1.15 data tables. (There is no "trust the
    -- library, skip the gates" branch — an older comment here claimed one, but
    -- the local it read was never consulted.)

    for spellId, data in pairs(recipes) do
        -- Client-validity gates — the SoD ID range, the defensive
        -- minExpansion check, spell presence, the Era blacklists, the
        -- untagged high-ID rule, the TBC phase limit and season. All of it lives in
        -- addon.RecipeGate (Modules/RecipeGate.lua) and is shared with
        -- BrowserTab; this tab used to carry its own copy, which drifted (it
        -- never got the First Aid blacklist, so both Netherweave bandages
        -- showed as missing on Era). Do not re-inline any of it.
        --
        -- It is also deliberately NOT part of the elseif chain below. The old
        -- copy was a chain whose untagged-high-ID branch could evaluate true
        -- without setting `skip`, which short-circuited every branch after it
        -- and silently disabled the season, skill-cap and phase gates.
        local skip = not addon.RecipeGate:IsValidOnClient(profId, spellId, data)

        -- Rank-up book already read. skillMax is the only proxy we have for
        -- "did they consume this book" -- there is no WoW API for it -- and it
        -- is a sound one, because a cap cannot rise past a rank's threshold by
        -- any other means. So: at or above the cap this book grants, they read
        -- it.
        --
        -- Classification comes from ProfessionDB via the shared
        -- ItemLink.TeachingItem, which derives `isRankBook` from DBC data. The
        -- previous version of this branch tested `type(data.teaches) ==
        -- "string"` against a table keyed by rank NAME; `teaches` is a spell id
        -- and always a number, so the branch never executed once and every
        -- maxed character was told to go and buy books they had already used.
        -- Do not reintroduce a name-based test: it would also be locale-bound.
        if not skip and addon.ItemLink and addon.ItemLink.TeachingItem then
            local _, isRankBook = addon.ItemLink.TeachingItem(profId, spellId)
            if isRankBook then
                local grantedCap = RankBookGrantedCap(data.requiredSkill)
                if grantedCap and skillMax >= grantedCap then
                    skip = true
                end
            end
        end

        -- Known-recipe filter — additive guard, NOT an elseif in the chain
        -- above. Same fix as the "Can learn now" guard below: an earlier
        -- version-gate branch that evaluates true but doesn't skip (the untagged
        -- `spellId > 25000` Classic-Era existence gate is the culprit) would
        -- short-circuit the elseif chain and bypass this filter — so recipes the
        -- character/guild already knows wrongly showed as missing (Smoked
        -- Sagefish, spell 25704 > 25000, was the reported case). As an additive
        -- guard it always runs for recipes that survive the version gates.
        if not skip and (not showAll)
           and (knownByChar(spellId)
                or (data.teaches and knownByChar(data.teaches))
                or (data.craftedItemId and knownByChar(data.craftedItemId))) then
            skip = true
        end

        -- Specialization gate — hide recipes this character's profession spec
        -- can never learn (a Tribal leatherworker can't learn Elemental /
        -- Dragonscale patterns). data.requiredSpec is the spec spell shipped in
        -- the recipe DB (ItemSparse.RequiredAbility), which equals the spell
        -- IsSpellKnown returns, so it compares directly against the recorded
        -- spec. Personal scope only (guild scope is guild-wide); only when we
        -- actually KNOW this character's spec (else stay permissive); off under
        -- Show All. Additive guard, same rationale as the filters around it.
        if not skip and not guildScope and (not showAll) and data.requiredSpec then
            local charSpecs = gdb and gdb.specializations and gdb.specializations[charKey]
            local mySpec    = charSpecs and charSpecs[profId]
            if mySpec then
                local req = data.requiredSpec
                -- Learnable when it matches my spec, or my spec is a sub-spec of
                -- it (a Swordsmith can make general Weaponsmith recipes).
                if req ~= mySpec and req ~= SPEC_PARENT[mySpec] then
                    skip = true
                end
            end
        end

        -- "Can learn now" toolbar filter — additive guard, runs AFTER the
        -- elseif chain above so it never bypasses knownByChar / rank-book /
        -- season / etc. v0.7.5's first cut wired this as another
        -- `elseif canLearnOnly` branch inside the chain, which short-
        -- circuited the entire chain when the flag was on — every recipe
        -- the user already knows reappeared in the "missing" list (~120
        -- extra rows). Pulling it out of the chain restores the prior
        -- semantics: this filter only TIGHTENS the visible set, never
        -- relaxes earlier rules.
        --
        -- Gate resolution: data.requiredSkill when present, else
        -- data.difficulty[1] (orange threshold = lowest castable rank).
        -- ~13% of Blacksmithing and ~16% of Tailoring recipes ship with
        -- no requiredSkill; falling back to difficulty[1] closes that
        -- coverage gap. If BOTH are nil -- or the tiers are unanchored
        -- (ProfessionDB: requiredSkill absent and difficulty[1] == 1, a
        -- placeholder) -- the row still passes (truly unknown — same
        -- intentional permissive behavior).
        if not skip and canLearnOnly then
            local gate = addon.RecipeLearnSkill(data)
            -- A Retail recipe is measured on its own expansion line, so the
            -- rank comes from that line (nil = unknown, the row passes).
            local rank = skillRank
            if data.skillLine then rank = addon:GetRecipeSkillRank(charKey, profId, data) end
            if gate and rank and gate > rank then
                skip = true
            end
        end

        if not skip then
            local srcEntry = sources[spellId]
            -- v0.5.0: surface every recipe in the universe, even those without
            -- a known source entry. Previously we filtered out anything without
            -- a srcEntry on the assumption that the recipe wasn't actually
            -- obtainable; v0.5.0's authoritative recipeDB makes that assumption
            -- wrong (we know the recipe exists from Blizzard's DBC even when
            -- no emulator catalogs the NPC). Show the row anyway with an
            -- "Unknown" source tag (handled in FormatSources). Users still get
            -- the value of "I'm missing this recipe" even when we can't tell
            -- them where to get it. This is the main lever closing the
            -- visibility gap on MoP-introduced recipes for now.
            --
            -- The includeTrainer toggle still hides recipes whose ONLY known
            -- source is a trainer — those add noise to the "AH-hunting"
            -- workflow the tab is built around (a trainer is always
            -- available). The toggle is unchanged in scope and effect.
            local isTrainerOnly = srcEntry and not HasNonTrainerSource(srcEntry)
            if isTrainerOnly and not includeTrainer then
                -- skip — trainer-only entries are hidden when the toggle is off
            else
                table.insert(out, MakeEntry(profId, spellId, data, includeTrainer,
                    knownByChar(spellId)
                    or (data.teaches and knownByChar(data.teaches))
                    or (data.craftedItemId and knownByChar(data.craftedItemId))
                    or false))
            end
        end
    end

    -- Sort: known skill ascending, then unknown (nil) recipes last, then
    -- by spellId for stable ties. Nil-safety matters because most rank
    -- comparisons will involve at least one nil after the requiredSkill
    -- field became optional — `nil < number` would error otherwise.
    table.sort(out, function(a, b)
        local ar, br = a.requiredSkill, b.requiredSkill
        if ar ~= br then
            if ar == nil then return false end
            if br == nil then return true end
            return ar < br
        end
        return a.spellId < b.spellId
    end)
    return out
end

-- ---------------------------------------------------------------------------
-- Sharing between accounts
--
-- Asked for on Discord 2026-10-24 (operator: "it needs to be between accounts,
-- so it needs to be exportable, like we did with the copy/paste for the
-- shopping list, but we need it for the missing recipes"): a player with
-- characters on several accounts wants every character's missing recipe
-- scrolls in one place, so one character at any Auction House can buy them.
--
-- Share List exports every character this account knows -- its own, computed
-- live, and any shared in earlier -- as the recipe scrolls each one is
-- missing. Importing stores each character from the text, REPLACING that
-- character's earlier share (so a re-import after they learn something drops
-- it), and the character picker then offers them beside this account's own,
-- plus "All characters": every scroll anyone wants, each row naming who.
--
-- Only recipe spell ids travel; the rows are rebuilt from the addon's recipe
-- data, so nothing another player typed is shown but a character name, which
-- is checked. A recipe this game version does not have is skipped and counted.
-- This account's own characters in an import are ignored: their list is live.
--
-- The text is plain: UPMMR1:<Name-Realm>=<spell>,<spell>,...;<Name-Realm>=...
-- No Discord markup character (* _ ~ ` |), and whitespace is ignored on import.
-- ---------------------------------------------------------------------------

local SHARE_PREFIX       = "UPMMR1:"
local SHARE_MAX_CHARS    = 50
local SHARE_MAX_RECIPES  = 3000
local ALL_CHARS          = "*all"
MissingRecipesTab.SHARE_PREFIX      = SHARE_PREFIX
MissingRecipesTab.SHARE_MAX_CHARS   = SHARE_MAX_CHARS
MissingRecipesTab.SHARE_MAX_RECIPES = SHARE_MAX_RECIPES
MissingRecipesTab.ALL_CHARS         = ALL_CHARS

local function SharedStore()
    local db = Ace and Ace.db
    if not db then return {} end
    db.global.missingShared = db.global.missingShared or {}
    return db.global.missingShared
end

-- Characters shared in from another account, sorted. An entry for one of this
-- account's own characters is ignored (its live data wins).
local function GetSharedCharacters()
    local out = {}
    for ck, rec in pairs(SharedStore()) do
        if type(rec) == "table" and not addon:IsMyCharacter(ck) then out[#out + 1] = ck end
    end
    table.sort(out)
    return out
end

local function IsShared(charKey)
    return charKey ~= nil and charKey ~= ALL_CHARS and not addon:IsMyCharacter(charKey)
        and type(SharedStore()[charKey]) == "table"
end

-- The profession a recipe belongs to on this client, or nil when this client
-- has no such recipe (another game version's, or not a recipe at all).
local function ProfessionOfRecipe(spellId)
    for profId, recipes in pairs(addon.recipeDB or {}) do
        local data = recipes[spellId]
        if data and addon.IsProfessionAvailable(profId)
           and addon.RecipeGate:IsValidOnClient(profId, spellId, data) then
            return profId
        end
    end
    return nil
end

-- A shared character's professions: the ones their stored scrolls belong to.
local function GetSharedProfessions(charKey)
    local rec, seen, out = SharedStore()[charKey], {}, {}
    for _, profId in pairs((rec and rec.spells) or {}) do
        if not seen[profId] and addon.recipeDB and addon.recipeDB[profId]
           and addon.IsProfessionAvailable(profId) then
            seen[profId] = true
            out[#out + 1] = profId
        end
    end
    table.sort(out, function(a, b)
        return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
    end)
    return out
end

-- A shared character's missing list for one profession: their stored scrolls,
-- as rows. Nothing is filtered by skill or spec -- their account did that.
local function SharedMissingList(charKey, profId)
    local rec = SharedStore()[charKey]
    local recipes = addon.recipeDB and addon.recipeDB[profId]
    if not (rec and rec.spells and recipes) then return {} end
    local out = {}
    for spellId, pid in pairs(rec.spells) do
        local data = recipes[spellId]
        if pid == profId and data then
            out[#out + 1] = MakeEntry(profId, spellId, data, false, false)
        end
    end
    table.sort(out, function(a, b) return a.spellId < b.spellId end)
    return out
end

-- The recipe scrolls one of this account's characters is missing, across all
-- their professions, as { [spellId] = profId }. Same rules as the tab with its
-- toolbar at the defaults; only rows with a scroll item, since a trainer
-- recipe is not something to buy.
local function OwnMissingScrolls(charKey)
    local out = {}
    for _, profId in ipairs(GetProfessionsForCharacter(charKey)) do
        for _, e in ipairs(BuildMissingList(charKey, profId, false, false, false, "personal")) do
            if e.itemId then out[e.spellId] = profId end
        end
    end
    return out
end

-- Every character this account can share, as { [charKey] = { [spellId] = profId } }.
local function ShareableCharacters()
    local out = {}
    for _, ck in ipairs(GetCharactersWithProfessions()) do
        if #GetProfessionsForCharacter(ck) > 0 then out[ck] = OwnMissingScrolls(ck) end
    end
    for _, ck in ipairs(GetSharedCharacters()) do
        out[ck] = SharedStore()[ck].spells or {}
    end
    return out
end

-- The share text, or nil when this account has no character to share.
function MissingRecipesTab.ExportMissing()
    local chars, keys = ShareableCharacters(), {}
    for ck in pairs(chars) do keys[#keys + 1] = ck end
    if #keys == 0 then return nil end
    table.sort(keys)
    local parts = {}
    for _, ck in ipairs(keys) do
        local ids = {}
        for sid in pairs(chars[ck]) do ids[#ids + 1] = sid end
        table.sort(ids)
        parts[#parts + 1] = ck .. "=" .. table.concat(ids, ",")
    end
    return SHARE_PREFIX .. table.concat(parts, ";")
end

-- Store the characters in share text. Returns how many characters were added,
-- updated and how many recipes were skipped (not on this game version), or
-- nil when the text holds no shared list at all.
function MissingRecipesTab.ImportMissing(text)
    if type(text) ~= "string" then return nil end
    local at = text:find(SHARE_PREFIX, 1, true)
    if not at then return nil end
    local body = text:sub(at + #SHARE_PREFIX):gsub("%s", "")
    local store = SharedStore()
    local added, updated, skipped, seen = 0, 0, 0, 0
    for part in body:gmatch("[^;]+") do
        if seen >= SHARE_MAX_CHARS then break end
        local who, ids = part:match("^([^=:;,|]+)=([%d,]*)$")
        if who and #who <= 64 and who:find("-", 1, true) then
            seen = seen + 1
            if not addon:IsMyCharacter(who) then
                local spells, n = {}, 0
                for idText in ids:gmatch("%d+") do
                    if n >= SHARE_MAX_RECIPES then break end
                    local sid = tonumber(idText)
                    local profId = sid and sid > 0 and ProfessionOfRecipe(sid)
                    if profId then
                        if not spells[sid] then spells[sid] = profId; n = n + 1 end
                    else
                        skipped = skipped + 1
                    end
                end
                local old = store[who]
                local same = type(old) == "table" and type(old.spells) == "table"
                if same then
                    for sid, pid in pairs(spells) do
                        if old.spells[sid] ~= pid then same = false; break end
                    end
                    for sid in pairs(old.spells) do
                        if not spells[sid] then same = false; break end
                    end
                end
                if not same then
                    if type(old) == "table" then updated = updated + 1 else added = added + 1 end
                    store[who] = { spells = spells, at = time() }
                end
            end
        end
    end
    if seen == 0 then return nil end
    return added, updated, skipped
end

-- Forget a character shared in from another account.
function MissingRecipesTab.ForgetShared(charKey)
    if IsShared(charKey) then SharedStore()[charKey] = nil end
end

-- "All characters": every scroll any character wants, one row each, naming
-- who wants it (`entry.forChars`, short names, sorted). This account's own
-- characters follow the toolbar's trainer filter; scrolls only.
local function CombinedMissingList(profId, includeTrainer)
    local byId, out = {}, {}
    local function add(e, ck)
        if not e.itemId then return end
        local row = byId[e.spellId]
        if not row then
            row = e
            row.forChars = {}
            byId[e.spellId] = row
            out[#out + 1] = row
        end
        row.forChars[#row.forChars + 1] = CharShortName(ck)
    end
    for _, ck in ipairs(GetCharactersWithProfessions()) do
        if addon.recipeDB and addon.recipeDB[profId] then
            for _, e in ipairs(BuildMissingList(ck, profId, includeTrainer, false, false, "personal")) do
                add(e, ck)
            end
        end
    end
    for _, ck in ipairs(GetSharedCharacters()) do
        for _, e in ipairs(SharedMissingList(ck, profId)) do add(e, ck) end
    end
    for _, row in ipairs(out) do table.sort(row.forChars) end
    table.sort(out, function(a, b) return a.spellId < b.spellId end)
    return out
end

-- The professions the character picker's selection has: an own character's
-- tracked skills, a shared character's stored scrolls, or for "All
-- characters" the union of every character's.
local function ProfessionsFor(charKey)
    if charKey == ALL_CHARS then
        local seen, out = {}, {}
        local function take(list)
            for _, pid in ipairs(list) do
                if not seen[pid] then seen[pid] = true; out[#out + 1] = pid end
            end
        end
        for _, ck in ipairs(GetCharactersWithProfessions()) do take(GetProfessionsForCharacter(ck)) end
        for _, ck in ipairs(GetSharedCharacters()) do take(GetSharedProfessions(ck)) end
        table.sort(out, function(a, b)
            return (addon.PROF_NAMES[a] or tostring(a)) < (addon.PROF_NAMES[b] or tostring(b))
        end)
        return out
    end
    if IsShared(charKey) then return GetSharedProfessions(charKey) end
    return GetProfessionsForCharacter(charKey)
end

function MissingRecipesTab:BuildFor(profId)
    local rows
    if self._scope ~= "guild" and self._charKey == ALL_CHARS then
        rows = CombinedMissingList(profId, self._includeTrainer)
    elseif self._scope ~= "guild" and IsShared(self._charKey) then
        rows = SharedMissingList(self._charKey, profId)
    else
        rows = BuildMissingList(self._charKey, profId, self._includeTrainer,
                                self._canLearnOnly, self._showAll, self._scope)
    end
    return addon.RecipeGate:FilterReleased(rows, "spellId", profId)
end

-- The share window (addon.GUI.ShareDialog, shared with the Recipes tab).
function MissingRecipesTab:OpenShareDialog()
    addon.GUI.ShareDialog(self, "_shareWin", {
        title     = L["MissingShareTitle"],
        help      = L["MissingShareHelp"],
        getText   = MissingRecipesTab.ExportMissing,
        copyHint  = L["ShoppingShareCopyHint"],
        emptyHint = L["MissingShareEmpty"],
        onImport  = function(text) self:RunShareImport(text) end,
    })
end

function MissingRecipesTab:RunShareImport(text)
    local added, updated, skipped = MissingRecipesTab.ImportMissing(text)
    local status
    if not added then
        status = "|cffff4444" .. L["MissingShareBad"] .. "|r"
    elseif added + updated == 0 then
        status = L["MissingShareNothing"]
    else
        status = L["MissingShareDone"]:format(added, updated)
        self:Refresh()
    end
    if skipped and skipped > 0 then
        status = status .. " " .. L["ShoppingShareSkipped"]:format(skipped)
    end
    if self._shareWin then self._shareWin:SetStatusText(status) end
end

-- ---------------------------------------------------------------------------
-- Tooltip helpers
-- All tooltip anchoring goes through addon.Tooltip.Owner per CLAUDE.md.
-- ---------------------------------------------------------------------------

-- Thin alias kept for the existing call sites below; the real work
-- (including the Dropdown/EditBox label-area mouse trick) lives in the
-- shared addon.GUI.AttachTooltip in GUI/SharedWidgets.lua.
-- ---------------------------------------------------------------------------
-- Offline-test seam — the frame-free half (missing-set computation, source
-- formatting, the character/profession pickers). `local` only because nothing
-- outside the file calls them; not used at runtime.
-- See Tests/missingrecipes_spec.lua.
-- ---------------------------------------------------------------------------
MissingRecipesTab._BuildMissingList             = BuildMissingList
MissingRecipesTab._FormatSources                = FormatSources
MissingRecipesTab._HasNonTrainerSource          = HasNonTrainerSource
MissingRecipesTab._CharShortName                = CharShortName
MissingRecipesTab._GetCharactersWithProfessions = GetCharactersWithProfessions
MissingRecipesTab._GetProfessionsForCharacter   = GetProfessionsForCharacter
MissingRecipesTab._GetGuildProfessions          = GetGuildProfessions

-- ---------------------------------------------------------------------------
-- Draw
-- ---------------------------------------------------------------------------

-- Sub-tabs use an AceGUI TabGroup (My Character / Guild), matching the log
-- sub-tabs in TOG Tools. Draw builds the strip; DrawScope renders the active
-- scope's toolbar + result list INTO the TabGroup's content.
function MissingRecipesTab:Draw(container)
    container:SetLayout("Fill")
    self._container = container

    -- Persisted sub-tab scope (Personal / Guild) + dropdown selections, via the
    -- shared addon.GUI.PersistentChoice helper. Restored once per session (first
    -- Draw after a login / reload, when these fields are still at their fresh-Lua
    -- defaults). The character (nil) and profession (0) sentinels are re-validated
    -- against the live lists in DrawScope, so a stale saved value falls back
    -- gracefully to the first available entry.
    if not self._scope then
        local getScope = addon.GUI.PersistentChoice("char", "missingScope",   "personal")
        local getChar  = addon.GUI.PersistentChoice("char", "missingCharKey", nil)
        local getProf  = addon.GUI.PersistentChoice("char", "missingProfId",  0)
        self._scope   = getScope()
        self._charKey = getChar()
        self._profId  = getProf()
    end

    -- Built here (not at file scope) so the labels honour a UI-language override.
    local subDefs = {
        { value = "personal", text = L["MissingSubtabPersonal"] },
        { value = "guild",    text = L["MissingSubtabGuild"]    },
    }

    local tg = AceGUI:Create("TabGroup")
    tg:SetTabs(subDefs)
    tg:SetLayout("Fill")
    tg:SetFullWidth(true)
    tg:SetFullHeight(true)
    -- The TabGroup takes the height the tab gives it. Its class LayoutFinished
    -- would otherwise re-size it to its content after every layout, fighting
    -- the fill-height list below. SetAutoAdjustHeight is AceGUI's own switch
    -- for this, and AceGUI resets it on release, so nothing reaches the pool.
    tg:SetAutoAdjustHeight(false)

    tg:SetCallback("OnGroupSelected", function(widget, _e, value)
        self._scope = value
        -- Keep the profession selection across sub-tabs when it's valid in the
        -- new scope; DrawScope re-picks the first profession if it isn't.
        local _, setScope = addon.GUI.PersistentChoice("char", "missingScope")
        setScope(value)
        widget:ReleaseChildren()
        self:DrawScope(widget)
    end)

    container:AddChild(tg)
    tg:SelectTab(self._scope)
end

-- Render the active scope's toolbar + result list into `container` (the TabGroup
-- content). Split out of Draw so OnGroupSelected can redraw just the content.
function MissingRecipesTab:DrawScope(container)
    -- Flow, so the result section below can take the rest of the height
    -- ("fill"); the toolbar and the hint labels are full width, one per row.
    container:SetLayout("Flow")
    local guildScope = (self._scope == "guild")

    -- Persist the character / profession dropdown selections across /reload
    -- (shared helper; restored in Draw). Saved on every user change below.
    local _, setChar = addon.GUI.PersistentChoice("char", "missingCharKey")
    local _, setProf = addon.GUI.PersistentChoice("char", "missingProfId")

    -- Personal scope needs a character; guild scope is guild-wide (no character).
    local chars = {}
    if guildScope then
        self._charKey = nil
    else
        if not self._charKey then
            self._charKey = addon:GetCharacterKey()
        end
        chars = GetCharactersWithProfessions()
        -- Characters shared in from another account follow this account's own.
        local shared = GetSharedCharacters()
        for _, ck in ipairs(shared) do chars[#chars + 1] = ck end
        -- Validate the persisted selection still exists in our roster.
        local stillValid = (self._charKey == ALL_CHARS and #shared > 0)
        for _, ck in ipairs(chars) do
            if ck == self._charKey then stillValid = true; break end
        end
        if not stillValid and #chars > 0 then
            self._charKey = chars[1]
        end
        if #chars == 0 then
            local lbl = AceGUI:Create("Label")
            lbl:SetText(L["MissingNoCharacters"])
            lbl:SetFullWidth(true)
            container:AddChild(lbl)
            return
        end
    end

    -- ---- Toolbar -----------------------------------------------------------
    local toolbar = AceGUI:Create("SimpleGroup")
    toolbar:SetLayout("Flow")
    toolbar:SetFullWidth(true)
    container:AddChild(toolbar)

    -- Character dropdown (personal scope only).
    if not guildScope then
        local charList, charOrder = {}, {}
        local myKey = addon:GetCharacterKey()
        -- "All characters" is offered once another account's characters are
        -- shared in: it is the list to take to the Auction House.
        if #GetSharedCharacters() > 0 then
            charList[ALL_CHARS] = L["MissingAllCharacters"]
            table.insert(charOrder, ALL_CHARS)
        end
        for _, ck in ipairs(chars) do
            local short = CharShortName(ck)
            local label = short
            if ck == myKey then
                label = short .. " |cffaaaaaa(" .. L["You"] .. ")|r"
            elseif IsShared(ck) then
                label = short .. " |cffaaaaaa(" .. L["MissingSharedTag"] .. ")|r"
            end
            charList[ck] = label
            table.insert(charOrder, ck)
        end
        addon.GUI.ToolbarDropdown(self, "char", toolbar, {
            label    = L["MissingCharacterLabel"],
            width    = 180,
            items    = function() return addon.GUI.MenuItems(charList, charOrder) end,
            value    = self._charKey,
            onChange = function(value)
                self._charKey = value
                setChar(value)
                self._profId  = 0  -- reset profession when switching character
                setProf(0)
                self:Refresh()
            end,
            tipTitle = L["MissingCharTooltipTitle"],
            tipBody  = L["MissingCharTooltipDesc"],
        })

        local sp1 = AceGUI:Create("Label"); sp1:SetWidth(8); toolbar:AddChild(sp1)
    end

    -- Profession dropdown — personal: the selected char's tracked skills;
    -- guild: every profession the guild practices.
    -- Share List (personal scope): copy every character's missing scrolls to
    -- another account, or paste theirs in. Before the profession check, so a
    -- character with nothing yet can still import.
    if not guildScope then
        addon.GUI.ToolbarButton(toolbar, {
            width    = 100,
            text     = L["ShoppingShareButton"],
            onClick  = function() self:OpenShareDialog() end,
            tipTitle = L["MissingShareTitle"],
            tipBody  = L["MissingShareTipBody"],
        })
        if IsShared(self._charKey) then
            addon.GUI.ToolbarButton(toolbar, {
                width    = 80,
                text     = L["MissingForget"],
                onClick  = function()
                    MissingRecipesTab.ForgetShared(self._charKey)
                    self._charKey = nil
                    setChar(nil)
                    self:Refresh()
                end,
                tipTitle = L["MissingForget"],
                tipBody  = L["MissingForgetDesc"],
            })
        end
        local spS = AceGUI:Create("Label"); spS:SetWidth(8); toolbar:AddChild(spS)
    end

    local profIds = guildScope and GetGuildProfessions()
                                or ProfessionsFor(self._charKey)
    if #profIds == 0 then
        -- Nothing to show — render a scope-appropriate hint below the toolbar.
        local lblProf = AceGUI:Create("Label")
        lblProf:SetText(guildScope and L["MissingGuildNoData"] or L["MissingNoProfessions"])
        lblProf:SetFullWidth(true)
        container:AddChild(lblProf)
        return
    end

    local profList, profOrder = {}, {}
    -- "All Professions" aggregate first, then each profession.
    profList["all"] = L["MissingAllProfessions"]
    table.insert(profOrder, "all")
    for _, pid in ipairs(profIds) do
        profList[pid] = addon.PROF_NAMES[pid] or ("Profession " .. pid)
        table.insert(profOrder, pid)
    end
    -- Preserve a valid selection ("all" or a still-present profession); default
    -- to the first profession when unset/invalid.
    if (self._profId == 0 or not profList[self._profId]) and #profIds > 0 then
        self._profId = profIds[1]
    end

    addon.GUI.ToolbarDropdown(self, "prof", toolbar, {
        label    = L["MissingProfessionLabel"],
        width    = 180,
        items    = function() return addon.GUI.MenuItems(profList, profOrder) end,
        value    = self._profId,
        onChange = function(value)
            self._profId = value
            setProf(value)
            self:RefreshList()
        end,
        tipTitle = L["MissingProfTooltipTitle"],
        tipBody  = L["MissingProfTooltipDesc"],
    })

    local sp2 = AceGUI:Create("Label"); sp2:SetWidth(8); toolbar:AddChild(sp2)

    -- Search box, debounced 200ms: only the value after the player pauses
    -- rebuilds the list.
    addon.GUI.ToolbarSearch(toolbar, {
        width     = 200,
        aligned   = true,
        debounce  = 0.2,
        text      = self._searchText,
        onChanged = function(text)
            self._searchText = text
            self:RefreshList()
        end,
        tipTitle  = L["MissingSearchTooltipTitle"],
        tipBody   = L["MissingSearchTooltipDesc"],
    })

    local sp3 = AceGUI:Create("Label"); sp3:SetWidth(8); toolbar:AddChild(sp3)

    -- A check box that sets one filter flag and re-filters the list.
    local function filterBox(key, flag, width, label, desc)
        addon.GUI.ToolbarCheckbox(self, key, toolbar, {
            aligned  = true,
            width    = width,
            label    = L[label],
            get      = function() return self[flag] end,
            set      = function(value)
                self[flag] = value and true or false
                self:RefreshList()
            end,
            tipTitle = L[label],
            tipBody  = L[desc],
        })
    end

    -- A character shared in from another account, and "All characters", are
    -- lists of scrolls to buy that the other account already filtered: none
    -- of these toolbar filters applies to them (we hold no skill for them).
    local ownChar = guildScope or not (self._charKey == ALL_CHARS or IsShared(self._charKey))
    if ownChar or self._charKey == ALL_CHARS then
        filterBox("trainer", "_includeTrainer", 160, "MissingIncludeTrainer", "MissingIncludeTrainerDesc")
    end
    -- "Can learn now" -- strict skillRank >= requiredSkill. Personal scope
    -- only: guild scope has no single character's skill to gate on.
    if not guildScope and ownChar then
        filterBox("canLearn", "_canLearnOnly", 140, "MissingCanLearnOnly", "MissingCanLearnOnlyDesc")
    end
    -- "Show All" -- include recipes the character already knows, so the list
    -- becomes every recipe for the selected profession (known marked with a tick).
    if ownChar then
        filterBox("showAll", "_showAll", 110, "MissingShowAll", "MissingShowAllDesc")
    end
    filterBox("vendorOnly", "_vendorOnly", 120, "MissingVendorOnly", "MissingVendorOnlyDesc")
    addon.GUI.ToolbarReleasedOnly(self, toolbar, function() self:RefreshList() end)

    -- ---- Result section ----------------------------------------------------
    -- Takes the rest of the tab's height. It holds either a hint label or the
    -- list, whose host ParkList parks here; on release (a tab, sub-tab or
    -- character switch) the host goes back to UIParent and the rows go with
    -- the draw that built them.
    local section = AceGUI:Create("SimpleGroup")
    section:SetLayout("Fill")
    section:SetFullWidth(true)
    section:SetFullHeight(true)
    container:AddChild(section)
    self._listSection = section
    if addon.W then
        addon.W:OnWidgetRelease(section, "togpm:missingList", function()
            GameTooltip:Hide()
            if self._listSection == section then self._listSection = nil end
            self._list = nil
        end)
    end

    self:FillList()
end

-- ---------------------------------------------------------------------------
-- Refresh helpers
-- ---------------------------------------------------------------------------

-- Full redraw — when the character or profession set changes shape.
function MissingRecipesTab:Refresh()
    if not self._container then return end
    self._container:ReleaseChildren()
    self._listSection = nil
    self:Draw(self._container)
end

-- Light refresh — only the result list rebuilds (search, trainer toggle,
-- profession switch within the same character).
function MissingRecipesTab:RefreshList()
    if not self._listSection then return end
    self._listSection:ReleaseChildren()
    self:FillList()
end

-- ---------------------------------------------------------------------------
-- Result list — a LibAceGUIWidgets RowList (MINOR 36), built once per session
-- on a host the tab owns (addon.GUI.ParkList). It draws only the visible rows,
-- which is what keeps a profession with several hundred missing recipes from
-- freezing the client, and it draws the header, sort arrow, banding, hover
-- highlight, scrollbar and the [Bank] / [AH] button columns.
-- ---------------------------------------------------------------------------

-- What a row shows, worked out once per entry (the entries are rebuilt on
-- every FillList, and so is this). Item name, quality and icon ALL come from
-- synchronous sources — LibItemDB (offline item DB) and ProfessionDB (recipe
-- names) — so every row renders fully on the FIRST paint with NO client-cache
-- round-trip. That keeps the tab quiet: nothing is ever "pending" a
-- GetItemInfo cache-fill, so it only re-renders on genuine data changes
-- (GUILD_DATA_UPDATED, e.g. a skill learned) — never on the item-load storm
-- that used to refresh it several times a second and creep the scroll.
function MissingRecipesTab:RowDisplay(entry)
    local d = entry._display
    if d then return d end
    local idb = addon.GetItemDB and addon:GetItemDB()
    -- v0.5.0 keyed recipeDB by spell id; entry.itemId is the recipe-scroll
    -- item that teaches the spell (trainer-taught recipes have none). Never
    -- pass the spell id to an item API — SetItemByID silently sets an empty
    -- tooltip and (worse) breaks addons like LoonBestInSlot that hook it.
    local itemId = entry.itemId
    local displayName, itemName, itemLink, icon
    if itemId then
        -- LibItemDB's name (the full scroll name, e.g. "Recipe: Thistle Tea"),
        -- then the recipe's own ProfessionDB name, then the spell name — all
        -- synchronous. CRITICAL: never fall back to GetItemInfo here; a cold
        -- scroll item's GET_ITEM_INFO_RECEIVED storm is what crept the scroll.
        -- Some recipe items do not exist on this client at all (removed
        -- Vanilla scrolls) and fall through to the recipe / spell name.
        itemName = idb and idb:GetName(itemId)
        itemLink = idb and idb:GetLink(itemId)
        displayName = itemName
                      or entry.name
                      or addon.Spell.GetInfo(entry.spellId)
                      or ("|cffaaaaaaspell:" .. tostring(entry.spellId) .. "|r")
        -- GetItemIcon reads static item file data (synchronous, fires no
        -- cache event); fall back to the spell texture.
        icon = addon.Item.GetIcon(itemId)
               or addon.Spell.GetTexture(entry.spellId)
    else
        -- Trainer-only recipe with no scroll item: the spell's name, and the
        -- icon of the item it CREATES (entry.craftedItemId, shipped from
        -- SpellEffect[Effect=24] data — Heavy Weightstone -> item 3241), else
        -- the spell texture (Enchanting has no produced item and correctly
        -- lands here, on the enchant scroll icon Blizzard gave the spell).
        displayName = addon.Spell.GetInfo(entry.spellId)
                      or entry.name
                      or ("|cffaaaaaaspell:" .. entry.spellId .. "|r")
        icon = (entry.craftedItemId and addon.Item.GetIcon(entry.craftedItemId))
               or addon.Spell.GetTexture(entry.spellId)
    end

    -- Colour the name by the CRAFTED item's quality (what the recipe produces),
    -- matching the crafting window, where a recipe for an epic shows purple
    -- even when its pattern scroll is white. LibItemDB ONLY (synchronous):
    -- GetItemInfo on a cold crafted item is the same scroll-creeping storm as
    -- above. Common / poor produce stays white; recipes with no produced item
    -- (enchants) fall back to the scroll's own link colour.
    local color
    local q = idb and entry.craftedItemId and idb:GetQuality(entry.craftedItemId)
    if q and q > 1 then
        -- C_Item.GetItemQualityColor, through Compat.lua's resolver (audit
        -- finding 26): the bare global is only a deprecation fallback.
        local r, g, b = addon.Item.GetQualityColor(q)
        if r and g and b then
            color = string.format("ff%02x%02x%02x", r * 255, g * 255, b * 255)
        end
    elseif not entry.craftedItemId and itemLink then
        color = itemLink:match("|c(%x%x%x%x%x%x%x%x)|H")
    end
    local nmText = color and ("|c" .. color .. displayName .. "|r") or displayName
    -- "(unconfirmed)": the recipe may not exist in this game (WoW Forever
    -- borrows Vanilla's never-implemented list). Same mark as the Sources cell.
    if entry.unconfirmed then
        nmText = nmText .. addon.ItemLink.UnconfirmedRowSuffix(true)
    end
    if self._showAll and entry.known then
        -- Show All mode marks recipes the character already knows with a check.
        nmText = "|TInterface\\Buttons\\UI-CheckBox-Check:0|t " .. nmText
    end
    -- "All Professions" view: tag each row with its profession so the flat,
    -- cross-profession list stays readable.
    if self._profId == "all" and entry.profName then
        nmText = "|cff888888[" .. entry.profName .. "]|r " .. nmText
    end
    -- "All characters": who wants this scroll, so it can be mailed to them.
    if entry.forChars and #entry.forChars > 0 then
        nmText = nmText .. " |cff888888" .. L["ShoppingWantedBy"]:format(table.concat(entry.forChars, ", ")) .. "|r"
    end

    d = { name = nmText, icon = icon or 134400, itemName = itemName, itemLink = itemLink }
    entry._display = d
    return d
end

-- The row tooltip. The item path renders the recipe-scroll tooltip (reagents,
-- profession requirement); a trainer-only recipe (no scroll item) falls back
-- to the spell tooltip so the row still has something on hover, and nil never
-- reaches SetItemByID (addons that hook it, such as LoonBestInSlot, crash on
-- the empty state).
function MissingRecipesTab:ShowRowTooltip(entry, owner)
    local itemId, spellId = entry.itemId, entry.spellId
    if not (itemId or spellId) then return end
    -- The one shared frame, same as every other tab.
    local tip = GameTooltip
    addon.Tooltip.Owner(owner)
    -- Decide between item tooltip and spell tooltip. Item is preferred (shows
    -- reagents + profession requirement) but ONLY when the item is already in
    -- the WoW client's cache. Calling SetItemByID on a cache-cold item ID
    -- silently sets an empty tooltip — fall back to spell or plain text. The
    -- cold-cache check via GetItemInfo doubles as an async prefetch trigger,
    -- so the next mouseover lands warm. No presence guard on the bare name:
    -- the resolver owns the nil check (finding 30).
    local useItem = false
    if itemId then
        useItem = addon.Item.GetInfo(itemId) ~= nil
    end
    if useItem then
        tip:SetItemByID(itemId)
    elseif spellId and tip.SetSpellByID then
        tip:SetSpellByID(spellId)
    else
        local name = (spellId and addon.Spell.GetInfo(spellId))
                     or addon:ItemDisplayName(itemId)
                     or "?"
        tip:SetText(name, 1, 1, 1, 1, true)
    end
    -- v0.9.0: Optionally append [TOGPM] itemId / spellId footer for
    -- troubleshooting recipe bleedthrough (SoD/TBC/etc.). Respects the same
    -- tooltipShowIds toggle as the global item-tooltip hook.
    local showIds = Ace and Ace.db and Ace.db.profile
                    and Ace.db.profile.tooltipShowIds
    if showIds then
        local brandColor = addon.BrandColor or "ffFF8000"
        local idParts = {}
        if itemId  then table.insert(idParts, "itemId="  .. tostring(itemId))  end
        if spellId then table.insert(idParts, "spellId=" .. tostring(spellId)) end
        if #idParts > 0 then
            tip:AddLine(" ")
            tip:AddLine("|c" .. brandColor .. "[UPM]|r " ..
                        "|c" .. brandColor .. table.concat(idParts, "  ") .. "|r",
                        1, 1, 1, true)
        end
    end
    -- The same blocks the Professions tab puts on its own tooltips. Called
    -- explicitly rather than left to the global hook: that hook only fires for
    -- a tooltip carrying an ITEM, and these rows fall back to SetSpellByID or
    -- plain text whenever the scroll is uncached or trainer-taught. No manual
    -- `_togpmRecipeBlock = nil` reset: SetOwner fires OnTooltipCleared, which
    -- clears it, and a manual reset would double-render the block.
    -- In a single-profession view the entry carries no profId; the selected
    -- profession is the one it belongs to.
    local profId = entry.profId or (type(self._profId) == "number" and self._profId or nil)
    addon.ItemLink.AppendRecipeBlocks(tip, profId, spellId, entry.craftedItemId)
    -- What the row's "(unconfirmed)" means.
    addon.ItemLink.AppendUnconfirmed(tip, entry.unconfirmed)

    -- The On AH cell, spelled out: price, listings and how old the scan is.
    local copper, listings, age = self:AHPrice(entry)
    if copper then
        local idb = addon.GetItemDB and addon:GetItemDB()
        local when
        if (age or 0) < 60 or not (idb and idb.FormatPriceAge) then
            when = L["MissingAHJustNow"]
        else
            when = L["MissingAHAgoFormat"]:format(idb:FormatPriceAge(age))
        end
        tip:AddLine(" ")
        tip:AddLine(L["MissingAHSeenFormat"]:format(when, addon.Price.Money(copper), listings or 1),
                    0.53, 0.8, 1, true)
    end

    tip:AddLine(" ")
    tip:AddLine(L["MissingRowTooltipShift"], 0.7, 0.7, 0.7, true)
    tip:Show()
    -- Register for hold-to-compare. Only meaningful when the row is showing
    -- an ITEM — a recipe-scroll tooltip has an equip slot to compare against.
    if useItem then addon.ItemLink.BeginHover(tip) end
end

-- A left click links the recipe scroll (or the spell, for a trainer-only
-- recipe) through addon.ItemLink.Click, which routes through Blizzard's own
-- HandleModifiedItemClick and honours the player's modified-click bindings.
function MissingRecipesTab:ClickRow(entry, button)
    if button ~= "LeftButton" then return end
    local link
    if entry.itemId then
        link = select(2, addon.Item.GetInfo(entry.itemId))
    elseif entry.spellId then
        link = addon.Spell.GetLink(entry.spellId)
    end
    addon.ItemLink.Click(link)
end

-- Whether LibItemDB can say where to get the row's recipe scroll: a scroll
-- item, a LibItemDB with the "Where to get it" window (MINOR 36), and at least
-- one known source -- a button that opens "No known source" is a dead end (an
-- older ItemDB shipped no WoW Forever places at all; v1.9.0 loads Forever's own
-- ItemPlaces in the same format as Vanilla's). Worked out once per entry (cached
-- on its display table, which FillList rebuilds) because the list asks on every
-- paint. The faction is the window's own: by default it hides the other
-- faction's vendors, so a scroll only they sell would open on an empty list.
--
-- The rows are also cached per scroll for the session. The display table dies
-- with every FillList (a search keystroke, a guild sync), and LibItemDB's
-- places do not change while the game runs, so without this a Sources sort
-- redid every lookup after each rebuild (Peer Review, thread 13bd501f, N6).
-- Keyed by the LibItemDB object first, weakly, so a different library -- a
-- reload, or a spec's stub -- never answers from another one's rows; and by
-- faction, which the window's own-faction setting can change mid-session.
local whereCache = setmetatable({}, { __mode = "k" })

-- LibItemDB's places for a scroll, for `faction` (nil = both), cached as above.
local function whereRowsFor(idb, itemId, faction)
    local byIdb = whereCache[idb]
    if not byIdb then byIdb = {}; whereCache[idb] = byIdb end
    local key = itemId .. ":" .. (faction or "")
    local rows = byIdb[key]
    if not rows then
        rows = idb:BuildWhereRows(itemId, faction) or {}
        byIdb[key] = rows
    end
    return rows
end

-- The trainer npc ids ProfessionDB lists for a row with NO recipe scroll, in
-- its order, or nil. Only a scroll-less row asks: a recipe with a scroll keeps
-- the scroll's places, which already say where to buy or loot it. The list is
-- ProfessionDB's (capped at 12; `.total` is the true count).
local function trainerIds(entry)
    if entry.itemId then return nil end
    local list = entry.sources and entry.sources.trainer
    if type(list) ~= "table" then return nil end
    local ids = {}
    for _, rec in ipairs(list) do
        local id = type(rec) == "table" and tonumber(rec.id) or nil
        if id then ids[#ids + 1] = id end
    end
    return ids[1] and ids or nil
end
MissingRecipesTab._trainerIds = trainerIds

-- [Where] for a scroll: LibItemDB's places for the item. For a trainer-only
-- recipe: the trainers' spawns (LibItemDB MINOR 51 BuildNpcWhereRows,
-- feature-detected; operator 2026-11-30: "why does it not say where? or have a
-- guide to one of the vendors, or all of them?"). Same row shape either way, so
-- [Guide] and WhereTrack work on both unchanged.
function MissingRecipesTab:HasWhere(entry)
    local npcs = trainerIds(entry)
    if not (entry.itemId or npcs) then return false end
    local d = self:RowDisplay(entry)
    if d.hasWhere == nil then
        local idb = addon.GetItemDB and addon:GetItemDB()
        local ok
        if npcs then
            ok = idb and idb.OpenNpcWhereWindow and idb.BuildNpcWhereRows and true or false
        else
            ok = idb and idb.OpenWhereWindow and idb.BuildWhereRows and true or false
        end
        local faction = ok and idb.GetWhereOwnFactionOnly and idb:GetWhereOwnFactionOnly()
            and UnitFactionGroup and UnitFactionGroup("player") or nil
        if ok and npcs then
            d.whereRows = idb:BuildNpcWhereRows(npcs, faction) or {}
        elseif ok then
            d.whereRows = whereRowsFor(idb, entry.itemId, faction)
        else
            d.whereRows = {}
        end
        d.hasWhere = #d.whereRows > 0
    end
    return d.hasWhere
end

-- Whether the row's [Where]/[Guide] point at trainers rather than a scroll.
function MissingRecipesTab:WhereIsTrainers(entry)
    return trainerIds(entry) ~= nil
end

-- Whether the row's scroll can be bought from a vendor THIS character's faction
-- can use -- the "Vendor only" filter (Discord 2026-10-24: "filter missing
-- recipes to just the ones you can run around and buy from a vendor"). LibItemDB
-- knows each vendor's side: a vendor among the places for the player's faction
-- passes; a scroll whose only vendors serve the other faction does not. With no
-- LibItemDB vendor at all, ProfessionDB's "vendor" source decides (it carries no
-- side). A scroll that needs reputation (LibItemDB GetRequiredReputation,
-- feature-detected) passes only once this character's standing with that
-- faction has reached it ("if they are faction vendors, only show if you have
-- the faction to get them").
local function standingWith(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, data = pcall(C_Reputation.GetFactionDataByID, factionID)
        if ok and type(data) == "table" then return tonumber(data.reaction) end
    end
    if GetFactionInfoByID then
        local ok, _, _, standingID = pcall(GetFactionInfoByID, factionID)
        if ok then return tonumber(standingID) end
    end
    return nil
end

local function reputationReached(idb, itemId)
    if not (idb and idb.GetRequiredReputation) then return true end
    local ok, factionID, minStanding = pcall(idb.GetRequiredReputation, idb, itemId)
    if not (ok and factionID and type(minStanding) == "number") then return true end
    -- A faction the character has never met answers no standing: not reached.
    return (standingWith(factionID) or 0) >= minStanding
end

function MissingRecipesTab:SoldByVendor(entry)
    if not entry.itemId then return false end
    local idb = addon.GetItemDB and addon:GetItemDB()
    if not reputationReached(idb, entry.itemId) then return false end
    if idb and idb.BuildWhereRows then
        local function hasVendor(rows)
            for _, r in ipairs(rows) do
                if r.kind == "Vendor" then return true end
            end
            return false
        end
        local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
        if hasVendor(whereRowsFor(idb, entry.itemId, faction)) then return true end
        if faction and hasVendor(whereRowsFor(idb, entry.itemId, nil)) then return false end
    end
    return type(entry.sources) == "table" and entry.sources.vendor ~= nil
end

-- Whether Questbook is installed and can be handed a place. The route itself is
-- Questbook's (LibItemDB:WhereTrack calls its TrackPlace); this is the same
-- check LibItemDB makes (Where.lua, `questbook`), so the button never shows for
-- a click ItemDB would refuse.
local function questbook()
    local ace = LibStub and LibStub("AceAddon-3.0", true)
    return ace and ace:GetAddon("Questbook", true) or nil
end

function MissingRecipesTab:CanGuide()
    local qb = questbook()
    local idb = addon.GetItemDB and addon:GetItemDB()
    return qb and type(qb.TrackPlace) == "function"
        and idb and idb.WhereTrack and true or false
end

-- Whether Questbook is guiding to anything: its own public IsTracking, the
-- call its window's stop icon dims on. A Questbook without it is taken as
-- guiding, so the stop icon is never dimmed into looking useless (LibItemDB's
-- rule, Where.lua `questbookTracking`).
function MissingRecipesTab:IsGuiding()
    local qb = questbook()
    if not qb then return false end
    if type(qb.IsTracking) ~= "function" then return true end
    return qb:IsTracking() == true
end

-- The place [Guide] routes to: only a row with map coordinates can be guided
-- to. A place on the player's current map wins, then a vendor (a scroll bought
-- is a sure thing), then the highest drop chance. nil when nothing has a point.
function MissingRecipesTab:PickGuideRow(rows)
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local best, bestScore
    for _, r in ipairs(rows or {}) do
        if r.uiMapID and r.points and r.points[1] then
            local score = (r.uiMapID == here and 2000 or 0) + (r.kind == "Vendor" and 1000 or 0)
                + (r.chance or 0)
            if not bestScore or score > bestScore then best, bestScore = r, score end
        end
    end
    return best
end

-- [Guide] is offered when Questbook can route and the scroll has a place with
-- coordinates.
function MissingRecipesTab:HasGuide(entry)
    if not (self:CanGuide() and self:HasWhere(entry)) then return false end
    return self:PickGuideRow(self:RowDisplay(entry).whereRows) ~= nil
end

-- The scroll a [Guide] click is guiding to, and how many the bags held then.
-- Questbook never clears a place on arrival (Questbook Modules/Tracker.lua:
-- the target stays until ActiveQuest:Stop), so after the scroll was bought the
-- HUD kept guiding to the vendor (Discord report, 2026-10-30: "will not quit
-- after you talk to the vendor and buy"). The guide is ours, so we end it the
-- moment the scroll lands in the bags.
MissingRecipesTab._guided = nil   -- { itemId, count }

local function bagCount(itemId)
    local get = addon.Item and addon.Item.GetCount
    return get and tonumber(get(itemId)) or 0
end

local guideBagWatch
local function watchGuidedBags(on)
    if on and not guideBagWatch then
        guideBagWatch = CreateFrame("Frame")
        guideBagWatch:SetScript("OnEvent", function() MissingRecipesTab:OnGuidedBagsChanged() end)
    end
    if not guideBagWatch then return end
    if on then
        guideBagWatch:RegisterEvent("BAG_UPDATE_DELAYED")
    else
        guideBagWatch:UnregisterEvent("BAG_UPDATE_DELAYED")
    end
end

-- Bags changed while a [Guide] was running. Questbook no longer guiding (the
-- player stopped it, or picked something else and stopped that) ends the
-- watch without touching Questbook; the scroll arriving stops the guide.
-- KNOWN COST: Questbook has no public "what is guided" read, so a track the
-- player started in Questbook after our [Guide] is the one this stops.
function MissingRecipesTab:OnGuidedBagsChanged()
    local g = self._guided
    if not g then return watchGuidedBags(false) end
    if not self:IsGuiding() then
        self._guided = nil
        return watchGuidedBags(false)
    end
    if bagCount(g.itemId) <= g.count then return end
    self._guided = nil
    watchGuidedBags(false)
    local idb = addon.GetItemDB and addon:GetItemDB()
    if idb and idb.WhereStopTracking and idb:WhereStopTracking() then
        addon:Print(L["GuideArrived"])
        if addon.MainWindow and addon.MainWindow.ShowGuideState then
            addon.MainWindow:ShowGuideState()
        end
    end
end

-- Hand the best place to Questbook through LibItemDB, and say where.
function MissingRecipesTab:Guide(entry)
    local idb = addon.GetItemDB and addon:GetItemDB()
    local row = self:HasWhere(entry) and self:PickGuideRow(self:RowDisplay(entry).whereRows)
    if not (idb and idb.WhereTrack and row) then return false end
    if idb:WhereTrack(row) then
        local where = (row.name ~= "" and row.name or row.kind)
        if row.zone and row.zone ~= "" then where = where .. ", " .. row.zone end
        -- No scroll to arrive in the bags for a trainer, so no auto-stop promise.
        addon:Print((entry.itemId and L["GuideStartedFormat"] or L["GuideStartedTrainerFormat"]):format(where))
        if entry.itemId then
            self._guided = { itemId = entry.itemId, count = bagCount(entry.itemId) }
            watchGuidedBags(true)
        end
        return true
    end
    addon:Print(L["GuideFailed"])
    return false
end

-- Stop whatever Questbook is guiding to (its universal stop, via LibItemDB).
-- Personal Shopper's public API (PersonalShopperAPI version 1), read at call
-- time: Personal Shopper lists this addon as an optional dependency, so it
-- loads AFTER this file and a load-time read would always find nothing.
local function shopperAPI()
    local api = _G.PersonalShopperAPI
    if type(api) == "table" and type(api.AddToShoppingList) == "function" then return api end
    return nil
end

-- [List] is offered for a row with a recipe scroll to buy, when Personal
-- Shopper is loaded.
function MissingRecipesTab:CanShopList(entry)
    return entry ~= nil and entry.itemId ~= nil and shopperAPI() ~= nil
end

-- Adds the row's recipe scroll to Personal Shopper's shopping list, filed under
-- "<Profession> Recipes" as Personal Shopper's own finder did, and says in
-- chat whether it worked; on a refusal, Personal Shopper's own reason.
function MissingRecipesTab:AddToShoppingList(entry)
    local api = shopperAPI()
    if not (api and entry and entry.itemId) then return false end
    local d = self:RowDisplay(entry)
    local label = d.itemLink or d.itemName or addon:ItemDisplayName(entry.itemId)
    local profName = entry.profId and addon.PROF_NAMES[entry.profId]
    local category = profName and L["ShopListRecipesFormat"]:format(profName) or nil
    local ok, err = api.AddToShoppingList(entry.itemId, 1, category)
    if ok then
        addon:Print(L["ShopListAddedFormat"]:format(label))
    else
        addon:Print(L["ShopListFailedFormat"]:format(label, tostring(err or "?")))
    end
    return ok and true or false
end

function MissingRecipesTab:StopGuide()
    self._guided = nil
    watchGuidedBags(false)
    local idb = addon.GetItemDB and addon:GetItemDB()
    if idb and idb.WhereStopTracking and idb:WhereStopTracking() then
        addon:Print(L["GuideStopped"])
        return true
    end
    return false
end

-- LibItemDB's place kinds (Where.lua BuildWhereRows) -> our source labels.
-- The kinds ItemDB\Where.lua emits (Peer Review, thread cd8c79f4): Boss :106;
-- Drop, Vendor, Quest, then Mining / Herbalism / Fishing or Chest :113-114 with
-- :39; Crafted, Reputation, PvP :148-149. Anything else (a Gathered source's
-- own string) reads "Other".
local WHERE_KIND_SRC = {
    Drop = "drop", Boss = "drop", Vendor = "vendor", Quest = "quest",
    Crafted = "crafted", Chest = "container", Mining = "container",
    Herbalism = "container", Fishing = "fishing",
}

-- The Sources cell. ProfessionDB's sources when it has any for the recipe;
-- otherwise the kinds of place LibItemDB knows for the recipe SCROLL -- the
-- same rows the [Where] button opens -- so a row never says "Unknown" while
-- its [Where] lists a quest and a vendor (Retail ships no ProfessionDB
-- sources at all; operator, 2026-10-04: "itemdb has a lot of the drop info,
-- and you're showing it as unkown"). Cached on the row's display table.
function MissingRecipesTab:SourcesText(entry)
    if entry.sources or not entry.itemId then return entry.sourcesText or "" end
    local d = self:RowDisplay(entry)
    if d.sourcesText == nil then
        d.sourcesText = entry.sourcesText or ""
        if self:HasWhere(entry) then
            local set = {}
            for _, r in ipairs(d.whereRows) do
                set[WHERE_KIND_SRC[r.kind] or "other"] = true
            end
            local parts = {}
            for _, key in ipairs(SRC_ORDER) do
                if set[key] then parts[#parts + 1] = L[SRC_LABELS[key]] or key end
            end
            if set.other then parts[#parts + 1] = L["MissingSrcOther"] end
            if #parts > 0 then d.sourcesText = table.concat(parts, ", ") end
        end
    end
    return d.sourcesText
end

-- Open LibItemDB's "Where to get it" window on the row's recipe scroll. Its rows
-- hand a place to Questbook when Questbook is installed (LibItemDB:WhereTrack),
-- so TOGPM never talks to Questbook itself.
function MissingRecipesTab:OpenWhere(entry)
    local idb = addon.GetItemDB and addon:GetItemDB()
    if not idb then return end
    local npcs = trainerIds(entry)
    if npcs and idb.OpenNpcWhereWindow then
        -- The plain spell name: the row's display name carries colour and marks.
        local name = addon.Spell.GetInfo(entry.spellId) or entry.name
        idb:OpenNpcWhereWindow(npcs, name and L["WhereTrainerTitleFormat"]:format(name) or nil, "Trainer")
    elseif idb.OpenWhereWindow and entry.itemId then
        idb:OpenWhereWindow(entry.itemId)
    end
end

-- The row's scroll as the last ItemDB scan saw it: copper, listings, age.
-- nil for a trainer-only recipe (no scroll) or one the scan did not see.
function MissingRecipesTab:AHPrice(entry)
    if not (entry.itemId and addon.Price and addon.Price.GetLastScanListing) then return nil end
    return addon.Price.GetLastScanListing(entry.itemId)
end

local function headerTip(desc)
    return desc and (desc .. " " .. (L["CraftSortHint"] or "Click to sort.")) or nil
end

function MissingRecipesTab:BuildRowList(host)
    return addon.W.RowList:New(host, {
        rowHeight      = ROW_HEIGHT,
        hoverHighlight = true,
        -- SortList orders the rows (profession groups first in the All view,
        -- unknown skill last in both directions); the header sets the key.
        externalSort   = true,
        onSortChanged  = function(key, desc) self:OnSortChanged(key, desc) end,
        onScroll       = function(_, offset) addon.GUI.ListScroll.Set("missing", offset) end,
        columns = {
            { key = "_icon", width = 22, iconSize = 14, iconTexCoord = true, sortable = false,
              icon = function(e) return self:RowDisplay(e).icon end },
            { key = "recipe", header = L["MissingColRecipe"],
              headerTip = headerTip(L["MissingHdrCountDesc"]),
              format = function(_, e) return self:RowDisplay(e).name end },
            { key = "skill", header = L["MissingColSkill"], width = 104,
              headerTip = headerTip(L["MissingHdrSkillDesc"]),
              -- spellId so a borrowed requiredSkill (Forever) cannot anchor the tiers.
              format = function(_, e) return addon.FormatSkillTiers(e.tiers, e.requiredSkill, e.spellId) end },
            -- Sized to the widest Sources text in the list, not a fixed 180:
            -- most rows read "Drop" or "Vendor", and every pixel this column
            -- does not need goes to the Recipe column.
            { key = "source", header = L["MissingColSource"], autoFit = true, minWidth = 60, gapBefore = 12,
              headerTip = headerTip(L["MissingHdrSourceDesc"]),
              format = function(_, e) return "|cffbfbfbf" .. self:SourcesText(e) .. "|r" end },
            -- On AH: the scroll's cheapest buyout at the last ItemDB scan,
            -- read from the scan store so it stays after the AH closes
            -- (Discord, 2026-10-24). Not cached on the row: a scan finishing
            -- repaints the list (SetAHRefresh) without rebuilding the rows.
            { key = "ahPrice", header = L["MissingColAH"], width = 90, align = "RIGHT", gapBefore = 8,
              headerTip = headerTip(L["MissingHdrAHDesc"]),
              format = function(_, e)
                  local copper = self:AHPrice(e)
                  return copper and addon.Price.Money(copper) or ""
              end },
            -- [Bank]: only when TOGBankClassic reports stock for this recipe
            -- scroll (trainer-only recipes have no scroll to bank).
            { key = "bankBtn", width = 60, button = true, sortable = false,
              show = function(e) return e.itemId and addon.Bank and addon.Bank.GetStock(e.itemId) > 0 end,
              text = function(e) return addon.Bank.ButtonText(e.itemId) end,
              tip  = function(e)
                  local body = L["TooltipBankDescScroll"]
                  local status = addon.Bank.StatusText(e.itemId)
                  if status then body = body .. "\n\n" .. status end
                  return L["TooltipBankTitle"], body
              end,
              onClick = function(e)
                  local d = self:RowDisplay(e)
                  addon.Bank.ShowRequestDialog(e.itemId, d.itemName or addon:ItemDisplayName(e.itemId), d.itemLink)
              end },
            -- [AH]: only once a scan has found live listings for the scroll.
            -- The click searches the Browse tab for it; with the AH closed,
            -- AH.SearchFor says so in chat.
            { key = "ahBtn", width = 36, button = true, sortable = false,
              show = function(e)
                  local listings = e.itemId and addon.AH and addon.AH.GetListingsFor(e.itemId)
                  return listings and (listings.count or 0) > 0 and self:RowDisplay(e).itemName ~= nil
              end,
              text = function() return "|cFF88CCFF[AH]|r" end,
              tip  = function() return L["TooltipAHTitle"], L["TooltipAHDescScroll"] end,
              onClick = function(e) addon.AH.SearchFor(self:RowDisplay(e).itemName) end },
            -- [Where]: the vendors, drops and zones for the scroll, from
            -- LibItemDB, with Questbook guiding when it is installed.
            { key = "whereBtn", width = 52, button = true, sortable = false,
              show = function(e) return self:HasWhere(e) end,
              text = function() return "|cFF88FF88" .. L["WhereBtn"] .. "|r" end,
              tip  = function(e)
                  return L["TooltipWhereTitle"],
                      self:WhereIsTrainers(e) and L["TooltipWhereDescTrainer"] or L["TooltipWhereDescScroll"]
              end,
              onClick = function(e) self:OpenWhere(e) end },
            -- [Guide]: Questbook routes to the best place in one click; only
            -- with Questbook installed.
            { key = "guideBtn", width = 52, button = true, sortable = false,
              show = function(e) return self:HasGuide(e) end,
              text = function() return "|cFFFFD100" .. L["GuideBtn"] .. "|r" end,
              tip  = function(e)
                  return L["TooltipGuideTitle"],
                      self:WhereIsTrainers(e) and L["TooltipGuideDescTrainer"] or L["TooltipGuideDesc"]
              end,
              onClick = function(e) self:Guide(e) end },
            -- [List]: adds the scroll to Personal Shopper's shopping list
            -- (PersonalShopper inbox d9ef2c52). Only with Personal Shopper's
            -- API present and a scroll to buy; trainer-only rows have none.
            { key = "listBtn", width = 44, button = true, sortable = false,
              show = function(e) return self:CanShopList(e) end,
              text = function() return "|cFFFFFFFF" .. L["ShopListBtn"] .. "|r" end,
              tip  = function() return L["TooltipShopListTitle"], L["TooltipShopListDesc"] end,
              onClick = function(e) self:AddToShoppingList(e) end },
        },
        onRowEnter = function(e, _, _, rowFrame) self:ShowRowTooltip(e, rowFrame) end,
        onRowLeave = function()
            addon.ItemLink.EndHover(GameTooltip)
            GameTooltip:Hide()
        end,
        onRowClick = function(e, _, _, button) self:ClickRow(e, button) end,
    })
end

-- The Sources sort key is the one that can cost real time: a row without
-- ProfessionDB sources asks LibItemDB for every place its scroll comes from
-- (HasWhere -> BuildWhereRows decodes each spawn and names each zone), and on
-- Retail that is nearly every row. Asking for all of them inside one sort is a
-- one-frame hitch proportional to the list (self-audit cd8c79f4 #1). So a sort
-- resolves keys for at most SOURCE_SLICE_MS, sorts with what is ready (a row
-- still waiting sorts by its ProfessionDB text, which BuildMissingList set to
-- "Unknown", so it sits among the U's until its key lands), and finishes
-- the rest one slice per frame, re-sorting once when every key is known.
local SOURCE_SLICE_MS = 4

-- Whether this row's Sources text still needs the LibItemDB lookup.
function MissingRecipesTab:SourceLookupPending(entry)
    return entry.itemId ~= nil and not entry.sources
        and self:RowDisplay(entry).sourcesText == nil
end

-- Resolve pending Sources keys until the slice budget runs out. True when
-- every row's key is now known.
function MissingRecipesTab:WarmSourceKeys(list)
    local now   = addon.Perf.now
    local start = now()
    for _, e in ipairs(list) do
        if self:SourceLookupPending(e) then
            if now() - start > SOURCE_SLICE_MS then return false end
            self:SourcesText(e)
        end
    end
    return true
end

-- Finish the Sources keys on later frames, then re-sort and redraw once. One
-- continuation per list; it gives up if the list was rebuilt or released, or
-- the player sorted by something else meanwhile.
function MissingRecipesTab:ScheduleSourceResort(list)
    if self._sourceResortList == list then return end
    self._sourceResortList = list
    -- Next frame: nothing in the game reports "a frame passed", and the work
    -- is this tab's own keys and list.
    -- writ:internal next-frame slice of our own sort keys; touches only our list
    C_Timer.After(0, function()
        if self._sourceResortList ~= list then return end
        self._sourceResortList = nil
        if self._list ~= list or self._sortCol ~= "source" then return end
        -- Another slice; sort and redraw only once nothing is left, so the
        -- rows do not shuffle on every frame of the warm.
        if not self:WarmSourceKeys(list) then
            self:ScheduleSourceResort(list)
            return
        end
        self:SortList(list)
        if self._rowList then self._rowList:SetData(list, true) end
    end)
end

-- A header click, reported by the list after it set its own key and arrow.
function MissingRecipesTab:OnSortChanged(key, desc)
    self._sortCol = key or "skill"
    self._sortAsc = not desc
    if self._list then
        self:SortList(self._list)
        if self._rowList then self._rowList:SetData(self._list, true) end
    end
end

-- Apply the active column sort to the (already search-filtered) list, in place.
-- Recipe name resolution mirrors the search filter: scroll-item name, then spell
-- name, then the stored fallback — best-effort for cold-cache items (they re-sort
-- correctly on the next refresh as the item cache fills). Skill keeps unknown
-- (nil) ranks last in BOTH directions so blank-data rows never bury the list.
function MissingRecipesTab:SortList(list)
    local col = self._sortCol
    if not col or type(list) ~= "table" then return end
    local asc = self._sortAsc == true

    -- Precompute the text sort key once per entry so the comparator doesn't call
    -- GetItemInfo O(n log n) times (skill sorts on the numeric field directly).
    if col == "source" and not self:WarmSourceKeys(list) then
        self:ScheduleSourceResort(list)
    end

    local key
    if col == "ahPrice" then
        -- Copper, resolved once per sort; a scroll the scan did not see sorts
        -- last in both directions, like an unknown skill.
        key = {}
        for _, e in ipairs(list) do key[e] = self:AHPrice(e) or false end
    elseif col == "recipe" or col == "source" then
        key = {}
        local idb = addon.GetItemDB and addon:GetItemDB()
        for _, e in ipairs(list) do
            if col == "recipe" then
                local n = (e.itemId and idb and idb:GetName(e.itemId))
                          or (e.itemId and addon.Item.GetInfo(e.itemId))
                          or addon.Spell.GetInfo(e.spellId)
                          or e.name or ""
                key[e] = tostring(n):lower()
            elseif self:SourceLookupPending(e) then
                key[e] = (e.sourcesText or ""):lower()
            else
                key[e] = self:SourcesText(e):lower()
            end
        end
    end

    local function cmp(x, y)
        if asc then return x < y else return x > y end
    end
    -- Effective learn skill = requiredSkill, falling back to the orange
    -- difficulty tier (tiers[1]) — the SAME resolution BuildMissingList's "Can
    -- learn now" gate uses (addon.LearnSkillFrom), so it also honours
    -- ProfessionDB's unanchored rule: tiers with no requiredSkill and an orange
    -- of 1 are placeholders, not a skill of 1, and sort with the unknowns. This
    -- used to read `e.tiers[1]` raw, which claimed to match the gate and did not.
    local function skillOf(e)
        return addon.LearnSkillFrom(e.requiredSkill, e.tiers)
    end
    local groupByProf = (self._profId == "all")
    table.sort(list, function(a, b)
        -- All-Professions view: keep recipes grouped by profession first (always
        -- A→Z, independent of the column sort direction), then sort within each
        -- profession by the chosen column.
        if groupByProf and a.profName ~= b.profName then
            return (a.profName or "") < (b.profName or "")
        end
        if col == "skill" then
            local ar, br = skillOf(a), skillOf(b)
            if ar ~= br then
                if ar == nil then return false end  -- unknown skill always last
                if br == nil then return true end
                return cmp(ar, br)
            end
        elseif col == "ahPrice" then
            local ka, kb = key[a], key[b]
            if ka ~= kb then
                if not ka then return false end  -- not on the AH always last
                if not kb then return true end
                return cmp(ka, kb)
            end
        else
            local ka, kb = key[a], key[b]
            if ka ~= kb then return cmp(ka, kb) end
        end
        return (a.spellId or 0) < (b.spellId or 0)  -- stable tiebreak
    end)
end

function MissingRecipesTab:FillList()
    local section = self._listSection
    if not section then return end
    -- A refresh that ends on a hint label must not leave the previous list
    -- showing under it; ParkList shows the host again when there are rows.
    if self._rowListHost then self._rowListHost:Hide() end
    self:SetCountText(nil)

    -- Empty / waiting-for-pick states
    if not self._profId or self._profId == 0 then
        local lbl = AceGUI:Create("Label")
        lbl:SetText(L["MissingPickProfession"])
        lbl:SetFullWidth(true)
        section:AddChild(lbl)
        return
    end

    local fullList
    local unreleased = 0
    if self._profId == "all" then
        -- Aggregate every profession in the current scope into one list, tagging
        -- each entry with its profId/name so the row can show a [Profession]
        -- prefix and SortList can group by profession. Ordering is handled by
        -- SortList below (profession-first in this view).
        local guildScope = (self._scope == "guild")
        local profIds = guildScope and GetGuildProfessions()
                                    or ProfessionsFor(self._charKey)
        fullList = {}
        for _, pid in ipairs(profIds) do
            if addon.recipeDB and addon.recipeDB[pid] then
                local sub, hidden = self:BuildFor(pid)
                local pname = addon.PROF_NAMES[pid] or tostring(pid)
                unreleased = unreleased + hidden
                for _, e in ipairs(sub) do
                    e.profId   = pid
                    e.profName = pname
                    fullList[#fullList + 1] = e
                end
            end
        end
    else
        if not (addon.recipeDB and addon.recipeDB[self._profId]) then
            local lbl = AceGUI:Create("Label")
            lbl:SetText(L["MissingNoData"])
            lbl:SetFullWidth(true)
            section:AddChild(lbl)
            return
        end
        fullList, unreleased = self:BuildFor(self._profId)
    end

    -- Apply search filter using GetItemInfo — its first return IS the item
    -- name (string). NOT GetItemInfoInstant (whose first return is the
    -- itemID number, not the name — using it here previously caused
    -- "attempt to index a number value" crashes). GetItemInfo can trigger
    -- an async load for uncached items; we wrap with a type check so
    -- unloaded items get skipped from the filter rather than crashing on
    -- :lower(). The rows themselves read LibItemDB, not the client cache; a
    -- row's hover (ShowRowTooltip) calls GetItemInfo and warms the cache, so
    -- the search matches more scroll names as more of them get cached.
    local list = fullList
    local filter = (self._searchText or ""):lower()
    if filter ~= "" then
        list = {}
        for _, entry in ipairs(fullList) do
            -- Search both the recipe-scroll item name (when one exists) AND
            -- the spell name as a fallback. The OR keeps trainer-only
            -- recipes searchable by their spell name even though they have
            -- no scroll item; lets the user find e.g. "Brown Linen Vest"
            -- regardless of whether the recipe is taught by a pattern or
            -- only by a trainer.
            local name = (entry.itemId and addon.Item.GetInfo(entry.itemId))
                         or addon.Spell.GetInfo(entry.spellId)
            local nameHit = type(name) == "string" and name:lower():find(filter, 1, true)
            -- Also match the effect text ("+5 Weapon Damage", "+12 Agility")
            -- so e.g. "5 damage" / "agility" find the right recipes.
            local effHit = entry.effect and entry.effect:lower():find(filter, 1, true)
            if nameHit or effHit then
                list[#list + 1] = entry
            end
        end
    end

    if self._vendorOnly then
        local kept = {}
        for _, entry in ipairs(list) do
            if self:SoldByVendor(entry) then kept[#kept + 1] = entry end
        end
        list = kept
    end

    self:SortList(list)
    self._list = list

    local brand = addon.BrandColor or "ffFF8000"

    -- Empty-state: no column headers, just the "everything's covered" line.
    if #list == 0 then
        local empty = AceGUI:Create("InteractiveLabel")
        local msg = (self._scope == "guild") and L["MissingGuildNoneFound"] or L["MissingNoneFound"]
        local allHidden = #fullList == 0 and unreleased > 0
        empty:SetText(allHidden and L["AllUnreleased"] or "|c" .. brand .. msg .. "|r")
        empty:SetFullWidth(true)
        section:AddChild(empty)
        return
    end

    -- The count ("12 Missing Recipes") goes in the window's status bar, as
    -- the Profit Planner's row count does: a header whose text changes with
    -- every search would rebuild the list's header and every row's cells.
    local noun
    if self._showAll then
        noun = (#list == 1) and L["MissingCountAllSingular"] or L["MissingCountAllPlural"]
    else
        noun = (#list == 1) and L["MissingCountSingular"] or L["MissingCountPlural"]
    end
    self:SetCountText("|c" .. brand .. string.format(L["MissingCountFormat"], #list, noun) .. "|r")

    if not addon.W then return end
    local rl = addon.GUI.ParkList(self, "_rowList", section, function(host)
        return self:BuildRowList(host)
    end)
    -- Keep the player's place across the rebuilds a guild-data refresh
    -- causes. Read before SetData, whose scroll-to-top is reported too.
    local saved = addon.GUI.ListScroll.Get("missing")
    rl:SetSort(self._sortCol, not self._sortAsc)
    rl:SetData(list)
    rl:SetScrollOffset(saved)
end

-- The count line lives in the main window's status bar. Written only while
-- this tab is the active one, so a stray refresh cannot overwrite another
-- tab's status; MainWindow:DrawTab restores the version on a switch.
function MissingRecipesTab:SetCountText(text)
    local mw = addon.MainWindow
    if mw and mw.activeTab == "missing" and mw.SetStatusSuffix then
        mw:SetStatusSuffix(text)
    end
end

-- (No GET_ITEM_INFO_RECEIVED handler by design.) Item names, quality colours
-- and icons are resolved synchronously from LibItemDB + ProfessionDB in
-- RowDisplay, so there is nothing to "fill in" when the WoW item cache
-- warms up. The tab therefore re-renders ONLY on real data changes
-- (GUILD_DATA_UPDATED via MainWindow:Refresh — e.g. a crafter learns a recipe),
-- not on the background item-load storm that used to fire several times a
-- second and creep the scroll.

-- The [AH] buttons follow ItemDB's scan results (addon.AH wipes them when the
-- AH closes); a repaint re-reads the [AH] column's `show`. Runs only while
-- this is the active tab of an open window (addon.GUI.SetAHRefresh).
addon.GUI.SetAHRefresh("missing", function()
    if MissingRecipesTab._rowList then MissingRecipesTab._rowList:Refresh() end
end)
