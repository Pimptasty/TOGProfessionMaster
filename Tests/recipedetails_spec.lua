---@diagnostic disable: duplicate-set-field, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ALCHEMY, LEATHER = 171, 165
local TRANSMUTE, POTION = 17187, 12360
local SCROLL = 12656

local ns, IL, Ace, realGetItemDB, realIsAddOnLoaded, realIsMyCharacter

local function fakeTooltip()
	local t = { lines = {}, colors = {} }
	t.AddLine = function(_, text, r, g, b)
		t.lines[#t.lines + 1] = tostring(text)
		t.colors[#t.lines] = { r = r, g = g, b = b }
	end
	t.colorOf = function(needle)
		for i, l in ipairs(t.lines) do
			if l:find(needle, 1, true) then return t.colors[i] end
		end
		return nil
	end
	t.GetItem = function() return t._name, t._link end
	t.text    = function() return table.concat(t.lines, "\n") end
	t.has     = function(needle)
		for _, l in ipairs(t.lines) do if l:find(needle, 1, true) then return true end end
		return false
	end
	return t
end

setup(function()
	ns = env.initDb()
	env.loadModule("Modules/Crafting/CraftingEngine.lua")
	env.loadModule("Modules/Price.lua")
	env.loadModule("GUI/SharedWidgets.lua")
	env.loadModule("Tooltip.lua")
	IL  = ns.ItemLink
	Ace = ns.lib
	realGetItemDB = ns.GetItemDB
	realIsAddOnLoaded = ns.IsAddOnLoaded
	realIsMyCharacter = ns.IsMyCharacter
end)

before_each(function()
	env.installFrames()
	env.resetDb()
	env.setRecipeDB({
		[ALCHEMY] = {
			[TRANSMUTE] = { name = "Transmute: Arcanite", craftedItemId = POTION,
			                itemId = SCROLL, requiredSkill = 275,
			                difficulty = { 275, 300, 310, 320 } },
		},
	})
	ns.sourceDB = { [ALCHEMY] = { [TRANSMUTE] = { trainer = { [1234] = "" } } } }
	Ace.db.profile.tooltipRecipeDetails = "auto"
end)

after_each(function()
	ns.sourceDB = {}
	ns.IsAddOnLoaded = realIsAddOnLoaded
	Ace.db.profile.tooltipRecipeDetails = nil
	Ace.db.profile.tooltipRecipeDifficulty = nil
	Ace.db.profile.tooltipRecipeSources    = nil
	Ace.db.profile.tooltipRecipeUnlearned  = nil
	ns._recipeItemIndex = nil
	ns.GetItemDB = realGetItemDB
	ns._itemDB   = nil
end)

local function withRecipeMaster(loaded)
	ns.IsAddOnLoaded = function(_, name) return loaded and name == "RecipeMaster" end
end

describe("RecipeDetails — the data behind the block", function()
	it("reports the four difficulty breakpoints, tier-coloured", function()
		local difficulty = IL.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.is_truthy(difficulty)
		for _, v in ipairs({ "275", "300", "310", "320" }) do
			assert.is_truthy(difficulty:find(v, 1, true), "missing breakpoint " .. v)
		end
		for _, hex in ipairs({ "ffff8040", "ffffff00", "ff40c040", "ff808080" }) do
			assert.is_truthy(difficulty:find(hex, 1, true), "missing tier colour " .. hex)
		end
	end)

	it("answers for a TRAINER-TAUGHT recipe, which is the whole point", function()
		env.setRecipeDB({ [LEATHER] = { [2108] = { name = "Handstitched Leather Boots" } } })
		ns.sourceDB = { [LEATHER] = { [2108] = { trainer = { [3363] = "" } } } }
		local _, sources = IL.RecipeDetails(LEATHER, 2108)
		assert.same({ "Trainer" }, sources)
	end)

	it("lists several kinds in SOURCE_ORDER, not in table order", function()
		ns.sourceDB = { [ALCHEMY] = { [TRANSMUTE] = {
			trainer = { [1] = "" }, vendor = { [2] = "" }, drop = { [3] = "" },
		} } }
		local _, sources = IL.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.same({ "Vendor", "Drop", "Trainer" }, sources)
	end)

	it("uses the localized label, never the raw key", function()
		local _, sources = IL.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.same({ "Trainer" }, sources)
		assert.is_not.equal("trainer", sources[1])
	end)

	it("ignores a source kind whose npc table is empty", function()
		ns.sourceDB = { [ALCHEMY] = { [TRANSMUTE] = { vendor = {}, trainer = { [1] = "" } } } }
		local _, sources = IL.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.same({ "Trainer" }, sources)
	end)

	it("returns nil sources rather than an empty list when there are none", function()
		ns.sourceDB = {}
		local difficulty, sources = IL.RecipeDetails(ALCHEMY, TRANSMUTE)
		assert.is_truthy(difficulty)
		assert.is_nil(sources)
	end)

	it("returns nothing at all without a profession or a recipe", function()
		assert.is_nil((IL.RecipeDetails(nil, TRANSMUTE)))
		assert.is_nil((IL.RecipeDetails(ALCHEMY, nil)))
	end)
end)

describe("AppendRecipeDetails — what lands on the tooltip", function()
	it("writes the heading, then each section flush with its values indented", function()
		local tip = fakeTooltip()
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.is_true(tip.has("UPM"))
		assert.is_false(tip.has("TOGPM"))
		assert.is_true(tip.has("Difficulty"))
		assert.is_true(tip.has("Sources"))
		local sawIndented = false
		for _, l in ipairs(tip.lines) do
			if l:find("^  Trainer") then sawIndented = true end
		end
		assert.is_true(sawIndented, "source values must be indented under the heading")
	end)

	it("omits the Sources heading entirely when there is no source data", function()
		ns.sourceDB = {}
		local tip = fakeTooltip()
		IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE)
		assert.is_true(tip.has("Difficulty"))
		assert.is_false(tip.has("Sources"))
	end)

	it("adds nothing, and says so, when it knows nothing", function()
		env.setRecipeDB({})
		ns.sourceDB = {}
		local tip = fakeTooltip()
		assert.is_false(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.equal(0, #tip.lines)
	end)

	it("renders once per tooltip, however many paths reach it", function()
		local tip = fakeTooltip()
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.is_false(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		local headings = 0
		for _, l in ipairs(tip.lines) do if l:find("UPM", 1, true) then headings = headings + 1 end end
		assert.equal(1, headings)
	end)

	it("renders ONE block even when two paths resolve DIFFERENT recipes", function()
		env.setRecipeDB({
			[ALCHEMY] = { [TRANSMUTE] = { name = "Transmute", craftedItemId = POTION,
			                              difficulty = { 275, 300, 310, 320 } } },
			[LEATHER] = { [2108]      = { name = "Smelt",     craftedItemId = POTION,
			                              difficulty = { 1, 5, 10, 15 } } },
		})
		local tip = fakeTooltip()
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.is_false(IL.AppendRecipeDetails(tip, LEATHER, 2108))
		local headings = 0
		for _, l in ipairs(tip.lines) do if l:find("UPM", 1, true) then headings = headings + 1 end end
		assert.equal(1, headings)
	end)

	it("renders again on the next hover, once the tooltip is cleared", function()
		local tip = fakeTooltip()
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.is_false(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		ns.Tooltip._OnTooltipCleared(tip)
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
	end)

	it("coexists with the integrations block on one tooltip", function()
		ns.GetItemDB = function() return nil end
		local tip = fakeTooltip()
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		local afterBlock = #tip.lines
		assert.has_no.errors(function() IL.AppendIntegrations(tip, TRANSMUTE, POTION) end)
		assert.is_true(tip.has("Difficulty"), "the recipe block was lost")
		assert.is_false(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.is_true(#tip.lines >= afterBlock)
	end)

	it("stays silent on Never, even for our own windows", function()
		Ace.db.profile.tooltipRecipeDetails = "never"
		local tip = fakeTooltip()
		assert.is_false(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.equal(0, #tip.lines)
	end)

	it("renders on the default setting, which is auto", function()
		Ace.db.profile.tooltipRecipeDetails = nil
		local tip = fakeTooltip()
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
	end)
end)

describe("Unlearned — which of YOUR characters could still learn it", function()
	local ME, ALT = "Testchar-Testrealm", "Bob-Testrealm"

	local function knows(charKey, rank)
		local gdb = ns:GetGuildDb()
		gdb.skills[charKey] = gdb.skills[charKey] or {}
		gdb.skills[charKey][ALCHEMY] = { skillRank = rank, skillMax = 300 }
	end

	local function learned(charKey)
		local gdb = ns:GetGuildDb()
		gdb.recipes[ALCHEMY] = gdb.recipes[ALCHEMY] or {}
		gdb.recipes[ALCHEMY][TRANSMUTE] = gdb.recipes[ALCHEMY][TRANSMUTE] or { crafters = {} }
		gdb.recipes[ALCHEMY][TRANSMUTE].crafters[charKey] = ns:GetCurrentGuildTag()
	end

	before_each(function()
		ns.IsMyCharacter = function(_, ck) return ck == ME or ck == ALT end
	end)

	after_each(function() ns.IsMyCharacter = realIsMyCharacter end)

	describe("each part has its own toggle", function()
		before_each(function() knows(ALT, 71) end)

		it("draws all three parts by default", function()
			local tip = fakeTooltip()
			assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
			assert.is_true(tip.has("Difficulty"))
			assert.is_true(tip.has("Sources"))
			assert.is_true(tip.has("Unlearned:"))
		end)

		it("hides only difficulty", function()
			Ace.db.profile.tooltipRecipeDifficulty = false
			local tip = fakeTooltip()
			assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
			assert.is_false(tip.has("Difficulty"))
			assert.is_true(tip.has("Sources"))
			assert.is_true(tip.has("Unlearned:"))
		end)

		it("hides only sources", function()
			Ace.db.profile.tooltipRecipeSources = false
			local tip = fakeTooltip()
			assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
			assert.is_true(tip.has("Difficulty"))
			assert.is_false(tip.has("Sources"))
			assert.is_true(tip.has("Unlearned:"))
		end)

		it("hides only the unlearned characters", function()
			Ace.db.profile.tooltipRecipeUnlearned = false
			local tip = fakeTooltip()
			assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
			assert.is_true(tip.has("Difficulty"))
			assert.is_true(tip.has("Sources"))
			assert.is_false(tip.has("Unlearned:"))
			assert.is_false(tip.has("Bob"))
		end)

		it("writes nothing at all, not even the heading, with every part off", function()
			Ace.db.profile.tooltipRecipeDifficulty = false
			Ace.db.profile.tooltipRecipeSources    = false
			Ace.db.profile.tooltipRecipeUnlearned  = false
			local tip = fakeTooltip()
			assert.is_false(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
			assert.equal(0, #tip.lines)
			assert.is_nil(tip._togpmRecipeBlock)
		end)
	end)

	it("lists a character with the profession who has not learned it", function()
		knows(ALT, 71)
		local out = IL.UnlearnedBy(ALCHEMY, TRANSMUTE)
		assert.same({ { name = "Bob", skill = 71, spec = nil } }, out)
	end)

	it("leaves out a character who HAS learned it", function()
		knows(ALT, 71)
		learned(ALT)
		assert.is_nil(IL.UnlearnedBy(ALCHEMY, TRANSMUTE))
	end)

	it("leaves out a character who does not have the profession at all", function()
		local gdb = ns:GetGuildDb()
		gdb.skills[ALT] = { [LEATHER] = { skillRank = 300 } }
		assert.is_nil(IL.UnlearnedBy(ALCHEMY, TRANSMUTE))
	end)

	it("leaves out a guildmate who is not one of my characters", function()
		knows("Stranger-Testrealm", 300)
		assert.is_nil(IL.UnlearnedBy(ALCHEMY, TRANSMUTE))
	end)

	it("carries the specialisation name, resolved at runtime", function()
		knows(ALT, 285)
		local gdb = ns:GetGuildDb()
		gdb.specializations[ALT] = { [ALCHEMY] = 28677 }
		env.wow.spells[28677] = { name = "Elixir Master" }
		local out = IL.UnlearnedBy(ALCHEMY, TRANSMUTE)
		assert.equal("Elixir Master", out[1].spec)
	end)

	it("sorts by name so the list does not reshuffle between hovers", function()
		knows(ALT, 71); knows(ME, 300)
		local out = IL.UnlearnedBy(ALCHEMY, TRANSMUTE)
		assert.equal("Bob", out[1].name)
		assert.equal("Testchar", out[2].name)
	end)

	it("renders under its own heading, matching RecipeMaster's trailing colon", function()
		knows(ALT, 71)
		local gdb = ns:GetGuildDb()
		gdb.specializations[ALT] = { [ALCHEMY] = 28677 }
		env.wow.spells[28677] = { name = "Elixir Master" }
		local tip = fakeTooltip()
		IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE)
		assert.is_true(tip.has("Unlearned:"))
		assert.is_true(tip.has("  Bob (Skill 71, Elixir Master)"))
	end)

	it("draws the heading in red, the same red as 'Already known'", function()
		knows(ALT, 71)
		local tip = fakeTooltip()
		IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE)
		assert.same({ r = 1, g = 0.13, b = 0.13 }, tip.colorOf("Unlearned:"))
	end)

	it("leaves the character rows white, so only the heading carries the warning", function()
		knows(ALT, 71)
		local tip = fakeTooltip()
		IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE)
		assert.same({ r = 1, g = 1, b = 1 }, tip.colorOf("  Bob"))
	end)

	it("omits the skill parenthesis entirely when there is no rank", function()
		local gdb = ns:GetGuildDb()
		gdb.skills[ALT] = { [ALCHEMY] = {} }
		local tip = fakeTooltip()
		IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE)
		assert.is_true(tip.has("  Bob"))
		assert.is_false(tip.has("Skill"))
	end)

	it("renders the block for an unlearned recipe with no other data at all", function()
		env.setRecipeDB({ [ALCHEMY] = { [TRANSMUTE] = { name = "x" } } })
		ns.sourceDB = {}
		knows(ALT, 71)
		local tip = fakeTooltip()
		assert.is_true(IL.AppendRecipeDetails(tip, ALCHEMY, TRANSMUTE))
		assert.is_true(tip.has("Unlearned:"))
	end)
end)

describe("AppendRecipeBlocks — one entry point, so every tab agrees", function()
	local realIntegrations = {}
	before_each(function()
		ns._recipeProfIndex = nil
		realIntegrations.Bank       = ns.Bank
		realIntegrations.Price      = ns.Price
		realIntegrations.GetItemDB  = ns.GetItemDB
	end)
	after_each(function()
		ns._recipeProfIndex = nil
		ns.Bank      = realIntegrations.Bank
		ns.Price     = realIntegrations.Price
		ns.GetItemDB = realIntegrations.GetItemDB
	end)

	it("resolves the profession from the recipe id alone", function()
		assert.equal(ALCHEMY, IL.ProfessionForRecipe(TRANSMUTE))
	end)

	it("answers nil for a spell no shipped recipe uses", function()
		assert.is_nil(IL.ProfessionForRecipe(999999))
		assert.is_nil(IL.ProfessionForRecipe(nil))
	end)

	it("renders the block with NO profession supplied", function()
		local tip = fakeTooltip()
		IL.AppendRecipeBlocks(tip, nil, TRANSMUTE)
		assert.is_true(tip.has("Difficulty"), "resolving the profession from the recipe id failed")
		assert.is_true(tip.has("Sources"))
	end)

	it("resolves the crafted item too, for the price and bank lines", function()
		local seen
		ns.GetItemDB = function() return nil end
		ns.Price = nil
		ns.Bank = { GetBanksWithItem = function(id) seen = id; return {} end }
		IL.AppendRecipeBlocks(fakeTooltip(), nil, TRANSMUTE)
		assert.equal(POTION, seen)
	end)

	it("adds nothing at all without a recipe id", function()
		local tip = fakeTooltip()
		IL.AppendRecipeBlocks(tip, ALCHEMY, nil)
		assert.equal(0, #tip.lines)
	end)

	it("still renders only one block when the caller also passes the profession", function()
		local tip = fakeTooltip()
		IL.AppendRecipeBlocks(tip, ALCHEMY, TRANSMUTE)
		IL.AppendRecipeBlocks(tip, ALCHEMY, TRANSMUTE)
		local headings = 0
		for _, l in ipairs(tip.lines) do if l:find("UPM", 1, true) then headings = headings + 1 end end
		assert.equal(1, headings)
	end)

	it("picks up a recipeDB swap rather than serving the first one forever", function()
		assert.equal(ALCHEMY, IL.ProfessionForRecipe(TRANSMUTE))
		env.setRecipeDB({ [LEATHER] = { [TRANSMUTE] = { name = "Moved" } } })
		assert.equal(LEATHER, IL.ProfessionForRecipe(TRANSMUTE))
	end)
end)

describe("the coverage rule — who renders on a GAME-built tooltip", function()
	local should

	before_each(function() should = ns.Tooltip._ShouldRenderOnGameTooltip end)

	it("defers to RecipeMaster when it is loaded", function()
		withRecipeMaster(true)
		assert.is_false(should())
	end)

	it("renders when RecipeMaster is absent", function()
		withRecipeMaster(false)
		assert.is_true(should())
	end)

	it("renders alongside RecipeMaster on Always", function()
		withRecipeMaster(true)
		Ace.db.profile.tooltipRecipeDetails = "always"
		assert.is_true(should())
	end)

	it("stays out on Never even with RecipeMaster absent", function()
		withRecipeMaster(false)
		Ace.db.profile.tooltipRecipeDetails = "never"
		assert.is_false(should())
	end)
end)

describe("the item → recipe index", function()
	local forItem

	before_each(function()
		forItem = ns.Tooltip._RecipesForItem
		ns._recipeItemIndex = nil
		ns._profDB = false
	end)

	after_each(function() ns._profDB = nil end)

	it("resolves the item a recipe PRODUCES", function()
		local hits = forItem(POTION)
		assert.is_truthy(hits)
		assert.equal(ALCHEMY, hits[1].profId)
		assert.equal(TRANSMUTE, hits[1].recipeId)
	end)

	it("resolves the SCROLL that teaches it, which is a different item", function()
		local hits = forItem(SCROLL)
		assert.is_truthy(hits, "the teaching scroll resolved to no recipe")
		assert.equal(TRANSMUTE, hits[1].recipeId)
	end)

	it("answers nil for an item no recipe touches", function()
		assert.is_nil(forItem(4306))
	end)

	it("does not list the same recipe twice when scroll and product coincide", function()
		env.setRecipeDB({ [ALCHEMY] = { [TRANSMUTE] = { craftedItemId = SCROLL, itemId = SCROLL } } })
		ns._recipeItemIndex = nil
		assert.equal(1, #forItem(SCROLL))
	end)
end)

