-- The scans that establish what THIS character has: the profession registry and
-- the specialisation read.
--
-- The profession registry is the owner side of the dropped-profession fix, and
-- the guards on its DELETE path are what the specs below are really about. A
-- dropped profession has no trade-skill window to re-scan, so the only way it
-- ever leaves the guild's data is the owner noticing it is gone — which means a
-- wrong "gone" reading permanently destroys data the player still has. Hence:
-- delete only from a read that can be TRUSTED (locale-independent ids, or an
-- English client), and only when the profession is absent from TWO consecutive
-- such reads, because a partial skill-line read seconds after login looks
-- exactly like a drop.

---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb
local ME = "Testchar-Testrealm"

-- The character-panel skill lines the client reports.
local skillLines = {}

local function setSkills(list)
	skillLines = list or {}
	_G.GetNumSkillLines = function() return #skillLines end
	_G.GetSkillLineInfo = function(i)
		local s = skillLines[i]
		if not s then return nil end
		-- name(1), isHeader(2), isExpanded(3), rank(4), _, _, maxRank(7)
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
	_G.GetProfessions    = nil          -- Classic: no such API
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
		env.wow.knownSpells[10656] = true   -- Dragonscale LW (read through C_SpellBook)
		S:DetectSpecializations()
		assert.equal(10656, gdb.specializations[ME][165])
	end)

	it("prefers the finer Blacksmithing sub-spec over its parent", function()
		-- A swordsmith knows BOTH Weaponsmith and Swordsmith; the more specific
		-- one is what the Guild tab should break down by.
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
		-- A partial skill-line read moments after login looks exactly like a drop.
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
		-- The self-correcting half: a partial read flags it, the next full read
		-- clears the flag, so it is never deleted.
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
		-- A non-English client can't map skill-line NAMES to ids, so the read is
		-- unreliable and the delete path must not run at all.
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

	-- Discord 2026-10-24, German Era client: "the German client don't scan the
	-- profession". Era has no GetProfessions, so names went through the English
	-- map only; the client's own names now resolve through
	-- C_TradeSkillUI.GetTradeSkillDisplayName.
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
			assert.equal(171, S:ResolveProfessionId("Alchemy"))     -- English still works
			assert.is_nil(S:ResolveProfessionId("Verteidigung"))    -- Defense: not a profession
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
		-- Cata+ hands over skillLine ids directly, which is always trustworthy.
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
		-- Expanding a header fires SKILL_LINES_CHANGED, which would re-enter.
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
		-- The 3-return Classic signature: reading it as the 4-return modern one
		-- silently stored maxRank as the current rank for the addon's whole history.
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
		-- The profession table is still created (the scan ran); it just has no
		-- recipes in it.
		assert.same({}, gdb.recipes[171])
	end)
end)

-- WoW Forever's scan, through C_TradeSkillUI. In game 2026-09-29 every
-- profession switched to scanned "16 recipes" -- the Blacksmithing count -- and
-- was broadcast: the recipe list did not follow the open profession, and those
-- recipes were stored as the character's crafts in other professions.
describe("ScanModernTradeSkillInto (WoW Forever)", function()
	local SMITH, COOK = 164, 185
	local saved, open, changing

	before_each(function()
		saved = _G.C_TradeSkillUI
		open, changing = { id = COOK, name = "Cooking" }, false
		-- The list the client hands back still holds a Blacksmithing recipe (2663)
		-- beside the Cooking one (2538): the state the in-game log showed.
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

	-- Forever has no GetAllRecipeIDs, only the window's filtered list. A search
	-- or filter in the window made the scan treat a partial list as the whole
	-- profession: the character was removed from every recipe it did not show,
	-- and that shortened set was shared with the guild as authoritative.
	describe("on the filtered list (no GetAllRecipeIDs)", function()
		local T
		before_each(function()
			T = _G.C_TradeSkillUI
			T.GetAllRecipeIDs = nil
			T.GetFilteredRecipeIDs = function() return { 2538 } end
			-- A first, unfiltered scan already recorded 2538 and another
			-- Cooking recipe the filtered list will not show.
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

--- A LINKED trade skill -- someone in the guild has linked their window to you.
---
--- This whole entry point had NO spec, and the guard inside it -- "record it only
--- if the linker is a guildmate" -- had therefore never executed in either
--- direction. Found by the "does anything diagnose from an ABSENCE?" sweep the
--- harness asked consumers to run: `IsInGuild` is a STRICT membership check with
--- a live-scan fallback before the roster's first build, so an unready roster
--- answers "not a guildmate" for everybody, and the symptom is a linked window
--- that silently records nothing.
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
		-- The gate this describe exists for. A stranger's linked window is not
		-- guild data and must not enter the database under any key.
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
		-- The failure that would be worst and quietest: a linked window read as
		-- our own recipes, so the guild is told we know things we do not.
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
