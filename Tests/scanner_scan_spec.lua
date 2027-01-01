---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb
local ME = "Testchar-Testrealm"

local skillLines = {}

local function setSkills(list)
	skillLines = list or {}
	_G.GetNumSkillLines = function() return #skillLines end
	_G.GetSkillLineInfo = function(i)
		local s = skillLines[i]
		if not s then return nil end
		return s.name, s.header or false, true, s.rank or 0, 0, 0, s.max or 300
	end
end

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	S = env.loadModule("Scanner.lua").Scanner
end)

before_each(function()
	env.install()
	gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true } })
	env.setRecipeDB({})
	S.DS = nil
	S._scanningGather  = nil
	S._dropCandidates  = nil
	_G.GetProfessions    = nil
	_G.GetProfessionInfo = nil
	_G.ExpandSkillHeader = function(_index) end
	setSkills({})
end)

describe("DetectSpecializations", function()
	it("records nothing for a character with no specialisation", function()
		S:DetectSpecializations()
		assert.same({}, gdb.specializations[ME])
	end)

	it("records the spec spell the character knows", function()
		env.wow.knownSpells[10656] = true
		S:DetectSpecializations()
		assert.equal(10656, gdb.specializations[ME][165])
	end)

	it("prefers the finer Blacksmithing sub-spec over its parent", function()
		env.wow.knownSpells[17039], env.wow.knownSpells[9787] = true, true
		S:DetectSpecializations()
		assert.equal(17039, gdb.specializations[ME][164])
	end)

	it("replaces a previous reading rather than accumulating", function()
		gdb.specializations[ME] = { [165] = 10658 }
		S:DetectSpecializations()
		assert.same({}, gdb.specializations[ME])
	end)
end)

