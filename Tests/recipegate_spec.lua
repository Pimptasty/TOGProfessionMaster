---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, MR
local ME       = "Testchar-Testrealm"
local ALCHEMY  = 171
local FIRSTAID = 129
local COOKING  = 185

local savedFlags, savedGetItemInfoInstant

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	env.loadModule("Scanner.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	MR = env.loadModule("GUI/MissingRecipesTab.lua").MissingRecipesTab
end)

before_each(function()
	env.install()
	savedFlags = {
		isVanilla = ns.isVanilla, isTBC = ns.isTBC, isWrath = ns.isWrath,
		isCata = ns.isCata, isMoP = ns.isMoP,
	}
	savedGetItemInfoInstant = (_G.C_Item and _G.C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
	ns.isVanilla, ns.isTBC, ns.isWrath, ns.isCata, ns.isMoP = true, false, false, false, false
end)

after_each(function()
	for k, v in pairs(savedFlags) do ns[k] = v end
	env.itemAPI("GetItemInfoInstant", savedGetItemInfoInstant)
end)

local function gate(profId, id, meta)
	return ns.RecipeGate:IsValidOnClient(profId, id, meta)
end

describe("RecipeGate:Client", function()
	it("maps each supported client to its expansion index and skill cap", function()
		local cases = {
			{ flag = "isVanilla", exp = 1, cap = 300 },
			{ flag = "isTBC",     exp = 2, cap = 375 },
			{ flag = "isWrath",   exp = 3, cap = 450 },
			{ flag = "isCata",    exp = 4, cap = 525 },
			{ flag = "isMoP",     exp = 5, cap = 600 },
		}
		for _, c in ipairs(cases) do
			ns.isVanilla, ns.isTBC, ns.isWrath, ns.isCata, ns.isMoP = false, false, false, false, false
			ns[c.flag] = true
			local exp, cap = ns.RecipeGate:Client()
			assert.equal(c.exp, exp)
			assert.equal(c.cap, cap)
		end
	end)

	it("falls through to the newest profile on an unrecognised client", function()
		ns.isVanilla, ns.isTBC, ns.isWrath, ns.isCata, ns.isMoP = false, false, false, false, false
		local exp, cap = ns.RecipeGate:Client()
		assert.equal(5, exp)
		assert.equal(600, cap)
	end)
end)

describe("RecipeGate:IsValidOnClient — WoW Forever", function()
	local savedIsForever
	before_each(function()
		savedIsForever = ns.IsForeverClient
		ns.IsForeverClient = function() return true end
	end)
	after_each(function() ns.IsForeverClient = savedIsForever end)

	local BRAWLERS = { craftedItemId = 252494, itemId = 252777, requiredSkill = 75,
	                   reagents = { [1210] = 2, [2318] = 12, [2321] = 1, [4231] = 3, [249427] = 2 } }

	it("keeps a Forever-added recipe above the Season of Discovery id floor", function()
		env.spellsExist(1255130)
		local ok, why = gate(165, 1255130, BRAWLERS)
		assert.is_true(ok, why)
	end)

	it("applies none of the 1.15 Era table heuristics (no-spell, untagged high id)", function()
		local ok, why = gate(165, 1255130, BRAWLERS)
		assert.is_true(ok, why)
	end)

	it("still rejects a recipe with no row in the recipe DB", function()
		local ok, why = gate(165, 1255130, nil)
		assert.is_false(ok)
		assert.equal("nometa", why)
	end)

	it("still treats a 1.15 Era client as Era when Forever is not detected", function()
		ns.IsForeverClient = function() return false end
		env.spellsExist(1255130)
		local ok, why = gate(165, 1255130, BRAWLERS)
		assert.is_false(ok)
		assert.equal("sod", why)
	end)
end)

describe("RecipeGate:IsValidOnClient — Classic Era", function()
	it("passes an ordinary Vanilla recipe", function()
		env.spellsExist(2330)
		assert.is_true(gate(ALCHEMY, 2330, { name = "Minor Healing Potion", requiredSkill = 1 }))
	end)

	it("rejects a recipe with no row in the recipe DB", function()
		local ok, why = gate(ALCHEMY, 2330, nil)
		assert.is_false(ok)
		assert.equal("nometa", why)
	end)

	it("rejects Season of Discovery IDs", function()
		env.spellsExist(400001)
		local ok, why = gate(ALCHEMY, 400001, { name = "SoD rune" })
		assert.is_false(ok)
		assert.equal("sod", why)
	end)

	it("rejects a recipe tagged for a later expansion", function()
		env.spellsExist(53771)
		local ok, why = gate(ALCHEMY, 53771, { name = "Wrath transmute", minExpansion = 3 })
		assert.is_false(ok)
		assert.equal("minExpansion", why)
	end)

	it("rejects a recipe whose spell the client does not have", function()
		local ok, why = gate(ALCHEMY, 24238, { name = "Not on this client" })
		assert.is_false(ok)
		assert.equal("nospell", why)
	end)

	it("KEEPS a recipe whose requiredSkill is above the client's cap", function()
		env.spellsExist(2330)
		assert.is_true(gate(ALCHEMY, 2330, { name = "Above the cap", requiredSkill = 375 }))
	end)

	it("keeps the real TBC flask that was reported missing", function()
		ns.isVanilla, ns.isTBC = false, true
		env.spellsExist(28590)
		assert.is_true(gate(ALCHEMY, 28590, {
			name = "Flask of Blinding Light", craftedItemId = 22861, requiredSkill = 390,
		}))
	end)

	it("rejects seasonal content", function()
		env.spellsExist(2330)
		local ok, why = gate(ALCHEMY, 2330, { name = "Seasonal", season = 1 })
		assert.is_false(ok)
		assert.equal("season", why)
	end)

	it("rejects an untagged high-ID recipe whose item does not resolve", function()
		env.spellsExist(26000)
		env.itemAPI("GetItemInfoInstant", function() return nil end)
		local ok, why = gate(COOKING, 26000, { name = "Untagged post-Vanilla", craftedItemId = 22645 })
		assert.is_false(ok)
		assert.equal("untagged", why)
	end)

	it("passes an untagged high-ID recipe when both its spell and item resolve", function()
		env.spellsExist(26000)
		env.itemAPI("GetItemInfoInstant", function(id) return id end)
		assert.is_true(gate(COOKING, 26000, { name = "Untagged but real", craftedItemId = 22645 }))
	end)

	it("still passes it with the bare GetItemInfoInstant ABSENT and C_Item present (finding 30)", function()
		env.spellsExist(26000)
		env.itemAPI("GetItemInfoInstant", nil)
		_G.C_Item.GetItemInfoInstant = function(id) return id end
		assert.is_true(gate(COOKING, 26000, { name = "Untagged but real", craftedItemId = 22645 }))
	end)
end)

describe("RecipeGate — TBC recipes that survive every generic Era gate", function()
	before_each(function()
		env.itemAPI("GetItemInfoInstant", function(id) return id end)
	end)

	local LEAKS = {
		{ prof = FIRSTAID, id = 27032, name = "Netherweave Bandage" },
		{ prof = FIRSTAID, id = 27033, name = "Heavy Netherweave Bandage" },
		{ prof = COOKING,  id = 30047, name = "Crystal Throat Lozenge" },
	}

	for _, leak in ipairs(LEAKS) do
		it("rejects " .. leak.name .. " on Era", function()
			env.spellsExist(leak.id)
			local ok, why = gate(leak.prof, leak.id, { name = leak.name, craftedItemId = 21877 })
			assert.is_false(ok, leak.name .. " reached an Era recipe list")
			assert.equal("blacklist", why)
		end)

		it("keeps " .. leak.name .. " on a TBC client, where it is real", function()
			ns.isVanilla, ns.isTBC = false, true
			env.spellsExist(leak.id)
			assert.is_true(gate(leak.prof, leak.id, { name = leak.name, craftedItemId = 21877 }))
		end)
	end

	it("blacklists by profession, not by id alone", function()
		env.spellsExist(27032)
		assert.is_true(gate(ALCHEMY, 27032, { name = "Some alchemy recipe", craftedItemId = 21877 }))
	end)
end)

describe("RecipeGate — no gate can be short-circuited by an earlier one", function()
	before_each(function()
		env.itemAPI("GetItemInfoInstant", function(id) return id end)
		env.spellsExist(25704)
	end)

	it("still applies the season gate to an untagged high-ID recipe", function()
		local ok, why = gate(ALCHEMY, 25704, { name = "Untagged seasonal", craftedItemId = 21877, season = 1 })
		assert.is_false(ok)
		assert.equal("season", why)
	end)

	it("still applies the PHASE gate to an untagged high-ID recipe", function()
		ns.isVanilla, ns.isTBC = false, true
		ns.lib.db.profile.tbcAnniversaryPhase = 2
		env.spellsExist(25704)
		local ok, why = gate(ALCHEMY, 25704, {
			name = "Untagged, later phase", craftedItemId = 21877, phase = 5,
		})
		assert.is_false(ok)
		assert.equal("phase", why)
	end)
end)

describe("RecipeGate — TBC content phase", function()
	before_each(function()
		ns.isVanilla, ns.isTBC = false, true
		env.spellsExist(28596)
		ns.lib.db.profile.tbcAnniversaryPhase = 2
	end)

	it("rejects a recipe gated behind a phase that is not live", function()
		local ok, why = gate(ALCHEMY, 28596, { name = "Sunwell pattern", phase = 4 })
		assert.is_false(ok)
		assert.equal("phase", why)
	end)

	it("passes a recipe from the live phase", function()
		assert.is_true(gate(ALCHEMY, 28596, { name = "Launch pattern", phase = 2 }))
	end)

	it("passes a recipe carrying no phase tag at all", function()
		assert.is_true(gate(ALCHEMY, 28596, { name = "Untagged pattern" }))
	end)
end)

describe("RecipeGate -- the TBC phase filter is OPT-IN, not opt-out", function()
	before_each(function()
		ns.isVanilla, ns.isTBC = false, true
		env.spellsExist(28596)
	end)

	it("hides NOTHING on a profile that has never touched the setting", function()
		ns.lib.db.profile.tbcAnniversaryPhase = nil
		assert.is_true(gate(ALCHEMY, 28596, { name = "Sunwell pattern", phase = 4 }))
		assert.is_true(gate(ALCHEMY, 28596, { name = "Black Temple pattern", phase = 3 }))
	end)

	it("ships a DB default that hides nothing either", function()
		local defaults = ns.SETTINGS_DEFAULTS or (ns.lib and ns.lib.db
		                 and ns.lib.db.defaults and ns.lib.db.defaults.profile)
		assert.is_table(defaults)
		assert.equal(4, defaults.tbcAnniversaryPhase)
	end)

	it("still filters once the user opts in", function()
		ns.lib.db.profile.tbcAnniversaryPhase = 2
		local ok, why = gate(ALCHEMY, 28596, { name = "Sunwell pattern", phase = 4 })
		assert.is_false(ok)
		assert.equal("phase", why)
	end)
end)

describe("RecipeGate — never-implemented recipes", function()
	local savedLib

	before_each(function()
		env.spellsExist(2336)
		savedLib = LibStub.libs["LibProfessionDB-1.0"]
		ns._profDB = nil
	end)

	after_each(function()
		LibStub.libs["LibProfessionDB-1.0"] = savedLib
		ns._profDB = nil
	end)

	it("rejects a recipe ProfessionDB reports as never implemented", function()
		LibStub.libs["LibProfessionDB-1.0"] = {
			IsHiddenRecipe = function(_, id) return id == 2336 end,
		}
		local ok, why = gate(ALCHEMY, 2336, { name = "Elixir of Tongues", requiredSkill = 100 })
		assert.is_false(ok)
		assert.equal("nyi", why)
	end)

	it("passes a recipe the same ProfessionDB does not flag", function()
		LibStub.libs["LibProfessionDB-1.0"] = {
			IsHiddenRecipe = function(_, id) return id == 2336 end,
		}
		env.spellsExist(2330)
		assert.is_true(gate(ALCHEMY, 2330, { name = "Minor Healing Potion", requiredSkill = 1 }))
	end)

	it("stays inert against a ProfessionDB that predates IsHiddenRecipe", function()
		LibStub.libs["LibProfessionDB-1.0"] = { LoadNames = function() end }
		assert.is_true(gate(ALCHEMY, 2336, { name = "Elixir of Tongues", requiredSkill = 100 }))
	end)

	it("does not hide a recipe whose hidden flag is borrowed", function()
		LibStub.libs["LibProfessionDB-1.0"] = {
			IsHiddenRecipe = function(_, id) return id == 2336 end,
			IsBorrowed     = function(_, id, field) return id == 2336 and field == "hidden" and "Vanilla" or nil end,
		}
		assert.is_true(gate(ALCHEMY, 2336, { name = "Elixir of Tongues", requiredSkill = 100 }))
	end)

	it("still hides when only another field is borrowed", function()
		LibStub.libs["LibProfessionDB-1.0"] = {
			IsHiddenRecipe = function(_, id) return id == 2336 end,
			IsBorrowed     = function(_, _, field) return field == "requiredSkill" and "Vanilla" or nil end,
		}
		local ok, why = gate(ALCHEMY, 2336, { name = "Elixir of Tongues", requiredSkill = 100 })
		assert.is_false(ok)
		assert.equal("nyi", why)
	end)

	it("stays inert when ProfessionDB is not installed at all", function()
		LibStub.libs["LibProfessionDB-1.0"] = nil
		assert.is_true(gate(ALCHEMY, 2336, { name = "Elixir of Tongues", requiredSkill = 100 }))
	end)
end)

describe("RecipeGate -- Current release", function()
	local savedIdb, savedSources, savedIsForever, released, sources, hasData
	local PLAIN, NEEDS_UNRELEASED, CRAFTS_UNRELEASED, SCROLL_OUT, SCROLL_TRAINER = 1, 2, 3, 4, 5
	local NEEDS_INTERMEDIATE, MAKES_INTERMEDIATE, LOOP_A, LOOP_B, NEEDS_LOOP = 6, 7, 8, 9, 10
	local GATED, INTERMEDIATE, GATED_PRODUCT, GATED_SCROLL = 900, 901, 902, 903

	before_each(function()
		savedIdb, savedSources, savedIsForever = ns._itemDB, ns.sourceDB, ns.IsForeverClient
		ns.IsForeverClient = function() return true end
		released = { [GATED] = false, [GATED_PRODUCT] = false, [GATED_SCROLL] = false }
		sources, hasData = {}, true
		ns._itemDB = {
			IsReady        = function() return false end,
			HasReleaseData = function() return hasData end,
			IsItemReleased = function(_, id) return released[id] end,
			GetSources     = function(_, id) return sources[id] or {} end,
		}
		env.resetDb()
		ns.lib.db.profile.releasedOnly = nil
		env.setRecipeDB({ [ALCHEMY] = {
			[PLAIN]              = { reagents = { [10] = 1 }, craftedItemId = 11 },
			[NEEDS_UNRELEASED]   = { reagents = { [10] = 1, [GATED] = 2 }, craftedItemId = 12 },
			[CRAFTS_UNRELEASED]  = { reagents = { [10] = 1 }, craftedItemId = GATED_PRODUCT },
			[SCROLL_OUT]         = { reagents = { [10] = 1 }, craftedItemId = 13, itemId = GATED_SCROLL },
			[SCROLL_TRAINER]     = { reagents = { [10] = 1 }, craftedItemId = 14, itemId = GATED_SCROLL },
			[NEEDS_INTERMEDIATE] = { reagents = { [INTERMEDIATE] = 1 }, craftedItemId = 15 },
			[MAKES_INTERMEDIATE] = { reagents = { [GATED] = 1 }, craftedItemId = INTERMEDIATE },
			[LOOP_A]             = { reagents = { [21] = 1 }, craftedItemId = 20 },
			[LOOP_B]             = { reagents = { [20] = 1 }, craftedItemId = 21 },
			[NEEDS_LOOP]         = { reagents = { [20] = 1 }, craftedItemId = 22 },
		} })
		ns.sourceDB = { [ALCHEMY] = { [SCROLL_TRAINER] = { trainer = { 1 } }, [SCROLL_OUT] = { drop = { 1 } } } }
	end)

	after_each(function()
		ns._itemDB, ns.sourceDB, ns.IsForeverClient = savedIdb, savedSources, savedIsForever
		ns.lib.db.profile.releasedOnly = nil
	end)

	local function shown()
		local rows = {}
		for id = 1, 10 do rows[id] = { spellId = id } end
		local out = {}
		for _, row in ipairs(ns.RecipeGate:FilterReleased(rows, "spellId", ALCHEMY)) do out[#out + 1] = row.spellId end
		return out
	end

	it("hides recipes whose material, product or only scroll is not out, and is on by default", function()
		assert.is_true(ns.RecipeGate:ReleasedOnly())
		assert.same({ PLAIN, SCROLL_TRAINER, LOOP_A, LOOP_B, NEEDS_LOOP }, shown())
	end)

	it("keeps a crafted material that also has a known place it comes from", function()
		sources[INTERMEDIATE] = { { instance = "Somewhere" } }
		assert.is_true(ns.RecipeGate:IsReleased(ALCHEMY, NEEDS_INTERMEDIATE))
	end)

	it("shows everything once switched off, and remembers it", function()
		ns.RecipeGate:SetReleasedOnly(false)
		assert.is_false(ns.lib.db.profile.releasedOnly)
		assert.equal(10, #shown())
		ns.RecipeGate:SetReleasedOnly(true)
		assert.equal(5, #shown())
	end)

	it("always shows a recipe somebody already knows", function()
		ns:GetGuildDb().recipes[ALCHEMY] = { [NEEDS_UNRELEASED] = { crafters = { [ME] = true } },
			[SCROLL_OUT] = { crafters = {} } }
		assert.same({ PLAIN, NEEDS_UNRELEASED, SCROLL_TRAINER, LOOP_A, LOOP_B, NEEDS_LOOP }, shown())
	end)

	it("recognises a known recipe stored under its crafted item or carrying its spell id", function()
		ns:GetGuildDb().recipes[ALCHEMY] = {
			[12]  = { crafters = { [ME] = true } },
			[777] = { spellId = CRAFTS_UNRELEASED, crafters = { [ME] = true } },
			[13]  = { crafters = {} },
		}
		assert.same({ PLAIN, NEEDS_UNRELEASED, CRAFTS_UNRELEASED, SCROLL_TRAINER, LOOP_A, LOOP_B, NEEDS_LOOP }, shown())
	end)

	it("does not read a spell-id key as a crafted item id", function()
		ns.recipeDB[ALCHEMY][NEEDS_UNRELEASED].craftedItemId = PLAIN
		ns:GetGuildDb().recipes[ALCHEMY] = { [PLAIN] = { crafters = { [ME] = true } } }
		assert.same({ PLAIN, SCROLL_TRAINER, LOOP_A, LOOP_B, NEEDS_LOOP }, shown())
	end)

	it("does not count a recipe this game version lacks as a way to make a material", function()
		local row = { reagents = { [10] = 1 }, craftedItemId = INTERMEDIATE }
		ns.recipeDB[ALCHEMY][11] = row
		assert.is_true(ns.RecipeGate:IsReleased(ALCHEMY, NEEDS_INTERMEDIATE))
		row.season = 1
		env.setRecipeDB({ [ALCHEMY] = ns.recipeDB[ALCHEMY] })
		assert.is_false(ns.RecipeGate:IsReleased(ALCHEMY, NEEDS_INTERMEDIATE))
	end)

	it("says how many rows it hid", function()
		local rows = { { spellId = PLAIN }, { spellId = NEEDS_UNRELEASED } }
		assert.equal(1, (select(2, ns.RecipeGate:FilterReleased(rows, "spellId", ALCHEMY))))
		ns.RecipeGate:SetReleasedOnly(false)
		assert.equal(0, (select(2, ns.RecipeGate:FilterReleased(rows, "spellId", ALCHEMY))))
	end)

	it("hides nothing without release data, an ItemDB, or an ItemDB that has the question", function()
		hasData = false
		assert.is_false(ns.RecipeGate:ReleasedOnly())
		assert.equal(10, #shown())
		ns._itemDB = {}
		assert.equal(10, #shown())
		ns._itemDB = false
		assert.equal(10, #shown())
		assert.is_true(ns.RecipeGate:IsReleased(ALCHEMY, NEEDS_UNRELEASED))
	end)

	it("treats a recipe missing from the recipe data as released", function()
		assert.is_true(ns.RecipeGate:IsReleased(ALCHEMY, 12345))
		assert.is_true(ns.RecipeGate:IsReleased(99999, PLAIN))
	end)

	it("filters the Missing Recipes rows and leaves the export alone", function()
		ns.isVanilla, ns.isTBC = false, true
		ns:GetGuildDb().skills[ME] = { [ALCHEMY] = { skillRank = 300, skillMax = 300 } }
		local saved = { MR._scope, MR._charKey, MR._includeTrainer, MR._canLearnOnly, MR._showAll }
		MR._scope, MR._charKey, MR._includeTrainer, MR._canLearnOnly, MR._showAll = "char", ME, true, false, false
		local full, rows = MR._BuildMissingList(ME, ALCHEMY, true, false, false, "char"), MR:BuildFor(ALCHEMY)
		MR._scope, MR._charKey, MR._includeTrainer, MR._canLearnOnly, MR._showAll = unpack(saved, 1, 5)
		assert.equal(10, #full)
		assert.equal(5, #rows)
	end)

	it("adds the toolbar box only where there is release data, bound to the one shared switch", function()
		local GUI = env.aceGUI()
		local toolbar, changed = GUI:Create("SimpleGroup"), 0
		local slot, rec = ns.GUI.ToolbarReleasedOnly({}, toolbar, function() changed = changed + 1 end)
		assert.is_truthy(slot)
		assert.is_true(rec.opts.get())
		rec.opts.set(false)
		assert.equal(1, changed)
		assert.is_false(ns.RecipeGate:ReleasedOnly())
		hasData = false
		assert.is_nil(ns.GUI.ToolbarReleasedOnly({}, toolbar, function() end))
		GUI:Release(toolbar)
	end)
end)

describe("Missing Recipes applies the shared gate", function()
	it("does not offer Netherweave bandages to an Era First Aid character", function()
		_G.GetItemInfoInstant = function(id) return id end
		_G.GetItemInfo = function() return nil end
		_G.GetItemIcon = function() return nil end
		env.spellsExist(3275, 27032, 27033)
		local gdb = env.resetDb()
		env.roster({ { name = "Testchar", isOnline = true } })
		env.setRecipeDB({
			[FIRSTAID] = {
				[3275]  = { name = "Linen Bandage",             craftedItemId = 1251,  requiredSkill = 1 },
				[27032] = { name = "Netherweave Bandage",       craftedItemId = 21990, requiredSkill = 330 },
				[27033] = { name = "Heavy Netherweave Bandage", craftedItemId = 21991, requiredSkill = 360 },
			},
		})
		ns.sourceDB = { [FIRSTAID] = {} }
		gdb.skills[ME] = { [FIRSTAID] = { skillRank = 150, skillMax = 300 } }
		gdb.accountChars[ME] = true

		local seen = {}
		for _, row in ipairs(MR._BuildMissingList(ME, FIRSTAID, true, false, false, "char")) do
			seen[row.spellId] = true
		end
		assert.is_true(seen[3275], "the real Vanilla bandage should still be listed")
		assert.is_nil(seen[27032], "Netherweave Bandage is a TBC recipe and cannot be learned on Era")
		assert.is_nil(seen[27033], "Heavy Netherweave Bandage is a TBC recipe and cannot be learned on Era")
	end)
end)

describe("the gate has exactly one implementation", function()
	local TABS = { "GUI/BrowserTab.lua", "GUI/MissingRecipesTab.lua" }

	local function code(path)
		local f = assert(io.open(path, "r"), "missing source file: " .. path)
		local body = f:read("*a")
		f:close()
		body = body:gsub("%-%-%[%[.-%]%]", " ")
		body = body:gsub("%-%-[^\n]*", " ")
		return body
	end

	for _, path in ipairs(TABS) do
		it(path .. " calls the shared gate", function()
			assert.is_truthy(code(path):find("RecipeGate:IsValidOnClient", 1, true),
				path .. " no longer routes through addon.RecipeGate — its recipe list "
				.. "can now disagree with every other list in the addon")
		end)
	end

	local FORBIDDEN = {
		["200000"]      = "the Season of Discovery ID floor",
		["30047"]       = "the Crystal Throat Lozenge blacklist entry",
		["27032"]       = "the Netherweave Bandage blacklist entry",
		["27033"]       = "the Heavy Netherweave Bandage blacklist entry",
		["minExpansion"] = "the cross-expansion tag check",
	}

	for _, path in ipairs(TABS) do
		local body
		setup(function() body = code(path) end)
		for needle, what in pairs(FORBIDDEN) do
			it(path .. " does not re-inline " .. what, function()
				assert.is_nil(body:find(needle, 1, true),
					path .. " mentions `" .. needle .. "` in CODE. That belongs to "
					.. "Modules/RecipeGate.lua alone — a second copy is how the First "
					.. "Aid blacklist came to exist in one tab and not the other.")
			end)
		end
	end
end)
