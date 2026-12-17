-- TOG Profession Master — Recipe client-validity gate
--
-- THE single implementation of "can this recipe exist on the running client?".
-- Every list that shows recipes calls this and nothing else re-implements it.
--
-- Why this file exists. The chain used to be written out twice — once in
-- GUI/BrowserTab.lua and once in GUI/MissingRecipesTab.lua — with a comment in
-- the Browser copy saying "pull the rules in here so the Browser tab agrees
-- with it". Two copies of one rule drift, and they did: the First Aid blacklist
-- (Netherweave / Heavy Netherweave Bandage, TBC recipes that survive every
-- generic Era gate) reached only the Browser, so both bandages showed as
-- "missing" on a Classic Era character. The TBC phase gate had drifted the
-- other way — Missing Recipes had it, the Browser did not. There is now one
-- copy and no way for a caller to apply a subset.
--
-- Structure matters as much as content: every check is an INDEPENDENT early
-- return, never an `elseif` chain. The old Missing Recipes version was a chain,
-- and its untagged-`spellId > 25000` branch could evaluate true without setting
-- `skip` — which short-circuited the branches below it and silently bypassed
-- the season, requiredSkill and phase gates. That failure mode is not
-- expressible here.
--
-- SCOPE. This answers "is this recipe real on this client", nothing else.
-- Per-character context — already known, rank-book consumed, spec can't learn
-- it, "can learn now" — stays in the calling tab, because it depends on which
-- character is being viewed and not on the client.

local _, addon = ...

local RecipeGate = {}
addon.RecipeGate = RecipeGate

-- Recipes at or above this ID on a Vanilla client are Season of Discovery /
-- Anniversary additions carried by the 1.15 client's shared tables. Every SoD
-- formula observed is 400k+; real Vanilla recipes are under ~30k.
local SOD_RECIPE_ID_MIN = 200000

-- Above this ID on a Vanilla client, an UNTAGGED recipe (no minExpansion) is
-- assumed post-Vanilla unless both its spell and its item resolve on the client.
local ERA_UNTAGGED_ID_MIN = 25000

-- Recipes that exist in the 1.15 client's spell tables — so they survive the
-- generic "does the spell resolve" gate — but cannot be learned on Era or
-- Anniversary. Keyed by profession, because the IDs are only wrong in context.
local ERA_BLACKLIST = {
	[185] = {                    -- Cooking
		[30047] = true,          -- Crystal Throat Lozenge (TBC)
	},
	[129] = {                    -- First Aid
		[27032] = true,          -- Netherweave Bandage (TBC)
		[27033] = true,          -- Heavy Netherweave Bandage (TBC)
	},
}

--- Expansion index (1=Vanilla … 5=MoP) and profession skill cap for the running
--- client. Unknown/newer clients fall through to the highest known profile
--- rather than hiding everything.
function RecipeGate:Client()
	if     addon.isVanilla then return 1, 300
	elseif addon.isTBC     then return 2, 375
	elseif addon.isWrath   then return 3, 450
	elseif addon.isCata    then return 4, 525
	elseif addon.isMoP     then return 5, 600
	end
	return 5, 600
end

--- TBC content-phase ceiling, or nil when the filter does not apply.
--- Only TBC ships `phase` tags, and the user sets the live phase in Settings.
local function tbcPhaseLimit()
	local Ace = addon.lib
	if addon.isTBC and Ace and Ace.db and Ace.db.profile then
		-- `or 4` -- show everything -- must match the DB default in
		-- TOGProfessionMaster.lua, which explains at length why the old `or 2`
		-- hid 194 real recipes. A fallback that disagrees with the default is
		-- the same bug wearing a second hat: it fires for exactly the profiles
		-- that never wrote the setting, which is every new install.
		return Ace.db.profile.tbcAnniversaryPhase or 4
	end
	return nil
end