describe("ScanGatheringProfessions", function()
	it("does nothing without the skill-line API", function()
		_G.GetNumSkillLines = nil
		local ok = pcall(function() S:ScanGatheringProfessions() end)
		assert.is_true(ok)
	end)

	it("records every profession the character holds, at its real rank", function()
		setSkills({
			{ name = "Professions", header = true },
			{ name = "Herbalism", rank = 225, max = 300 },
			{ name = "Alchemy",   rank = 300, max = 300 },
		})
		S:ScanGatheringProfessions()
		assert.same({ skillRank = 225, skillMax = 300 }, gdb.skills[ME][182])
		assert.same({ skillRank = 300, skillMax = 300 }, gdb.skills[ME][171])
	end)

	it("expands collapsed headers first, or the children are invisible", function()
		local expanded = false
		_G.ExpandSkillHeader = function(_index) expanded = true end
		setSkills({ { name = "Herbalism", rank = 1, max = 300 } })
		S:ScanGatheringProfessions()
		assert.is_true(expanded)
	end)

	it("updates a rank that has changed", function()
		gdb.skills[ME] = { [182] = { skillRank = 100, skillMax = 300 } }
		setSkills({ { name = "Herbalism", rank = 225, max = 300 } })
		S:ScanGatheringProfessions()
		assert.equal(225, gdb.skills[ME][182].skillRank)
	end)

	it("ignores skill lines that are not professions", function()
		setSkills({ { name = "Defense", rank = 300, max = 300 } })
		S:ScanGatheringProfessions()
		assert.same({}, gdb.skills[ME])
	end)

	it("does NOT drop a missing profession on the first read", function()
		gdb.skills[ME] = { [182] = { skillRank = 225, skillMax = 300 } }
		setSkills({ { name = "Alchemy", rank = 300, max = 300 } })
		S:ScanGatheringProfessions()
		assert.is_true(gdb.skills[ME][182] ~= nil)
	end)

	it("drops it once a SECOND read confirms it is gone", function()
		gdb.skills[ME] = { [182] = { skillRank = 225, skillMax = 300 } }
		setSkills({ { name = "Alchemy", rank = 300, max = 300 } })
		S:ScanGatheringProfessions()
		S._scanningGather = nil
		S:ScanGatheringProfessions()
		assert.is_nil(gdb.skills[ME][182])
	end)

	it("confirms a missing profession on its own, three seconds later", function()
		gdb.skills[ME] = { [182] = { skillRank = 225, skillMax = 300 } }
		setSkills({ { name = "Alchemy", rank = 300, max = 300 } })
		S._dropConfirmTimer = nil
		S:ScanGatheringProfessions()
		assert.is_truthy(S._dropConfirmTimer)
		assert.is_table(gdb.skills[ME][182])
		env.wow.flushTimers()
		assert.is_nil(S._dropConfirmTimer)
		assert.is_nil(gdb.skills[ME][182])
		assert.is_table(gdb.skills[ME][171])
	end)

	it("forgets the candidate when the profession comes back", function()
		gdb.skills[ME] = { [182] = { skillRank = 225, skillMax = 300 } }
		setSkills({ { name = "Alchemy", rank = 300, max = 300 } })
		S:ScanGatheringProfessions()
		S._scanningGather = nil
		setSkills({ { name = "Alchemy", rank = 300, max = 300 },
		            { name = "Herbalism", rank = 225, max = 300 } })
		S:ScanGatheringProfessions()
		S._scanningGather = nil
		setSkills({ { name = "Alchemy", rank = 300, max = 300 } })
		S:ScanGatheringProfessions()
		assert.is_true(gdb.skills[ME][182] ~= nil)
	end)

	it("never deletes from a read it cannot trust", function()
		local realGetLocale = _G.GetLocale
		_G.GetLocale = function() return "frFR" end
		gdb.skills[ME] = { [182] = { skillRank = 225, skillMax = 300 } }
		setSkills({ { name = "Alchimie", rank = 300, max = 300 } })
		S:ScanGatheringProfessions()
		S._scanningGather = nil
		S:ScanGatheringProfessions()
		_G.GetLocale = realGetLocale
		assert.is_true(gdb.skills[ME][182] ~= nil)
	end)

	describe("on a non-English client", function()
		local saved, savedLocale
		local GERMAN = { [171] = "Alchimie", [182] = "Kräuterkunde", [197] = "Schneiderei",
		                 [333] = "Verzauberkunst" }

		before_each(function()
			saved, savedLocale = _G.C_TradeSkillUI, _G.GetLocale
			_G.C_TradeSkillUI = { GetTradeSkillDisplayName = function(id) return GERMAN[id] end }
			_G.GetLocale = function() return "deDE" end
			S._ResetLocalizedProfessionNames()
		end)

		after_each(function()
			_G.C_TradeSkillUI, _G.GetLocale = saved, savedLocale
			S._ResetLocalizedProfessionNames()
		end)

		it("resolves the client's own profession names to their ids", function()
			assert.equal(197, S:ResolveProfessionId("Schneiderei"))
			assert.equal(333, S:ResolveProfessionId("Verzauberkunst"))
			assert.equal(171, S:ResolveProfessionId("Alchemy"))
			assert.is_nil(S:ResolveProfessionId("Verteidigung"))
		end)

		it("records the professions a German character holds", function()
			setSkills({
				{ name = "Berufe", header = true },
				{ name = "Kräuterkunde", rank = 225, max = 300 },
				{ name = "Alchimie",     rank = 300, max = 300 },
			})
			S:ScanGatheringProfessions()
			assert.same({ skillRank = 225, skillMax = 300 }, gdb.skills[ME][182])
			assert.same({ skillRank = 300, skillMax = 300 }, gdb.skills[ME][171])
		end)

		it("still never deletes from a non-English read", function()
			gdb.skills[ME] = { [182] = { skillRank = 225, skillMax = 300 } }
			setSkills({ { name = "Alchimie", rank = 300, max = 300 } })
			S:ScanGatheringProfessions()
			S._scanningGather = nil
			S:ScanGatheringProfessions()
			assert.is_true(gdb.skills[ME][182] ~= nil)
		end)

		it("resolves nothing extra when the client lacks the API", function()
			_G.C_TradeSkillUI = nil
			S._ResetLocalizedProfessionNames()
			assert.is_nil(S:ResolveProfessionId("Schneiderei"))
			assert.equal(197, S:ResolveProfessionId("Tailoring"))
		end)

		it("survives the API raising", function()
			_G.C_TradeSkillUI = { GetTradeSkillDisplayName = function() error("boom") end }
			S._ResetLocalizedProfessionNames()
			assert.is_nil(S:ResolveProfessionId("Schneiderei"))
		end)
	end)

	it("uses the locale-independent ids where the client offers them", function()
		_G.GetProfessions = function() return 1, 2 end
		_G.GetProfessionInfo = function(idx)
			if idx == 1 then return "Alchemy", nil, 300, 300, nil, nil, 171 end
			return "Herbalism", nil, 225, 300, nil, nil, 182
		end
		S:ScanGatheringProfessions()
		assert.same({ skillRank = 300, skillMax = 300 }, gdb.skills[ME][171])
		assert.same({ skillRank = 225, skillMax = 300 }, gdb.skills[ME][182])
	end)

	it("guards against re-entering itself", function()
		local depth, maxDepth = 0, 0
		setSkills({ { name = "Herbalism", rank = 1, max = 300 } })
		_G.ExpandSkillHeader = function(_index)
			depth = depth + 1
			if depth > maxDepth then maxDepth = depth end
			S:ScanGatheringProfessions()
			depth = depth - 1
		end
		S:ScanGatheringProfessions()
		assert.equal(1, maxDepth)
	end)
end)

