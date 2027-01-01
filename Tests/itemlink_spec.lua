---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, IL, saved, calls

local LINK = "|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r"

setup(function()
	ns = env.initDb()
	env.loadModule("GUI/SharedWidgets.lua")
	IL = ns.ItemLink
end)

before_each(function()
	env.installFrames()
	env.resetDb()

	calls = { handled = {}, chatFrameUtil = {}, deprecated = {}, inserted = {},
	          compareShown = 0, compareHidden = 0 }

	saved = {
		HandleModifiedItemClick      = _G.HandleModifiedItemClick,
		ChatFrameUtil                = _G.ChatFrameUtil,
		ChatEdit_InsertLink          = _G.ChatEdit_InsertLink,
		ChatEdit_GetActiveWindow     = _G.ChatEdit_GetActiveWindow,
		IsModifiedClick              = _G.IsModifiedClick,
		GameTooltip_ShowCompareItem  = _G.GameTooltip_ShowCompareItem,
		GameTooltip_HideShoppingTooltips = _G.GameTooltip_HideShoppingTooltips,
		IsShiftKeyDown               = _G.IsShiftKeyDown,
	}

	_G.HandleModifiedItemClick = function(link)
		calls.handled[#calls.handled + 1] = link
		return true
	end
	_G.ChatFrameUtil       = nil
	_G.ChatEdit_InsertLink = nil
	_G.ChatEdit_GetActiveWindow = function() return nil end
	_G.IsModifiedClick     = function(what) return what == "CHATLINK" end
	_G.IsShiftKeyDown      = function() return false end
	_G.GameTooltip_ShowCompareItem      = function() calls.compareShown  = calls.compareShown  + 1 end
	_G.GameTooltip_HideShoppingTooltips = function() calls.compareHidden = calls.compareHidden + 1 end

	IL.EndHover(nil)
end)

after_each(function()
	for k, v in pairs(saved) do _G[k] = v end
end)

describe("Click — which router it reaches for", function()
	it("uses Blizzard's own HandleModifiedItemClick", function()
		assert.is_true(IL.Click(LINK))
		assert.same({ LINK }, calls.handled)
	end)

	it("passes the link through untouched, colour codes and all", function()
		IL.Click(LINK)
		assert.equal(LINK, calls.handled[1])
	end)

	it("reports whether the click was consumed", function()
		_G.HandleModifiedItemClick = function() return false end
		assert.is_false(IL.Click(LINK))
	end)

	it("does nothing, and does not raise, without a link", function()
		assert.is_false(IL.Click(nil))
		assert.equal(0, #calls.handled)
	end)

	it("prefers the router even when the deprecated global is available", function()
		_G.ChatEdit_InsertLink = function(l)
			calls.deprecated[#calls.deprecated + 1] = l; return true
		end
		assert.is_true(IL.Click(LINK))
		assert.same({ LINK }, calls.handled)
		assert.equal(0, #calls.deprecated)
	end)

	it("does not consult the shift key itself", function()
		local asked = false
		_G.IsShiftKeyDown = function() asked = true; return false end
		IL.Click(LINK)
		assert.is_false(asked)
		assert.equal(1, #calls.handled)
	end)
end)

describe("Click — a plain click is never routed", function()
	before_each(function()
		_G.IsModifiedClick = function() return false end
		_G.HandleModifiedItemClick = function(link)
			calls.handled[#calls.handled + 1] = link
			return true
		end
	end)

	it("returns false without asking the router", function()
		assert.is_false(IL.Click(LINK))
		assert.equal(0, #calls.handled)
	end)

	it("still routes a DRESSUP click", function()
		_G.IsModifiedClick = function(what) return what == "DRESSUP" end
		assert.is_true(IL.Click(LINK))
		assert.same({ LINK }, calls.handled)
	end)

	it("still routes an EXPANDITEM click (Mainline opens the profession UI for gear on it)", function()
		_G.IsModifiedClick = function(what) return what == "EXPANDITEM" end
		assert.is_true(IL.Click(LINK))
		assert.same({ LINK }, calls.handled)
	end)
end)

describe("Click — the fallback chain on a client without the router", function()
	before_each(function()
		_G.HandleModifiedItemClick = nil
		_G.IsShiftKeyDown = function() return true end
	end)

	it("prefers ChatFrameUtil.InsertLink, which is what Classic Era actually has", function()
		_G.ChatFrameUtil = { InsertLink = function(l)
			calls.chatFrameUtil[#calls.chatFrameUtil + 1] = l; return true
		end }
		assert.is_true(IL.Click(LINK))
		assert.same({ LINK }, calls.chatFrameUtil)
	end)

	it("falls back to the deprecated alias only when nothing better exists", function()
		_G.ChatEdit_InsertLink = function(l)
			calls.deprecated[#calls.deprecated + 1] = l; return true
		end
		assert.is_true(IL.Click(LINK))
		assert.same({ LINK }, calls.deprecated)
	end)

	it("falls back last to the active edit box", function()
		_G.ChatEdit_GetActiveWindow = function()
			return { Insert = function(_, l) calls.inserted[#calls.inserted + 1] = l end }
		end
		assert.is_true(IL.Click(LINK))
		assert.same({ LINK }, calls.inserted)
	end)

	it("respects the shift key on the fallback path, where nothing else can", function()
		_G.IsShiftKeyDown = function() return false end
		_G.ChatFrameUtil = { InsertLink = function(l)
			calls.chatFrameUtil[#calls.chatFrameUtil + 1] = l; return true
		end }
		assert.is_false(IL.Click(LINK))
		assert.equal(0, #calls.chatFrameUtil)
	end)

	it("gives up quietly when the client offers nothing", function()
		assert.is_false(IL.Click(LINK))
	end)
end)

describe("WantsCompare", function()
	it("is true while the compare modifier is held", function()
		_G.IsModifiedClick = function(what) return what == "COMPAREITEMS" end
		assert.is_true(IL.WantsCompare())
	end)

	it("asks for COMPAREITEMS specifically, not for any modifier", function()
		local asked = {}
		_G.IsModifiedClick = function(what) asked[#asked + 1] = what; return false end
		IL.WantsCompare()
		assert.same({ "COMPAREITEMS" }, asked)
	end)

	it("is true when the player has pinned comparisons on via the CVar", function()
		env.wow.cvars.alwaysCompareItems = "1"
		assert.is_true(IL.WantsCompare())
	end)

	it("is false with neither", function()
		assert.is_false(IL.WantsCompare())
	end)
end)

describe("SyncCompare", function()
	it("shows the comparison when it is wanted", function()
		_G.IsModifiedClick = function() return true end
		assert.is_true(IL.SyncCompare({}))
		assert.equal(1, calls.compareShown)
	end)

	it("hides it when it is not", function()
		assert.is_false(IL.SyncCompare({}))
		assert.equal(1, calls.compareHidden)
		assert.equal(0, calls.compareShown)
	end)

	it("does not raise without a tooltip", function()
		assert.is_false(IL.SyncCompare(nil))
	end)
end)

describe("hold-to-compare", function()
	local tip

	before_each(function()
		tip = { _shown = true, IsShown = function(self) return self._shown end }
	end)

	it("re-evaluates when the modifier is pressed during the hover", function()
		IL.BeginHover(tip)
		assert.equal(0, calls.compareShown)

		_G.IsModifiedClick = function() return true end
		env.frames.fireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
		assert.equal(1, calls.compareShown)
	end)

	it("takes the comparison away again when the modifier is released", function()
		_G.IsModifiedClick = function() return true end
		IL.BeginHover(tip)
		assert.equal(1, calls.compareShown)

		_G.IsModifiedClick = function() return false end
		env.frames.fireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
		assert.is_true(calls.compareHidden > 0)
	end)

	it("stops listening once the mouse leaves", function()
		IL.BeginHover(tip)
		IL.EndHover(tip)
		_G.IsModifiedClick = function() return true end
		env.frames.fireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
		assert.equal(0, calls.compareShown)
	end)

	it("ignores a modifier press for a tooltip that is no longer showing", function()
		IL.BeginHover(tip)
		tip._shown = false
		_G.IsModifiedClick = function() return true end
		env.frames.fireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
		assert.equal(0, calls.compareShown)
	end)

	it("tracks only the most recent hover", function()
		local first  = { IsShown = function() return true end }
		local second = { IsShown = function() return true end }
		IL.BeginHover(first)
		IL.BeginHover(second)
		assert.equal(second, IL._Hovered().tip)
	end)
end)

describe("one tooltip frame, everywhere", function()

	it("has no frame-picking seam left to get wrong", function()
		local RETIRED = "Tooltip"
		assert.is_function(IL.SetItem)
		assert.is_nil(IL[RETIRED])
	end)

	it("creates no DISPLAYED tooltip frame of its own", function()
		local ALLOWED = {
			TOGPMSearchScraper  = true,
			TOGPMItemScraper    = true,
		}
		local offenders, scanned = {}, 0
		for _, path in ipairs({
			"TOGProfessionMaster.lua", "Scanner.lua", "Tooltip.lua",
			"GUI/SharedWidgets.lua", "GUI/MissingRecipesTab.lua", "GUI/BrowserTab.lua",
			"GUI/CooldownsTab.lua", "GUI/CraftingTab.lua", "GUI/AHProfitTab.lua",
			"GUI/GuildTab.lua", "GUI/MainWindow.lua",
		}) do
			local fh = assert(io.open(path, "r"), "missing source file: " .. path)
			local body = fh:read("*a")
			fh:close()
			scanned = scanned + 1
			for name in body:gmatch('CreateFrame%s*%(%s*"GameTooltip"%s*,%s*"([%w_]+)"') do
				if not ALLOWED[name] then
					offenders[#offenders + 1] = path .. " -> " .. name
				end
			end
		end
		assert.equal(11, scanned)
		table.sort(offenders)
		assert.equal("", table.concat(offenders, " | "),
			"a second displayed tooltip frame can diverge from the game's — that is "
			.. "the bug v1.0.7 removed")
	end)
end)

describe("RecipeTooltipSource — which branch a recipe takes", function()
	local ALCHEMY, SPELL, SCROLL = 171, 17187, 12656

	local function profDB(t) ns._profDB = t end

	before_each(function() ns._profDB = nil end)
	after_each(function() ns._profDB = nil end)

	it("says item when a real teaching scroll exists", function()
		profDB({ GetRecipeItem = function(_, id)
			return id == SPELL and SCROLL or nil, false
		end })
		local kind, payload = IL.RecipeTooltipSource(ALCHEMY, SPELL)
		assert.equal("item", kind)
		assert.equal(SCROLL, payload)
	end)

	it("says synthetic when none exists, and hands back the descriptor", function()
		profDB({
			GetRecipeItem = function() return nil, false end,
			GetSyntheticRecipeScroll = function(_, id)
				if id ~= SPELL then return nil end
				return { name = "Plans: Thing", prefix = "Plans: ", professionID = 164,
				         requiredSkill = 200, isSynthetic = true }
			end,
		})
		local kind, rec = IL.RecipeTooltipSource(ALCHEMY, SPELL)
		assert.equal("synthetic", kind)
		assert.equal("Plans: Thing", rec.name)
		assert.is_true(rec.isSynthetic)
	end)

	it("never hands back an item id on the synthetic branch", function()
		profDB({
			GetRecipeItem = function() return nil, false end,
			GetSyntheticRecipeScroll = function()
				return { prefix = "Plans: ", professionID = 164, isSynthetic = true }
			end,
		})
		local _, rec = IL.RecipeTooltipSource(ALCHEMY, SPELL)
		assert.is_nil(rec.itemID)
		assert.is_nil(rec.itemId)
		assert.is_nil(rec.id)
	end)

	it("takes exactly one branch — the two sources are complements", function()
		profDB({
			GetRecipeItem = function() return SCROLL, false end,
			GetSyntheticRecipeScroll = function() error("must not be consulted") end,
		})
		assert.equal("item", (IL.RecipeTooltipSource(ALCHEMY, SPELL)))
	end)

	it("returns nothing for a skill-rank book, which is not a recipe", function()
		profDB({
			GetRecipeItem = function() return 16083, true end,
			GetSyntheticRecipeScroll = function() error("must not be consulted") end,
		})
		assert.is_nil((IL.RecipeTooltipSource(ALCHEMY, 7732)))
	end)

	it("returns nothing when neither source knows the recipe", function()
		profDB({ GetRecipeItem = function() return nil, false end,
		         GetSyntheticRecipeScroll = function() return nil end })
		assert.is_nil((IL.RecipeTooltipSource(ALCHEMY, SPELL)))
	end)

	it("survives an ItemDB too old for the synthetic table", function()
		profDB({ GetRecipeItem = function() return nil, false end })
		assert.is_nil((IL.RecipeTooltipSource(ALCHEMY, SPELL)))
	end)

	it("does not raise without a recipe id", function()
		assert.is_nil((IL.RecipeTooltipSource(ALCHEMY, nil)))
	end)
end)

describe("SetItem", function()
	local tip, seen

	before_each(function()
		seen = {}
		tip = {
			SetHyperlink = function(_, l) seen.link = l end,
			SetItemByID  = function(_, id) seen.id = id end,
			IsShown      = function() return true end,
		}
	end)

	it("prefers the link, which carries enchants and the quality colour", function()
		assert.is_true(IL.SetItem(tip, LINK, 2589))
		assert.equal(LINK, seen.link)
		assert.is_nil(seen.id)
	end)

	it("falls back to the item id when there is no link", function()
		assert.is_true(IL.SetItem(tip, nil, 2589))
		assert.equal(2589, seen.id)
	end)

	it("builds an item: link when the client has no SetItemByID", function()
		tip.SetItemByID = nil
		assert.is_true(IL.SetItem(tip, nil, 2589))
		assert.equal("item:2589", seen.link)
	end)

	it("reports failure when given neither, rather than showing an empty tooltip", function()
		assert.is_false(IL.SetItem(tip, nil, nil))
		assert.is_nil(seen.link)
		assert.is_nil(seen.id)
	end)

	it("registers the hover, so the comparison follows the modifier", function()
		IL.SetItem(tip, LINK)
		assert.equal(tip, IL._Hovered().tip)
	end)

	it("does not raise without a tooltip", function()
		assert.is_false(IL.SetItem(nil, LINK))
	end)
end)