--- Recipes AllTheThings files under "Never Implemented" — present in the
--- client's spell tables but never obtainable by any means, in any expansion.
--- Feature-detected: LibProfessionDB gained IsHiddenRecipe in MINOR 9, and an
--- older ProfessionDB simply leaves this check inert rather than erroring.
--- A `hidden` flag ProfessionDB BORROWED from another flavour (MINOR 13,
--- IsBorrowed(id, "hidden"), WoW Forever) does not hide: the operator's
--- direction is that borrowed values are shown and marked unconfirmed, and
--- hiding is the one rendering of a value that cannot be marked.
---
--- One reading of the flag, shared by the gate and by IsUnconfirmed below, so
--- "the gate let it through on a borrowed flag" and "the row is marked" can
--- never disagree. Answers nil (not hidden), "borrowed" or "hidden".
local function hiddenState(recipeId)
	-- Through the addon's one ProfessionDB accessor, the one addon.IsBorrowedValue
	-- and every other reader use, so there is a single way to find the library.
	local pdb = addon.GetProfessionDB and addon:GetProfessionDB()
	if not (pdb and pdb.IsHiddenRecipe and pdb:IsHiddenRecipe(recipeId)) then return nil end
	if pdb.IsBorrowed and pdb:IsBorrowed(recipeId, "hidden") then return "borrowed" end
	return "hidden"
end

local function isNeverImplemented(recipeId)
	return hiddenState(recipeId) == "hidden"
end

--- Is `recipeId` shown only because its "never implemented" flag was BORROWED
--- from another flavour (WoW Forever, LibProfessionDB MINOR 13)? Then the list
--- shows it -- IsValidOnClient lets it through -- but it may not exist in this
--- game, and the row and its tooltip say so (addon.UnconfirmedText).
---
--- false against a ProfessionDB without IsBorrowed (older than MINOR 13) and on
--- every client whose data borrows nothing, so nothing is marked there.
--- Cheap enough to call once per row at list-build time: a LibStub lookup and
--- two table reads, the same work IsValidOnClient already does per recipe.
function RecipeGate:IsUnconfirmed(recipeId)
	return hiddenState(recipeId) == "borrowed"
end