describe("ScanTradeSkillInto", function()
	before_each(function()
		_G.GetTradeSkillLine = function() return "Alchemy", 267, 300 end
		_G.GetNumTradeSkills = function() return 1 end
		_G.GetTradeSkillInfo = function(_index) return "Minor Healing Potion", "optimal", 5, true end
		_G.GetTradeSkillRecipeLink = function(_index) return "|Henchant:2330|h" end
		_G.GetTradeSkillItemLink = function(_index) return nil end
		_G.ExpandTradeSkillSubClass = nil
		env.setRecipeDB({ [171] = { [2330] = { name = "Minor Healing Potion", craftedItemId = 118 } } })
	end)

	it("records the character's real rank and cap", function()
		S:ScanTradeSkillInto(ME)
		assert.same({ skillRank = 267, skillMax = 300 }, gdb.skills[ME][171])
	end)

	it("stores the recipe against the character", function()
		S:ScanTradeSkillInto(ME)
		assert.is_true(gdb.recipes[171][2330].crafters[ME] ~= nil)
	end)

	it("stamps the profession's scan time", function()
		env.serverTime = 4242
		S:ScanTradeSkillInto(ME)
		assert.equal(4242, gdb.lastScan[ME][171])
	end)

	it("ignores a window that has not resolved yet", function()
		_G.GetTradeSkillLine = function() return "UNKNOWN" end
		S:ScanTradeSkillInto(ME)
		assert.is_nil(gdb.skills[ME])
	end)

	it("ignores a profession name it cannot resolve", function()
		_G.GetTradeSkillLine = function() return "Basket Weaving", 1, 1 end
		S:ScanTradeSkillInto(ME)
		assert.is_nil(gdb.skills[ME])
	end)

	it("skips rows that are headers rather than recipes", function()
		_G.GetTradeSkillInfo = function(_index) return "Potions", "header", 0, true end
		S:ScanTradeSkillInto(ME)
		assert.same({}, gdb.recipes[171])
	end)
end)

