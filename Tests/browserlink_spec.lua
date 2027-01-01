---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ENCHANT_SPELL_ID = 13937
local COLLIDING_ITEM   = "|cff1eff00|Hitem:13937::::::::60:::::|h[Headmaster's Charge]|h|r"
local POTION_SPELL_ID  = 2330
local POTION_ITEM_ID   = 118
local POTION_LINK      = "|cffffffff|Hitem:118::::::::60:::::|h[Minor Healing Potion]|h|r"

local items = {
	[13937] = COLLIDING_ITEM,
	[118]   = POTION_LINK,
}

local ns, BrowserTab

local function installGlobals()
	env.itemAPI("GetItemInfo", function(id)
		local link = items[id]
		if not link then return nil end
		return link:match("%[(.-)%]"), link
	end)
	_G.GetSpellLink = function(id)
		return "|cff71d5ff|Hspell:" .. id .. "|h[Spell " .. id .. "]|h|r"
	end
	env.itemAPI("GetItemInfoInstant", function(id) return items[id] and id or nil end)
	env.itemAPI("GetItemIcon",        function() return nil end)
	_G.GetSpellInfo       = function(id) return "Spell " .. id end
	_G.GetSpellTexture    = function(_spell) return nil end
	_G.GetTime            = function() return 0 end
	_G.C_Timer = {
		After    = function() end,
		NewTimer = function() return { Cancel = function() end } end,
	}
end

setup(function()
	installGlobals()
	ns = env.initDb()
	env.loadModule("GUI/SharedWidgets.lua")
	BrowserTab = env.loadModule("GUI/BrowserTab.lua").BrowserTab
end)

before_each(function()
	env.install()
	installGlobals()
end)

teardown(function() env.install() end)

describe("BrowserTab entry identity", function()
	it("exposes the helpers the browser uses for links and spell tooltips", function()
		assert.is_function(BrowserTab._ResolveRecipeLink)
		assert.is_function(BrowserTab._SetSpellTooltip)
		assert.is_function(BrowserTab._AppendBrandTooltipLines)
	end)
end)

describe("ResolveRecipeLink", function()
	it("never resolves the recipe's spell id as an item (the enchant bug)", function()
		local link = BrowserTab._ResolveRecipeLink({
			id      = ENCHANT_SPELL_ID,
			spellId = ENCHANT_SPELL_ID,
			isSpell = true,
			name    = "Enchant 2H Weapon - Greater Impact",
		})
		assert.is_nil(link:find("|Hitem:", 1, true))
		assert.is_true(link:find("|Hspell:" .. ENCHANT_SPELL_ID, 1, true) ~= nil)
	end)

	it("treats a bare id as a spell even without the isSpell flag", function()
		local link = BrowserTab._ResolveRecipeLink({
			id   = ENCHANT_SPELL_ID,
			name = "Enchant 2H Weapon - Greater Impact",
		})
		assert.is_nil(link:find("|Hitem:", 1, true))
		assert.is_nil(link:find("Headmaster", 1, true))
		assert.is_true(link:find("|Hspell:" .. ENCHANT_SPELL_ID, 1, true) ~= nil)
	end)

	it("still resolves an enchant when the client has no spell link for it", function()
		_G.GetSpellLink = function() return nil end
		local link = BrowserTab._ResolveRecipeLink({
			id      = ENCHANT_SPELL_ID,
			spellId = ENCHANT_SPELL_ID,
			isSpell = true,
			name    = "Enchant 2H Weapon - Greater Impact",
		})
		assert.is_true(link:find("|Hspell:" .. ENCHANT_SPELL_ID, 1, true) ~= nil)
		assert.is_true(link:find("Enchant 2H Weapon - Greater Impact", 1, true) ~= nil)
	end)

	it("prefers the cached crafted-item link", function()
		local link = BrowserTab._ResolveRecipeLink({
			id = POTION_SPELL_ID, spellId = POTION_SPELL_ID, isSpell = true,
			craftedItemId = POTION_ITEM_ID, itemLink = POTION_LINK,
		})
		assert.equal(POTION_LINK, link)
	end)

	it("rebuilds a missing crafted-item link from craftedItemId, not from id", function()
		local link = BrowserTab._ResolveRecipeLink({
			id = POTION_SPELL_ID, spellId = POTION_SPELL_ID, isSpell = true,
			craftedItemId = POTION_ITEM_ID,
		})
		assert.equal(POTION_LINK, link)
	end)

	it("returns nil when there is nothing to link", function()
		assert.is_nil(BrowserTab._ResolveRecipeLink({ name = "orphan" }))
		assert.is_nil(BrowserTab._ResolveRecipeLink(nil))
	end)
end)

describe("SetSpellTooltip", function()
	local tip

	before_each(function()
		tip = { calls = {} }
		function tip:SetSpellByID(id) table.insert(self.calls, { "SetSpellByID", id }) end
		function tip:SetHyperlink(l)  table.insert(self.calls, { "SetHyperlink", l })  end
	end)

	it("uses SetSpellByID when the client exposes it", function()
		assert.is_true(BrowserTab._SetSpellTooltip(tip, ENCHANT_SPELL_ID))
		assert.same({ "SetSpellByID", ENCHANT_SPELL_ID }, tip.calls[1])
	end)

	it("falls back to a spell: hyperlink when it does not", function()
		tip.SetSpellByID = nil
		assert.is_true(BrowserTab._SetSpellTooltip(tip, ENCHANT_SPELL_ID))
		assert.same({ "SetHyperlink", "spell:" .. ENCHANT_SPELL_ID }, tip.calls[1])
	end)

	it("reports failure (and touches nothing) without a spell id", function()
		assert.is_false(BrowserTab._SetSpellTooltip(tip, nil))
		assert.equal(0, #tip.calls)
	end)
end)

describe("AppendBrandTooltipLines", function()
	local lines, crafterIds, idLines

	local saved

	before_each(function()
		lines, crafterIds, idLines = {}, {}, {}
		_G.GameTooltip = { AddLine = function(_, text) table.insert(lines, text) end }
		saved = { AppendCrafters = ns.Tooltip.AppendCrafters, AppendBrandIds = ns.Tooltip.AppendBrandIds }
		ns.Tooltip.AppendCrafters = function(_, itemID) table.insert(crafterIds, itemID) end
		ns.Tooltip.AppendBrandIds = function(_, itemID, spellID)
			table.insert(idLines, { itemID = itemID, spellID = spellID })
		end
	end)

	after_each(function()
		ns.Tooltip.AppendCrafters = saved.AppendCrafters
		ns.Tooltip.AppendBrandIds = saved.AppendBrandIds
	end)

	it("looks crafters up by the crafted item, never by the recipe's spell id", function()
		BrowserTab._AppendBrandTooltipLines({
			id = POTION_SPELL_ID, spellId = POTION_SPELL_ID, isSpell = true,
			craftedItemId = POTION_ITEM_ID,
		})
		assert.same({ POTION_ITEM_ID }, crafterIds)
		assert.same({ { itemID = POTION_ITEM_ID, spellID = POTION_SPELL_ID } }, idLines)
	end)

	it("reports no item id for an enchant, which produces none", function()
		BrowserTab._AppendBrandTooltipLines({
			id = ENCHANT_SPELL_ID, spellId = ENCHANT_SPELL_ID, isSpell = true,
			effect = "Weapon Damage +7",
		})
		assert.equal(0, #crafterIds)
		assert.same({ { itemID = nil, spellID = ENCHANT_SPELL_ID } }, idLines)
		assert.same({ "Weapon Damage +7" }, lines)
	end)
end)