--- Is `recipeId` valid on the running client?
---
--- @param profId   number  profession id (the blacklists are per-profession)
--- @param recipeId number  recipe spell id
--- @param meta     table   the recipe's row from the recipe DB
--- @return boolean ok, string|nil reason  -- reason names the gate that rejected
function RecipeGate:IsValidOnClient(profId, recipeId, meta)
	if not meta then return false, "nometa" end

	-- Only the expansion index is a gate. The cap is deliberately NOT read here
	-- any more -- see the block further down that used to compare against it.
	local clientExp = self:Client()
	-- Era means "a Vanilla client that is not running Season of Discovery".
	-- IsSoD() only ever RELAXES these gates; this addon does not support SoD.
	-- WoW Forever is NOT Era even though its Interface (16001) makes isVanilla
	-- true: every Era gate below is a heuristic about the 1.15 client's shared
	-- spell tables, and Forever's data is built from its own DBC. Treated as
	-- Era, the SoD id floor hid every Forever-added recipe -- Brawler's Leather
	-- Gloves (1255130) missing from the Professions tab, operator 2026-11-17.
	local isEra = (clientExp == 1) and not addon:IsSoD()
		and not (addon.IsForeverClient and addon.IsForeverClient())

	if isEra and recipeId >= SOD_RECIPE_ID_MIN then
		return false, "sod"
	end
	-- DEFENSIVE ONLY: no shipped ProfessionDB file carries minExpansion (only
	-- the old all-expansion merge did; its build tool still can), because the
	-- data is flavour-scoped. Kept so a merged dataset could never leak later
	-- expansions onto an earlier client. Peer Review, thread 13bd501f.
	if meta.minExpansion and meta.minExpansion > clientExp then
		return false, "minExpansion"
	end
	-- Through addon.Spell.GetInfo: bare GetSpellInfo is the real function on the
	-- classic flavours, and WoW Forever has only C_Spell's (Compat.lua).
	if isEra and not addon.Spell.GetInfo(recipeId) then
		return false, "nospell"
	end
	if isEra then
		local byProf = ERA_BLACKLIST[profId]
		if byProf and byProf[recipeId] then return false, "blacklist" end
	end
	if isEra and (not meta.minExpansion) and recipeId > ERA_UNTAGGED_ID_MIN then
		-- Untagged high-ID recipe on Era: require BOTH the spell and an item to
		-- resolve. TBC recipes such as Crystal Throat Lozenge carry items in the
		-- shared 1.15 tables while having no spell on an Era client.
		-- No `GetItemInfoInstant and` in front of the resolver calls: with the
		-- deprecation-fallback CVar off that bare alias is nil while C_Item's
		-- copy answers, and the guard gated every untagged high-ID Era recipe
		-- out of the UI while the resolver could have resolved all of them
		-- (finding 30, the site with teeth). The resolver answers nil itself.
		local spellExists = addon.Spell.GetInfo(recipeId) ~= nil
		local itemExists  =
			(meta.itemId        and addon.Item.GetInfoInstant(meta.itemId)) or
			(meta.craftedItemId and addon.Item.GetInfoInstant(meta.craftedItemId))
		if not (spellExists and itemExists) then return false, "untagged" end
	end
	-- THE SKILL CAP IS NOT A GATE, and treating it as one hid twelve real TBC
	-- recipes -- every flask in the game among them. Reported 2026-08-14:
	-- "flask of blinding light is not showing up on tbc".
	--
	-- The rule used to be `meta.requiredSkill > clientMaxSkill -> reject`. It
	-- reads as an expansion check ("nobody on this client could ever need this
	-- much skill, so the recipe must be from a later one") and it is not one.
	-- Measured across all five shipped datasets, every recipe it rejected was a
	-- REAL recipe of that expansion whose skill number simply exceeds the
	-- nominal cap:
	--
	--   TBC     (cap 375): 12 of 2170, ALL Alchemy. 28580-28585 at 385 and
	--                      28586-28591 at 390 -- Super Rejuvenation and the six
	--                      flasks, i.e. Fortification, Mighty Restoration,
	--                      Relentless Assault, Blinding Light, Pure Death.
	--   Vanilla (cap 300): 14 of 1565. Thirteen are 6-and-7-digit SoD/Anniversary
	--                      ids already rejected by SOD_RECIPE_ID_MIN above, so
	--                      this rule was their SECOND rejection and never their
	--                      only one. The fourteenth is 24266 at 315 -- Gurubashi
	--                      Mojo Madness, a Zul'Gurub recipe a Vanilla player can
	--                      genuinely learn, hidden on Era all along.
	--   Wrath / Cata / Mists: none. The rule has never fired there.
	--
	-- So it caught nothing that another gate did not already catch, and hid
	-- thirteen real recipes to do it.
	--
	-- The premise was wrong twice over. The datasets are already flavour-scoped
	-- (every `_core` file opens `if not lib:IsGameVersion("TBC") then return end`),
	-- so a recipe reaching here IS a recipe of this expansion and its skill
	-- number cannot mean "wrong expansion"; and the TBC bandage leak this file's
	-- ERA_BLACKLIST exists for does NOT come through the Vanilla dataset --
	-- 27032/27033 are absent from `Data/Vanilla/_core/Firstaid.lua`, checked --
	-- so the cap was never what stood between Era and them.
	--
	-- What a too-high number actually means is that the DATA is wrong (nobody
	-- can reach 390 on a 375 client) or that the recipe is simply out of reach
	-- for now. Neither is this file's business: its scope note above says
	-- per-character reachability belongs to the calling tab. Raised with
	-- ProfessionDB separately as a data-accuracy question; it is not the cause
	-- of the disappearance and fixing the numbers would not have fixed this.
	--
	-- `clientMaxSkill` is still returned by Client() -- the tabs use it for the
	-- skill-tier bands -- it just no longer decides existence.
	local phaseLimit = tbcPhaseLimit()
	if phaseLimit and meta.phase and meta.phase > phaseLimit then
		return false, "phase"
	end
	if meta.season then
		return false, "season"
	end
	if isNeverImplemented(recipeId) then
		return false, "nyi"
	end
	return true, nil
end

local release = {}

local function releaseCache(idb)
	if release.idb ~= idb or release.recipeDB ~= addon.recipeDB then
		release = { idb = idb, recipeDB = addon.recipeDB, items = {}, recipes = {} }
	end
	return release
end

local function recipesMaking(cache, itemId)
	if not cache.makers then
		cache.makers = {}
		for profId, recipes in pairs(addon.recipeDB or {}) do
			for recipeId, meta in pairs(recipes) do
				local made = meta.craftedItemId
				if made and type(meta.reagents) == "table" and next(meta.reagents)
				   and RecipeGate:IsValidOnClient(profId, recipeId, meta) then
					local list = cache.makers[made] or {}
					list[#list + 1] = meta.reagents
					cache.makers[made] = list
				end
			end
		end
	end
	return cache.makers[itemId]
end

local function isItemReleased(cache, itemId, visiting)
	local top = visiting == nil
	if top and cache.items[itemId] ~= nil then return cache.items[itemId] end
	visiting = visiting or {}
	if visiting[itemId] then return true end
	visiting[itemId] = true

	local answer = cache.idb:IsItemReleased(itemId)
	if answer == nil then
		local sources = cache.idb.GetSources and cache.idb:GetSources(itemId)
		local makers  = not (sources and next(sources)) and recipesMaking(cache, itemId)
		answer = true
		if makers then
			answer = false
			for _, reagents in ipairs(makers) do
				local usable = true
				for reagentId in pairs(reagents) do
					if not isItemReleased(cache, reagentId, visiting) then usable = false; break end
				end
				if usable then answer = true; break end
			end
		end
	end

	visiting[itemId] = nil
	if top then cache.items[itemId] = answer end
	return answer
end

local function releaseDB()
	local idb = addon.GetItemDB and addon:GetItemDB()
	if idb and idb.HasReleaseData and idb.IsItemReleased and idb:HasReleaseData() then return idb end
	return nil
end

function RecipeGate:HasReleaseData()
	return releaseDB() ~= nil
end

function RecipeGate:ReleasedOnly()
	local db = addon.lib and addon.lib.db
	return self:HasReleaseData() and db ~= nil and db.profile.releasedOnly ~= false
end

function RecipeGate:SetReleasedOnly(on)
	addon.lib.db.profile.releasedOnly = on and true or false
end

function RecipeGate:IsReleased(profId, recipeId)
	local idb  = releaseDB()
	local prof = addon.recipeDB and addon.recipeDB[profId]
	local meta = prof and prof[recipeId]
	if not (idb and meta) then return true end

	local cache = releaseCache(idb)
	local memo  = cache.recipes[profId]
	if not memo then memo = {}; cache.recipes[profId] = memo end
	if memo[recipeId] ~= nil then return memo[recipeId] end

	local answer = true
	for reagentId in pairs(meta.reagents or {}) do
		if not isItemReleased(cache, reagentId) then answer = false; break end
	end
	if answer and meta.craftedItemId and idb:IsItemReleased(meta.craftedItemId) == false then
		answer = false
	end
	if answer and meta.itemId and idb:IsItemReleased(meta.itemId) == false then
		local sources = addon.sourceDB and addon.sourceDB[profId] and addon.sourceDB[profId][recipeId]
		answer = (sources and sources.trainer) and true or false
	end
	memo[recipeId] = answer
	return answer
end

local function knownRecipes(profId)
	local gdb   = addon.GetGuildDb and addon:GetGuildDb()
	local metas = addon.recipeDB and addon.recipeDB[profId] or {}
	local ids, crafted = {}, {}
	for key, entry in pairs(gdb and gdb.recipes and gdb.recipes[profId] or {}) do
		if entry.crafters and next(entry.crafters) then
			ids[key] = true
			if entry.spellId then
				ids[entry.spellId] = true
			elseif not metas[key] then
				crafted[key] = true
			end
		end
	end
	return function(id)
		local meta = metas[id]
		return ids[id] or (meta and meta.craftedItemId and crafted[meta.craftedItemId]) or false
	end
end

function RecipeGate:FilterReleased(rows, idField, profId)
	if not self:ReleasedOnly() then return rows, 0 end
	local known, out = {}, {}
	for _, row in ipairs(rows) do
		local prof, id = row.profId or profId, row[idField]
		known[prof] = known[prof] or knownRecipes(prof)
		if known[prof](id) or self:IsReleased(prof, id) then
			out[#out + 1] = row
		end
	end
	return out, #rows - #out
end