describe("ScanModernTradeSkillInto (WoW Forever)", function()
	local SMITH, COOK = 164, 185
	local saved, open, changing

	before_each(function()
		saved = _G.C_TradeSkillUI
		open, changing = { id = COOK, name = "Cooking" }, false
		local lineOf = { [2538] = COOK, [2663] = SMITH }
		_G.C_TradeSkillUI = {
			IsDataSourceChanging = function() return changing end,
			GetBaseProfessionInfo = function()
				return { professionID = open.id, professionName = open.name, skillLevel = 34, maxSkillLevel = 75 }
			end,
			GetChildProfessionInfo = function() return { professionID = 0, professionName = "" } end,
			GetAllRecipeIDs = function() return { 2538, 2663 } end,
			GetRecipeInfo = function(id) return { recipeID = id, learned = true } end,
			GetTradeSkillLineForRecipe = function(id) return lineOf[id], "", nil end,
		}
	end)

	after_each(function() _G.C_TradeSkillUI = saved end)

	it("stores only the recipes the client places in the open profession", function()
		S:ScanModernTradeSkillInto(ME)
		assert.is_not_nil(gdb.recipes[COOK][2538].crafters[ME])
		assert.is_nil(gdb.recipes[COOK][2663])
	end)

	it("scans nothing while the client is still switching profession", function()
		changing = true
		S:ScanModernTradeSkillInto(ME)
		assert.is_nil(gdb.recipes[COOK])
		changing = false
		S:ScanModernTradeSkillInto(ME)
		assert.is_not_nil(gdb.recipes[COOK])
	end)

	it("keeps a recipe the client cannot place, as the scan always did", function()
		_G.C_TradeSkillUI.GetTradeSkillLineForRecipe = function() return nil end
		S:ScanModernTradeSkillInto(ME)
		assert.is_not_nil(gdb.recipes[COOK][2663].crafters[ME])
	end)

	describe("on the filtered list (no GetAllRecipeIDs)", function()
		local T
		before_each(function()
			T = _G.C_TradeSkillUI
			T.GetAllRecipeIDs = nil
			T.GetFilteredRecipeIDs = function() return { 2538 } end
			gdb.recipes[COOK] = { [2539] = { crafters = { [ME] = "home" } } }
		end)

		it("re-derives the profession when no filter is active", function()
			S:ScanModernTradeSkillInto(ME)
			assert.is_not_nil(gdb.recipes[COOK][2538].crafters[ME])
			assert.is_nil(gdb.recipes[COOK][2539].crafters[ME])
		end)

		local FILTERS = {
			["a search term"]          = function() T.GetRecipeItemNameFilter = function() return "Spice" end end,
			["learned recipes hidden"] = function() T.GetShowLearned = function() return false end end,
			["only makeable"]          = function() T.GetOnlyShowMakeableRecipes = function() return true end end,
			["only skill-ups"]         = function() T.GetOnlyShowSkillUpRecipes = function() return true end end,
			["only first crafts"]      = function() T.GetOnlyShowFirstCraftRecipes = function() return true end end,
			["an inventory slot"]      = function() T.AreAnyInventorySlotsFiltered = function() return true end end,
			["a category"]             = function() T.AnyRecipeCategoriesFiltered = function() return true end end,
			["a source type"]          = function()
				_G.C_PetJournal = { GetNumPetSources = function() return 2 end }
				T.IsAnyRecipeFromSource = function() return true end
				T.IsRecipeSourceTypeFiltered = function(i) return i == 2 end
			end,
		}
		for label, apply in pairs(FILTERS) do
			it("leaves the stored set alone while " .. label .. " filters the window", function()
				apply()
				finally(function() _G.C_PetJournal = nil end)
				S:ScanModernTradeSkillInto(ME)
				assert.equal("home", gdb.recipes[COOK][2539].crafters[ME])
				assert.is_nil(gdb.recipes[COOK][2538])
			end)
		end

		it("is not filtered by an empty search box", function()
			T.GetRecipeItemNameFilter = function() return "" end
			T.GetShowLearned = function() return true end
			assert.is_false(ns:ModernRecipeListFiltered())
		end)
	end)
end)

describe("OnTradeSkillEvent -- a linked window", function()
	before_each(function()
		env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = true } })
		S.GuildRoster = ns.Scanner.GuildRoster
		_G.UnitAffectingCombat = function() return false end
		env.tradeSkillSession("Alchemy", {
			{ name = "Minor Healing Potion", link = "|Henchant:2330|h[Minor Healing Potion]|h" },
		})
	end)

	it("records a guildmate's linked window under THEIR key, not ours", function()
		_G.IsTradeSkillLinked = function() return true, "Bob" end
		S:OnTradeSkillEvent()
		assert.is_not_nil(gdb.skills["Bob-Testrealm"])
		assert.is_nil(gdb.skills[ME])
	end)

	it("records NOTHING for someone who is not in the guild", function()
		local stranger = "Stranger"
		_G.IsTradeSkillLinked = function() return true, stranger end
		S:OnTradeSkillEvent()
		assert.is_nil(gdb.skills[stranger .. "-Testrealm"])
		assert.is_nil(gdb.skills[ME])
	end)

	it("records nothing when no roster library is loaded at all", function()
		S.GuildRoster = nil
		_G.IsTradeSkillLinked = function() return true, "Bob" end
		S:OnTradeSkillEvent()
		assert.is_nil(gdb.skills["Bob-Testrealm"])
	end)

	it("never falls through to scanning a linked window into OUR OWN key", function()
		_G.IsTradeSkillLinked = function() return true, "Stranger" end
		S:OnTradeSkillEvent()
		assert.is_nil(gdb.recipes[171])
	end)

	it("scans into our own key when the window is NOT linked", function()
		_G.IsTradeSkillLinked = function() return false end
		S:OnTradeSkillEvent()
		assert.is_not_nil(gdb.skills[ME])
	end)

	it("does nothing at all while in combat", function()
		_G.UnitAffectingCombat = function() return true end
		_G.IsTradeSkillLinked = function() return false end
		S:OnTradeSkillEvent()
		assert.is_nil(gdb.skills[ME])
	end)
end)
