---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local wow = env.wow

local function compatAt(iface)
	wow.setProject(WOW_PROJECT_CLASSIC, { iface = iface })
	local ns = setmetatable({}, { __index = env.boot() })
	wow.loadAddonFile("Compat.lua", "TOGProfessionMaster", ns)
	return ns
end

setup(function()
	env.initDb()
end)

before_each(function()
	env.install()
	_G.GameTooltip = nil
	_G.TOGBankClassic_Guild, _G.TOGBankClassic_Options = nil, nil
end)

after_each(function()
	wow.useClassicEra()
end)

describe("version flags", function()
	local CASES = {
		{ iface = 11508, flag = "isVanilla", cap = 300 },
		{ iface = 20504, flag = "isTBC",     cap = 375 },
		{ iface = 30403, flag = "isWrath",   cap = 450 },
		{ iface = 40402, flag = "isCata",    cap = 525 },
		{ iface = 50500, flag = "isMoP",     cap = 600 },
		{ iface = 120100, flag = "isRetail", cap = nil },
	}
	local ALL = { "isVanilla", "isTBC", "isWrath", "isCata", "isMoP", "isRetail" }

	it("sets exactly one flavour flag per build", function()
		for _, case in ipairs(CASES) do
			local ns = compatAt(case.iface)
			for _, flag in ipairs(ALL) do
				if flag == case.flag then
					assert.is_true(ns[flag], case.flag .. " should be true at " .. case.iface)
				else
					assert.is_false(ns[flag], flag .. " should be false at " .. case.iface)
				end
			end
		end
	end)

	it("sets the profession skill cap for the expansion", function()
		for _, case in ipairs(CASES) do
			assert.equal(case.cap, rawget(compatAt(case.iface), "SKILL_CAP"))
		end
	end)

	it("treats only the vanilla protocol as Classic", function()
		assert.is_true(compatAt(11508).isClassic)
		assert.is_false(compatAt(20504).isClassic)
	end)

	it("falls back to the Vanilla cap on an unrecognised build", function()
		assert.equal(300, compatAt(99999).SKILL_CAP)
	end)
end)

describe("GetRecipeSkillRank", function()
	local ME
	before_each(function()
		ME = env.boot():GetCharacterKey()
		local gdb = env.boot():GetGuildDb()
		gdb.skills = { [ME] = { [164] = { skillRank = 80, skillMax = 100 } },
		               ["Other-Realm"] = { [164] = { skillRank = 90, skillMax = 100 } } }
	end)
	after_each(function() _G.C_TradeSkillUI = nil end)

	it("answers the stored profession rank for a classic recipe", function()
		local ns = compatAt(11508)
		assert.equal(80, ns:GetRecipeSkillRank(ME, 164, { requiredSkill = 50 }))
		assert.equal(90, ns:GetRecipeSkillRank("Other-Realm", 164, {}))
		assert.is_nil(ns:GetRecipeSkillRank("Nobody-Realm", 164, {}))
	end)

	it("reads the recipe's own expansion line live for the local character", function()
		local ns = compatAt(120100)
		local asked
		_G.C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function(line)
			asked = line
			return { skillLevel = 42, maxSkillLevel = 100 }
		end }
		assert.equal(42, ns:GetRecipeSkillRank(ME, 164, { skillLine = 2872 }))
		assert.equal(2872, asked)
	end)

	it("cannot say for another character's Retail recipe, or without the API", function()
		local ns = compatAt(120100)
		_G.C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function()
			return { skillLevel = 42 }
		end }
		assert.is_nil(ns:GetRecipeSkillRank("Other-Realm", 164, { skillLine = 2872 }))
		_G.C_TradeSkillUI = nil
		assert.is_nil(ns:GetRecipeSkillRank(ME, 164, { skillLine = 2872 }))
	end)

	it("answers another character's SYNCED rank for the recipe's line", function()
		local ns = compatAt(120100)
		local gdb = env.boot():GetGuildDb()
		gdb.skills["Other-Realm"][164].lines = { [2872] = { skillRank = 35, skillMax = 100 } }
		assert.equal(35, ns:GetRecipeSkillRank("Other-Realm", 164, { skillLine = 2872 }))
		assert.is_nil(ns:GetRecipeSkillRank("Other-Realm", 164, { skillLine = 2822 }))
	end)

	it("falls back to the local character's stored line when the live read has nothing", function()
		local ns = compatAt(120100)
		local gdb = env.boot():GetGuildDb()
		gdb.skills[ME][164].lines = { [2872] = { skillRank = 12, skillMax = 100 } }
		_G.C_TradeSkillUI = nil
		assert.equal(12, ns:GetRecipeSkillRank(ME, 164, { skillLine = 2872 }))
		_G.C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function() return { skillLevel = 44 } end }
		assert.equal(44, ns:GetRecipeSkillRank(ME, 164, { skillLine = 2872 }))
	end)

	it("treats a live 0 as no answer, and a recorded 0 as unknown", function()
		local ns = compatAt(120100)
		local gdb = env.boot():GetGuildDb()
		_G.C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function() return { skillLevel = 0 } end }
		gdb.skills[ME][164].lines = { [2872] = { skillRank = 12, skillMax = 100 } }
		assert.equal(12, ns:GetRecipeSkillRank(ME, 164, { skillLine = 2872 }))
		gdb.skills[ME][164].lines = nil
		assert.is_nil(ns:GetRecipeSkillRank(ME, 164, { skillLine = 2872 }))
		gdb.skills[ME][164].lines = { [2872] = { skillRank = 0, skillMax = 100 } }
		assert.is_nil(ns:GetRecipeSkillRank(ME, 164, { skillLine = 2872 }))
	end)
end)

describe("IsSoD", function()
	it("is true only where rune engraving exists — SoD shares Era's build", function()
		local ns = compatAt(11508)
		_G.C_Engraving = { IsEngravingEnabled = function() return true end }
		assert.is_true(ns:IsSoD())
	end)

	it("is false on Era, Hardcore and Anniversary", function()
		local ns = compatAt(11508)
		_G.C_Engraving = { IsEngravingEnabled = function() return false end }
		assert.is_false(ns:IsSoD())
		_G.C_Engraving = nil
		assert.is_false(ns:IsSoD())
	end)
end)

describe("container shim", function()
	it("uses the modern C_Container API when the client has it", function()
		_G.C_Container = {
			GetContainerItemInfo  = function(bag, slot) return { itemID = 100 * bag + slot } end,
			GetContainerNumSlots  = function() return 20 end,
			GetContainerItemLink  = function() return "link" end,
		}
		local ns = compatAt(11508)
		assert.equal(102, ns:GetContainerItemInfo(1, 2).itemID)
		assert.equal(20, ns:GetContainerNumSlots(1))
		assert.equal("link", ns:GetContainerItemLink(1, 2))
		_G.C_Container = nil
	end)

	it("normalises the old positional API into the same table", function()
		_G.C_Container = nil
		_G.GetContainerItemInfo = function()
			return "tex", 5, false, 2, false, false,
			       "|cffffffff|Hitem:2589|h[Linen Cloth]|h|r", false, false, 2589
		end
		local info = compatAt(11508):GetContainerItemInfo(0, 1)
		assert.equal("tex", info.iconFileID)
		assert.equal(5, info.stackCount)
		assert.equal(2589, info.itemID)
		assert.equal(2, info.quality)
	end)

	it("derives the item id from the link on builds that omit it", function()
		_G.C_Container = nil
		_G.GetContainerItemInfo = function()
			return "tex", 5, false, 2, false, false,
			       "|cffffffff|Hitem:2589|h[Linen Cloth]|h|r"
		end
		assert.equal(2589, compatAt(11508):GetContainerItemInfo(0, 1).itemID)
	end)

	it("returns nothing for an empty slot", function()
		_G.C_Container = nil
		_G.GetContainerItemInfo = function() return nil end
		assert.is_nil(compatAt(11508):GetContainerItemInfo(0, 1))
	end)

	it("reads slot counts and links through the old globals", function()
		_G.C_Container = nil
		local savedSlots, savedLink = _G.GetContainerNumSlots, _G.GetContainerItemLink
		_G.GetContainerNumSlots = function(bag) return bag == 1 and 16 or 0 end
		_G.GetContainerItemLink = function(bag, slot) return bag .. ":" .. slot end
		local ns = compatAt(11508)
		assert.equal(16, ns:GetContainerNumSlots(1))
		assert.equal("2:3", ns:GetContainerItemLink(2, 3))
		_G.GetContainerNumSlots, _G.GetContainerItemLink = savedSlots, savedLink
	end)

	it("reports the bag count, defaulting when the constant is absent", function()
		_G.C_Container = nil
		_G.NUM_BAG_SLOTS = nil
		assert.equal(4, compatAt(11508):GetNumBagSlots())
		_G.NUM_BAG_SLOTS = 5
		assert.equal(5, compatAt(11508):GetNumBagSlots())
		_G.NUM_BAG_SLOTS = nil
	end)
end)

describe("addon-info shims", function()
	it("prefers the C_AddOns namespace when present", function()
		_G.C_AddOns = {
			IsAddOnLoaded    = function(n) return n == "Yes" end,
			GetAddOnMetadata = function() return "9.9.9" end,
		}
		local ns = compatAt(11508)
		assert.is_true(ns:IsAddOnLoaded("Yes"))
		assert.is_false(ns:IsAddOnLoaded("No"))
	end)

	it("falls back to the bare globals on older clients", function()
		_G.C_AddOns = nil
		_G.IsAddOnLoaded    = function(n) return n == "Old" end
		local ns = compatAt(11508)
		assert.is_true(ns:IsAddOnLoaded("Old"))
	end)

	it("addon.Version is the product of the main file's own resolution, not of a Compat shim", function()
		local ns = env.boot()
		assert.equal(env.VERSION, ns.Version)
		assert.is_nil(ns.GetAddOnMetadata)
		assert.is_nil(ns.GetSpellInfo)
		assert.is_nil(ns.GetItemInfo)
	end)
end)

describe("item API resolver", function()
	local ns

	before_each(function()
		ns = compatAt(11508)
	end)

	it("prefers the C_Item namespace over the bare deprecation fallback", function()
		_G.C_Item = _G.C_Item or {}
		_G.C_Item.GetItemInfo = function() return "namespaced" end
		_G.GetItemInfo        = function() return "fallback" end
		assert.equal("namespaced", ns.Item.GetInfo(1))
	end)

	it("falls back to the bare global when the namespace lacks the function", function()
		_G.C_Item = {}
		_G.GetItemInfo = function() return "fallback" end
		assert.equal("fallback", ns.Item.GetInfo(1))
	end)

	it("answers nil when NEITHER spelling exists, instead of raising", function()
		_G.C_Item = {}
		_G.GetItemInfo = nil
		assert.is_nil(ns.Item.GetInfo(1))
	end)

	it("resolves at CALL time, so a later stub is honoured", function()
		_G.C_Item = {}
		_G.GetItemInfo = function() return "first" end
		assert.equal("first", ns.Item.GetInfo(1))
		_G.GetItemInfo = function() return "second" end
		assert.equal("second", ns.Item.GetInfo(1))
	end)

	it("maps GetItemIcon to GetItemIconByID, which is NOT the same name", function()
		_G.C_Item = { GetItemIconByID = function() return 4242 end,
		              GetItemIcon     = function() return "WRONG" end }
		assert.equal(4242, ns.Item.GetIcon(1))
	end)

	it("covers every fallback name this addon calls", function()
		_G.C_Item = {
			GetItemInfo         = function() return "info" end,
			GetItemInfoInstant  = function() return "instant" end,
			GetItemIconByID     = function() return "icon" end,
			GetItemCount        = function() return "count" end,
			GetItemQualityColor = function() return "quality" end,
			GetItemCooldown     = function() return "cooldown" end,
		}
		assert.equal("info",     ns.Item.GetInfo(1))
		assert.equal("instant",  ns.Item.GetInfoInstant(1))
		assert.equal("icon",     ns.Item.GetIcon(1))
		assert.equal("count",    ns.Item.GetCount(1))
		assert.equal("quality",  ns.Item.GetQualityColor(1))
		assert.equal("cooldown", ns.Item.GetCooldown(1))
	end)

	it("passes every argument and return through untouched", function()
		_G.C_Item = { GetItemCount = function(a, b, c) return a, b, c end }
		local x, y, z = ns.Item.GetCount(1, true, "third")
		assert.equal(1, x)
		assert.is_true(y)
		assert.equal("third", z)
	end)
end)

describe("SearchFold", function()
	local ns

	before_each(function()
		ns = compatAt(11508)
	end)

	it("runs on the installed widgets library's fold", function()
		assert.is_function(ns.W.SearchFold)
	end)

	it("hands the text to the widgets library when it has a fold", function()
		local got
		ns.W = { SearchFold = function(self, s) got = { self, s } return "folded" end }
		assert.equal("folded", ns.SearchFold("H\195\171lena"))
		assert.equal(ns.W, got[1])
		assert.equal("H\195\171lena", got[2])
	end)

	it("only lower-cases with a widgets library that has no fold", function()
		ns.W = {}
		assert.equal("h\195\171lena", ns.SearchFold("H\195\171lena"))
		assert.equal("", ns.SearchFold(nil))
		assert.equal("42", ns.SearchFold(42))
	end)

	it("only lower-cases without a widgets library", function()
		ns.W = false
		assert.equal("h\195\171lena", ns.SearchFold("H\195\171lena"))
	end)

	it("lower-cases plain text and passes it through", function()
		assert.equal("helena handbasket", ns.SearchFold("Helena Handbasket"))
	end)

	it("folds accented letters, upper and lower case, to their plain letter", function()
		assert.equal("helena", ns.SearchFold("H\195\171lena"))
		assert.equal("eelin", ns.SearchFold("\195\137\195\169lin"))
		assert.equal("aeroo", ns.SearchFold("\195\134r\195\152\195\182"))
		assert.equal("strasse", ns.SearchFold("Stra\195\159e"))
		assert.equal("thorn", ns.SearchFold("\195\158orn"))
		assert.equal("oesz", ns.SearchFold("\197\147\197\160\197\190"))
		assert.equal("yy", ns.SearchFold("\195\189\195\191"))
	end)

	it("leaves characters it has no plain letter for untouched", function()
		assert.equal("a\195\151b", ns.SearchFold("A\195\151B"))
		assert.equal("\197\129", ns.SearchFold("\197\129"))
	end)

	it("answers an empty string for nil and stringifies anything else", function()
		assert.equal("", ns.SearchFold(nil))
		assert.equal("42", ns.SearchFold(42))
	end)
end)

describe("tooltip anchoring", function()
	local ns, owned

	before_each(function()
		ns = compatAt(11508)
		owned = nil
		_G.GetScreenHeight = function() return 1000 end
		_G.GameTooltip = { SetOwner = function(_, f, anchor) owned = { f, anchor } end }
	end)

	it("anchors below a frame in the top half of the screen", function()
		local f = { GetCenter = function() return 500, 800 end }
		ns.Tooltip.Owner(f)
		assert.equal("ANCHOR_BOTTOMLEFT", owned[2])
	end)

	it("anchors above a frame in the bottom half", function()
		local f = { GetCenter = function() return 500, 200 end }
		ns.Tooltip.Owner(f)
		assert.equal("ANCHOR_TOPLEFT", owned[2])
	end)

	it("copes with a frame that reports no centre", function()
		local f = { GetCenter = function() return nil, nil end }
		ns.Tooltip.Owner(f)
		assert.equal("ANCHOR_TOPLEFT", owned[2])
	end)
end)

describe("the spell API helpers", function()
	local ns, saved
	local NAMES = { "C_Spell", "C_SpellBook", "GetSpellCooldown", "IsSpellKnown", "Enum",
	                "GetSpellInfo", "GetSpellTexture", "GetSpellLink" }

	before_each(function()
		ns = compatAt(11508)
		saved = {}
		for _, n in ipairs(NAMES) do saved[n] = _G[n] end
	end)
	after_each(function()
		wow.setDeprecationFallbacks(true)
		for _, n in ipairs(NAMES) do _G[n] = saved[n] end
	end)

	it("unpacks C_Spell.GetSpellCooldown's table into start, duration, enabled, modRate", function()
		_G.GetSpellCooldown = nil
		_G.C_Spell = { GetSpellCooldown = function()
			return { startTime = 100, duration = 3600, isEnabled = true, modRate = 1 }
		end }
		local start, duration, enabled, modRate = ns.Spell.GetCooldown(11479)
		assert.equal(100, start)
		assert.equal(3600, duration)
		assert.is_true(enabled)
		assert.equal(1, modRate)
	end)

	it("falls back to the bare GetSpellCooldown where there is no C_Spell", function()
		_G.C_Spell = nil
		_G.GetSpellCooldown = function() return 5, 10, 1, 1 end
		local start, duration = ns.Spell.GetCooldown(1)
		assert.equal(5, start)
		assert.equal(10, duration)
	end)

	it("answers nil plus a restricted flag when the cooldown is a secret value", function()
		local secretStart = {}
		_G.C_Spell = { GetSpellCooldown = function()
			return { startTime = secretStart, duration = 3600, isEnabled = true, modRate = 1 }
		end }
		_G.issecretvalue = function(v) return v == secretStart end
		---@diagnostic disable-next-line: undefined-global -- busted's finally
		finally(function() _G.issecretvalue = nil end)
		local start, duration, enabled, modRate, secret = ns.Spell.GetCooldown(11479)
		assert.is_nil(start)
		assert.is_nil(duration)
		assert.is_nil(enabled)
		assert.is_nil(modRate)
		assert.is_true(secret)
	end)

	it("answers nil, not an error, on a client with neither", function()
		_G.C_Spell, _G.GetSpellCooldown = nil, nil
		assert.is_nil((ns.Spell.GetCooldown(1)))
	end)

	it("unpacks C_Spell.GetSpellInfo's table into the classic list", function()
		wow.spells[17041] = { name = "Axesmith", icon = 99, maxRange = 5 }
		local name, rank, icon, castTime, minRange, maxRange, spellID = ns.Spell.GetInfo(17041)
		assert.equal("Axesmith", name)
		assert.is_nil(rank)
		assert.equal(99, icon)
		assert.equal(0, castTime)
		assert.equal(0, minRange)
		assert.equal(5, maxRange)
		assert.equal(17041, spellID)
	end)

	it("prefers C_Spell over the bare GetSpellInfo where both exist", function()
		wow.spells[1] = { name = "namespaced" }
		_G.GetSpellInfo = function() return "bare", nil, 1 end
		assert.equal("namespaced", (ns.Spell.GetInfo(1)))
	end)

	it("falls back to the bare GetSpellInfo on a client with no C_Spell", function()
		_G.C_Spell = nil
		_G.GetSpellInfo = function() return "bare", "Rank 1", 1 end
		local name, rank = ns.Spell.GetInfo(1)
		assert.equal("bare", name)
		assert.equal("Rank 1", rank)
	end)

	it("answers nil for an unknown spell or a nil id", function()
		assert.is_nil((ns.Spell.GetInfo(424242)))
		assert.is_nil((ns.Spell.GetInfo(nil)))
		assert.is_nil((ns.Spell.GetTexture(nil)))
		assert.is_nil((ns.Spell.GetLink(nil)))
	end)

	it("reads the texture and the link through C_Spell", function()
		wow.spells[5] = { name = "x", icon = 1234, link = "|Hspell:5|h[x]|h" }
		assert.equal(1234, (ns.Spell.GetTexture(5)))
		assert.equal("|Hspell:5|h[x]|h", ns.Spell.GetLink(5))
	end)

	it("falls back to the bare texture and link globals on a client with no C_Spell", function()
		_G.C_Spell = nil
		_G.GetSpellTexture = function(id) return id * 10 end
		_G.GetSpellLink = function(id) return "|Hspell:" .. id .. "|h" end
		assert.equal(50, (ns.Spell.GetTexture(5)))
		assert.equal("|Hspell:5|h", ns.Spell.GetLink(5))
	end)

	it("answers nil or false when the client has neither spell API", function()
		_G.C_Spell, _G.C_SpellBook = nil, nil
		_G.GetSpellInfo, _G.GetSpellTexture, _G.GetSpellLink, _G.IsSpellKnown = nil, nil, nil, nil
		assert.is_nil((ns.Spell.GetInfo(5)))
		assert.is_nil((ns.Spell.GetTexture(5)))
		assert.is_nil((ns.Spell.GetLink(5)))
		assert.is_false(ns.Spell.IsKnown(5, false))
	end)

	it("answers IsKnown through C_SpellBook, for the player and the pet bank", function()
		wow.knownSpells[7] = true
		wow.knownPetSpells[9] = true
		assert.is_true(ns.Spell.IsKnown(7, false))
		assert.is_false(ns.Spell.IsKnown(8, false))
		assert.is_true(ns.Spell.IsKnown(9, true))
		assert.is_false(ns.Spell.IsKnown(7, true))
	end)

	it("falls back to the bare IsSpellKnown on a client with no C_SpellBook", function()
		_G.C_SpellBook = nil
		_G.IsSpellKnown = function(id, isPet) return id == 7 and not isPet end
		assert.is_true(ns.Spell.IsKnown(7, false))
		assert.is_false(ns.Spell.IsKnown(8, false))
	end)

	it("answers every helper on a WoW Forever client", function()
		local GONE = { "GetSpellInfo", "IsSpellKnown" }
		for _, name in ipairs(GONE) do
			assert.is_function(_G[name], name .. " should exist before the switch")
		end
		wow.setBuild("forever")
		wow.setDeprecationFallbacks(false)
		for _, name in ipairs(GONE) do
			assert.is_nil(_G[name], name .. " should be gone on Forever")
		end
		wow.spells[17041] = { name = "Axesmith", icon = 99 }
		wow.knownSpells[17041] = true
		assert.equal("Axesmith", (ns.Spell.GetInfo(17041)))
		assert.equal(99, (ns.Spell.GetTexture(17041)))
		assert.is_true(ns.Spell.IsKnown(17041, false))
	end)
end)

describe("TOGBankClassic integration", function()
	local ns

	local function installBank(alts, banks)
		_G.TOGBankClassic_Guild = {
			Info = { alts = alts },
			GetBanks = function() return banks or {} end,
			IsBank = function(_, ck) return ck == "Banker-Testrealm" end,
		}
	end

	before_each(function() ns = compatAt(11508) end)

	it("reports zero stock when the bank addon isn't loaded", function()
		assert.equal(0, ns.Bank.GetStock(2589))
		assert.same({}, ns.Bank.GetBanksWithItem(2589))
		assert.is_false(ns.Bank.IsBanker("Banker-Testrealm"))
	end)

	it("totals an item across every banker alt", function()
		installBank({
			Bank1 = { items = { { ID = 2589, Count = 20 }, { ID = 999, Count = 5 } } },
			Bank2 = { items = { { ID = 2589, Count = 12 } } },
		}, { "Bank1", "Bank2" })
		assert.equal(32, ns.Bank.GetStock(2589))
		assert.equal(0, ns.Bank.GetStock(4444))
	end)

	it("does not count an EX-banker whose stored inventory TOGBank still holds", function()
		installBank({
			Bank1 = { items = { { ID = 2589, Count = 20 } } },
			Retired = { items = { { ID = 2589, Count = 20 } } },
		}, { "Bank1" })
		assert.equal(20, ns.Bank.GetStock(2589))
		installBank({
			Retired = { items = { { ID = 2589, Count = 20 } } },
		}, {})
		assert.equal(0, ns.Bank.GetStock(2589))
	end)

	it("lists the bankers holding an item, sorted by name", function()
		installBank({
			Zed  = { items = { { ID = 2589, Count = 3 } } },
			Abe  = { items = { { ID = 2589, Count = 7 } } },
			None = { items = { { ID = 2589, Count = 0 } } },
		}, { "Zed", "Abe", "None", "Ghost" })
		local out = ns.Bank.GetBanksWithItem(2589)
		assert.equal(2, #out)
		assert.equal("Abe", out[1].name)
		assert.equal(7, out[1].count)
		assert.equal("Zed", out[2].name)
	end)

	it("sums every stack a banker holds, not just the first", function()
		installBank({
			Abe = { items = {
				{ ID = 2589, Count = 20 },
				{ ID = 999,  Count = 5 },
				{ ID = 2589, Count = 20 },
				{ ID = 2589, Count = 20 },
			} },
		}, { "Abe" })
		local out = ns.Bank.GetBanksWithItem(2589)
		assert.equal(1, #out)
		assert.equal(60, out[1].count)
	end)

	it("agrees with GetStock when every alt is a banker", function()
		installBank({
			Abe = { items = { { ID = 2589, Count = 20 }, { ID = 2589, Count = 7 } } },
			Zed = { items = { { ID = 2589, Count = 12 } } },
		}, { "Abe", "Zed" })
		local total = 0
		for _, b in ipairs(ns.Bank.GetBanksWithItem(2589)) do total = total + b.count end
		assert.equal(ns.Bank.GetStock(2589), total)
		assert.equal(39, total)
	end)

	it("omits a banker whose stacks all total zero", function()
		installBank({
			Abe = { items = { { ID = 2589, Count = 0 }, { ID = 2589, Count = 0 } } },
		}, { "Abe" })
		assert.same({}, ns.Bank.GetBanksWithItem(2589))
	end)

	it("returns an empty list when there are no bankers at all", function()
		installBank({}, {})
		assert.same({}, ns.Bank.GetBanksWithItem(2589))
	end)

	it("delegates the banker test to TOGBank's own normalising check", function()
		installBank({})
		assert.is_true(ns.Bank.IsBanker("Banker-Testrealm"))
		assert.is_false(ns.Bank.IsBanker("Someone-Testrealm"))
		assert.is_false(ns.Bank.IsBanker(nil))
	end)

	describe("against a TOGBankClassic where alt.items is nil and GetAltItemTotal exists", function()
		local function installV2(store, banks, opts)
			_G.TOGBankClassic_Guild = {
				Info = { alts = {} },
				GetBanks = function() return banks or {} end,
				IsBank = function() return true end,
				GetAltItemTotal = function(_, altName, itemId)
					return store[altName] and store[altName][itemId] or 0
				end,
				NormalizeName = opts and opts.normalize,
			}
			for altName in pairs(store) do
				_G.TOGBankClassic_Guild.Info.alts[altName] = { lastScan = 1 }
			end
		end

		it("totals stock through the accessor when the rows are gone", function()
			installV2({ Bank1 = { [2589] = 20 }, Bank2 = { [2589] = 12 } }, { "Bank1", "Bank2" })
			assert.equal(32, ns.Bank.GetStock(2589))
			assert.equal(0,  ns.Bank.GetStock(4444))
		end)

		it("lists bankers through the accessor when the rows are gone", function()
			installV2({ Zed = { [2589] = 3 }, Abe = { [2589] = 7 }, None = { [2589] = 0 } },
			          { "Zed", "Abe", "None", "Ghost" })
			local out = ns.Bank.GetBanksWithItem(2589)
			assert.equal(2, #out)
			assert.equal("Abe", out[1].name)
			assert.equal(7,     out[1].count)
			assert.equal("Zed", out[2].name)
		end)

		it("would have reported EMPTY everywhere on the old reader -- the failure the finding describes", function()
			installV2({ Bank1 = { [2589] = 20 } }, { "Bank1" })
			local legacy = 0
			for _, alt in pairs(_G.TOGBankClassic_Guild.Info.alts) do
				for _, e in ipairs(alt.items or {}) do if e.ID == 2589 then legacy = legacy + e.Count end end
			end
			assert.equal(0,  legacy)
			assert.equal(20, ns.Bank.GetStock(2589))
		end)

		it("prefers the accessor over stale rows when a record carries both", function()
			installV2({ Bank1 = { [2589] = 20 } }, { "Bank1" })
			_G.TOGBankClassic_Guild.Info.alts.Bank1.items = { { ID = 2589, Count = 999 } }
			assert.equal(20, ns.Bank.GetStock(2589))
			assert.equal(20, ns.Bank.GetBanksWithItem(2589)[1].count)
		end)

		it("normalizes the roster name before asking the store, and reports the roster name back", function()
			installV2({ ["Abe-Testrealm"] = { [2589] = 7 } }, { "Abe" },
			          { normalize = function(_, n) return n .. "-Testrealm" end })
			local out = ns.Bank.GetBanksWithItem(2589)
			assert.equal(1,     #out)
			assert.equal("Abe", out[1].name)
			assert.equal(7,     out[1].count)
		end)

		it("still opens the request dialog's gate on accessor-reported stock", function()
			local said
			_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) said = msg end }
			installV2({ Bank1 = { [111] = 1 } }, { "Bank1" })
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.is_true(said:find("No bankers", 1, true) ~= nil)
			said = nil
			installV2({ Bank1 = { [2589] = 5 } }, { "Bank1" })
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.is_nil(said)
		end)
	end)

	it("refuses to open a request dialog when nobody stocks the item", function()
		local said
		_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) said = msg end }
		installBank({ Bank1 = { items = { { ID = 111, Count = 1 } } } }, { "Bank1" })
		ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
		assert.is_true(said:find("No bankers", 1, true) ~= nil)
	end)

	it("does nothing at all without the bank addon", function()
		local said
		_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) said = msg end }
		ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
		assert.is_nil(said)
	end)

	describe("the request dialog against TOGBank's enforced allowance", function()
		local said, added

		after_each(function() _G.TOGBankClassic_Options = nil end)

		local function installLimited(pct, open, addResult, addWhy)
			installBank({
				Abe = { items = { { ID = 2589, Count = 10 } } },
				Zed = { items = { { ID = 2589, Count = 30 } } },
			}, { "Abe", "Zed" })
			local G = _G.TOGBankClassic_Guild
			G.GetNormalizedPlayer = function() return "Me-Testrealm" end
			G.RequestAllowance = function(_, requester, bank, itemID, count)
				assert.equal("Me-Testrealm", requester)
				assert.equal(2589, itemID)
				local cap = math.floor(count * pct / 100)
				local o = (open and open[bank]) or 0
				return math.max(0, cap - o), cap, o, pct, count
			end
			G.RequestLimitText = function(_, left, cap, o)
				return ("LIMIT left=%d cap=%d open=%d"):format(left, cap, o)
			end
			G.AddRequest = function(_, req)
				added = req
				return addResult, addWhy
			end
			said = {}
			added = nil
			_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) said[#said + 1] = msg end }
		end

		local function dialog() return _G.TOGPMBankRequestDialog end
		local function send(qty)
			dialog().qtyBox:SetText(tostring(qty))
			dialog().sendBtn:GetScript("OnClick")(dialog().sendBtn)
		end

		it("offers the selected bank's allowance, not a percent of the guild's stock", function()
			installLimited(50, { Abe = 2 }, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.equal(3, dialog().maxRequestable)
			assert.equal("/ max 3", dialog().maxLbl:GetText())
		end)

		it("hovers and clicks the item through TOGPM's own item-link code", function()
			installLimited(50, nil, true)
			local calls = {}
			local tip = {
				SetOwner = function(_, owner, anchor) calls[#calls + 1] = { "owner", owner, anchor } end,
				Show = function() calls[#calls + 1] = { "show" } end,
				Hide = function() calls[#calls + 1] = { "hide" } end,
			}
			_G.GameTooltip = tip
			local base = env.boot()
			local savedItemLink = rawget(base, "ItemLink")
			base.ItemLink = {
				SetItem  = function(t, link) calls[#calls + 1] = { "set", t, link } end,
				EndHover = function(t) calls[#calls + 1] = { "end", t } end,
				Click    = function(link) calls[#calls + 1] = { "click", link } end,
			}
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			local row = assert(dialog().itemRow, "the dialog has no item row")
			local link = assert(row.link or row._link or (row.GetItem and row:GetItem()),
				"the item row holds no link to hover")

			row:GetScript("OnEnter")(row)
			assert.equal("owner", calls[1][1])
			assert.equal(row, calls[1][2])
			assert.same({ "set", tip, link }, calls[2])
			assert.same({ "show" }, calls[3])

			calls = {}
			row:GetScript("OnLeave")(row)
			assert.same({ { "end", tip }, { "hide" } }, calls)

			calls = {}
			row:GetScript("OnClick")(row, "LeftButton")
			assert.same({ { "click", link } }, calls)
			base.ItemLink = savedItemLink
		end)

		it("recomputes the allowance when the player picks another banker", function()
			installLimited(50, { Abe = 2 }, true)
			_G.GameTooltip = { IsOwned = function() return false end, Hide = function() end }
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			local box = dialog().bankBox
			box:GetScript("OnClick")(box)
			local menu = assert(ns.W._menus and ns.W._menus[1], "the banker picker opened no menu")
			local zed
			for _, row in ipairs(menu.rows or {}) do
				if row:IsShown() and row._lagwItem and row._lagwItem.text == "Zed (30)" then zed = row end
			end
			assert(zed, "the banker picker lists Zed")
			zed:GetScript("OnClick")(zed)
			assert.equal("Zed", dialog().selectedBank)
			assert.equal("Zed (30)", box.label:GetText())
			assert.equal(15, dialog().maxRequestable)
			assert.equal("/ max 15", dialog().maxLbl:GetText())
		end)

		it("refuses over the allowance with TOGBank's sentence and never places the order", function()
			installLimited(50, { Abe = 2 }, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			send(4)
			assert.is_nil(added)
			assert.is_truthy(said[#said]:find("LIMIT left=3 cap=5 open=2", 1, true))
		end)

		it("says why when the open orders have used the whole allowance", function()
			installLimited(50, { Abe = 5 }, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.equal(0, dialog().maxRequestable)
			send(1)
			assert.is_nil(added)
			assert.is_truthy(said[#said]:find("LIMIT left=0 cap=5 open=5", 1, true))
		end)

		it("places an order within the allowance", function()
			installLimited(50, nil, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			send(5)
			assert.equal(5, added.quantity)
			assert.equal("Abe", added.bank)
			assert.is_truthy(said[#said]:find("Bank request sent", 1, true))
		end)

		it("prints the reason AddRequest refused with, not a guess about syncing", function()
			installLimited(50, nil, false, "Ordering is closed.")
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			send(1)
			assert.is_truthy(added)
			assert.is_truthy(said[#said]:find("Ordering is closed.", 1, true))
			assert.is_nil(said[#said]:find("synced", 1, true))
		end)

		it("keeps the old message when AddRequest gives no reason", function()
			installLimited(50, nil, false)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			send(1)
			assert.is_truthy(said[#said]:find("Check that TOGBankClassic is synced", 1, true))
		end)

		it("caps at the bank's own stock when the officer sets no limit", function()
			installLimited(100, { Abe = 9 }, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.equal(10, dialog().maxRequestable)
			assert.equal("Bank stock: 10", dialog().stockLbl:GetText())
		end)

		it("pairs the selected banker's stock with that banker's cap on the stock line", function()
			installLimited(50, nil, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.equal("Bank stock: 10  |  Max requestable: 5 (50%)", dialog().stockLbl:GetText())
		end)

		it("re-checks the allowance at Send, keeping the quantity typed", function()
			local open = { Abe = 2 }
			installLimited(50, open, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.equal(3, dialog().maxRequestable)
			open.Abe = 0
			send(5)
			assert(added, "the order was placed")
			assert.equal(5, added.quantity)
			assert.equal("5", dialog().qtyBox:GetText())
		end)

		it("never offers a view-only banker, even as the alphabetical first", function()
			installLimited(50, nil, true)
			_G.TOGBankClassic_Guild.IsViewOnlyBank = function(_, n) return n == "Abe" end
			_G.UIDROPDOWNMENU_ADDED = {}
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.equal("Zed", dialog().selectedBank)
			assert.equal(15, dialog().maxRequestable)
			send(1)
			assert.equal("Zed", added.bank)
		end)

		it("refuses a quantity under one and never places the order", function()
			installLimited(50, nil, true)
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			send(0)
			assert.is_nil(added)
			assert.is_truthy(said[#said]:find("Quantity must be at least 1.", 1, true))
		end)

		it("refuses to send with no banker chosen", function()
			installBank({
				Abe = { items = { { ID = 2589, Count = 10 } } },
				Zed = { items = { { ID = 2589, Count = 30 } } },
			}, { "Abe", "Zed" })
			_G.TOGBankClassic_Options = { GetMaxRequestPercent = function() return 50 end }
			added = nil
			_G.TOGBankClassic_Guild.AddRequest = function(_, req) added = req return true end
			said = {}
			_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) said[#said + 1] = msg end }
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			dialog().selectedBank = nil
			send(1)
			assert.is_nil(added)
			assert.is_truthy(said[#said]:find("Please select a banker.", 1, true))
		end)

		it("names the item Unknown when neither the caller nor the client knows its name", function()
			installLimited(50, nil, true)
			local savedCItem = _G.C_Item
			_G.C_Item = setmetatable({ GetItemNameByID = function() return nil end }, { __index = savedCItem })
			ns.Bank.ShowRequestDialog(2589, nil)
			send(1)
			_G.C_Item = savedCItem
			assert.equal("Unknown", added.item)
		end)

		it("opens below the frame the caller anchored it to", function()
			installLimited(50, nil, true)
			local owner = CreateFrame("Frame", nil, UIParent)
			owner:Show()
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth", nil, owner)
			local _, relativeTo = dialog():GetPoint(1)
			assert.equal(owner, relativeTo)
		end)

		it("opens beside the main window when no anchor is given", function()
			installLimited(50, nil, true)
			local main = CreateFrame("Frame", nil, UIParent)
			main:Show()
			local savedMain = rawget(ns, "MainWindow")
			local escapeChild
			ns.MainWindow = { frame = { frame = main }, AddEscapeChild = function(_, d) escapeChild = d end }
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			ns.MainWindow = savedMain
			local _, relativeTo = dialog():GetPoint(1)
			assert.equal(main, relativeTo)
			assert.equal(dialog(), escapeChild)
		end)

		it("says so when only view-only bankers hold the item", function()
			installLimited(50, nil, true)
			_G.TOGBankClassic_Guild.IsViewOnlyBank = function() return true end
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.is_truthy(said[#said]:find("view-only", 1, true))
		end)

		describe("while TOGBank's shop is on", function()
			local function installShop(fields)
				installLimited(50, nil, true)
				_G.TOGBankClassic_Guild.ShopOrderFields = function(_, itemID)
					assert.equal(2589, itemID)
					return fields
				end
			end

			it("marks the order a shop order carrying the estimate, without the prompt", function()
				installShop({ shopOrder = true, estimate = 1234, estimateBase = 2468, discount = 50,
					estimateSource = "min buyout, Auctionator", prompt = "Shop order -- estimated ~12s 34c each." })
				ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
				send(2)
				assert.is_true(added.shopOrder)
				assert.equal(1234, added.estimate)
				assert.equal(2468, added.estimateBase)
				assert.equal(50, added.discount)
				assert.equal("min buyout, Auctionator", added.estimateSource)
				assert.is_nil(added.prompt)
				assert.equal(2, added.quantity)
			end)

			local function heightWithoutShop()
				installShop(nil)
				ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
				return dialog():GetHeight()
			end

			it("shows TOGBank's shop line in the dialog, and grows to fit it", function()
				local without = heightWithoutShop()
				installShop({ shopOrder = true, prompt = "Shop order -- no estimate for this item yet." })
				ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
				assert.equal("Shop order -- no estimate for this item yet.", dialog().shopLbl:GetText())
				assert.is_true(dialog().shopLbl:IsShown())
				assert.is_true(dialog():GetHeight() > without)
			end)

			it("adds nothing and hides the line when the shop is off, leaving no gap", function()
				installShop({ shopOrder = true, prompt = "Shop order -- no estimate for this item yet." })
				ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
				local with = dialog():GetHeight()
				installShop(nil)
				ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
				assert.is_false(dialog().shopLbl:IsShown())
				assert.is_true(dialog():GetHeight() < with)
				send(1)
				assert.is_nil(added.shopOrder)
			end)
		end)

		it("keeps the whole-guild percent against a TOGBank without the accessor", function()
			installBank({
				Abe = { items = { { ID = 2589, Count = 10 } } },
				Zed = { items = { { ID = 2589, Count = 30 } } },
			}, { "Abe", "Zed" })
			_G.TOGBankClassic_Options = { GetMaxRequestPercent = function() return 50 end }
			ns.Bank.ShowRequestDialog(2589, "Linen Cloth")
			assert.equal(20, dialog().maxRequestable)
			assert.equal("Bank stock: 40  |  Max requestable: 20 (50%)", dialog().stockLbl:GetText())
		end)
	end)

	describe("the staleness dot on [Bank]", function()
		local DOT = "\226\128\162"

		local function installStale(alts, banks, states)
			installBank(alts, banks)
			_G.TOGBankClassic_Guild.GetAltStaleness = function(_, norm)
				return states[norm], 0, 0
			end
		end

		after_each(function() _G.TOGBankClassic_UI_Browse = nil end)

		it("carries each banker's state on GetBanksWithItem", function()
			installStale({ Abe = { items = { { ID = 2589, Count = 1 } } },
			               Zed = { items = { { ID = 2589, Count = 1 } } } },
			             { "Abe", "Zed" }, { Abe = "current", Zed = "behind" })
			local out = ns.Bank.GetBanksWithItem(2589)
			assert.equal("current", out[1].state)
			assert.equal("behind",  out[2].state)
		end)

		it("carries no state against a TOGBank that predates the accessor, and draws no dot", function()
			installBank({ Abe = { items = { { ID = 2589, Count = 1 } } } }, { "Abe" })
			assert.is_nil(ns.Bank.GetBanksWithItem(2589)[1].state)
			assert.is_nil(ns.Bank.ItemState(2589))
			assert.equal("|cFF88FF88[Bank]|r", ns.Bank.ButtonText(2589))
		end)

		it("is the WORST state across the bankers holding the item", function()
			installStale({ Abe = { items = { { ID = 2589, Count = 1 } } },
			               Bob = { items = { { ID = 2589, Count = 1 } } },
			               Zed = { items = { { ID = 2589, Count = 1 } } } },
			             { "Abe", "Bob", "Zed" }, { Abe = "current", Bob = "offered", Zed = "current" })
			assert.equal("offered", ns.Bank.ItemState(2589))
			_G.TOGBankClassic_Guild.GetAltStaleness = function(_, n)
				return ({ Abe = "current", Bob = "offered", Zed = "behind" })[n], 0, 0
			end
			assert.equal("behind", ns.Bank.ItemState(2589))
		end)

		it("is green for a banker whose copy is current, and nothing for an item nobody holds", function()
			installStale({ Abe = { items = { { ID = 2589, Count = 1 } } } }, { "Abe" }, { Abe = "current" })
			assert.equal("|cff00ff00" .. DOT .. "|r |cFF88FF88[Bank]|r", ns.Bank.ButtonText(2589))
			assert.is_nil(ns.Bank.ItemState(4444))
			assert.is_nil(ns.Bank.ItemState(nil))
		end)

		it("paints the dot in TOGBank's own colour when its Browse window publishes one", function()
			installStale({ Abe = { items = { { ID = 2589, Count = 1 } } } }, { "Abe" }, { Abe = "current" })
			_G.TOGBankClassic_UI_Browse = {
				STATE_COLOR = { current = "ff123456" },
				STATE_TEXT  = { current = "Up to date" },
			}
			assert.equal("ff123456", ns.Bank.StateColor("current"))
			assert.equal("Up to date", ns.Bank.StateText("current"))
			assert.is_truthy(ns.Bank.ButtonText(2589):find("|cff123456" .. DOT, 1, true))
		end)

		it("falls back to TOGBank's shipped palette, verbatim, and to grey for a state it does not know", function()
			assert.equal("ffff0000", ns.Bank.StateColor("behind"))
			assert.equal("ffffff00", ns.Bank.StateColor("offered"))
			assert.equal("ffa0a0a0", ns.Bank.StateColor("refused"))
			assert.equal("ff808080", ns.Bank.StateColor("something-new"))
			assert.equal("Behind",   ns.Bank.StateText("behind"))
			assert.equal("something-new", ns.Bank.StateText("something-new"))
		end)

		it("labels a raw button and remembers its item; an AceGUI widget gets the text only", function()
			installStale({ Abe = { items = { { ID = 2589, Count = 1 } } } }, { "Abe" }, { Abe = "current" })
			local raw = { SetText = function(self, t) self.text = t end }
			ns.Bank.Decorate(raw, 2589)
			assert.equal(ns.Bank.ButtonText(2589), raw.text)
			assert.equal(2589, raw._bankItemId)
			local widget = { frame = {}, SetText = function(self, t) self.text = t end }
			ns.Bank.Decorate(widget, 2589, nil, "Bank")
			assert.equal("|cff00ff00" .. DOT .. "|r Bank", widget.text)
			assert.is_nil(widget._bankItemId)
			local fs, btn = { SetText = function(self, t) self.text = t end }, {}
			ns.Bank.Decorate(btn, 2589, fs)
			assert.equal(ns.Bank.ButtonText(2589), fs.text)
			assert.equal(2589, btn._bankItemId)
			ns.Bank.Decorate(nil, 2589)
		end)

		it("adds one tooltip line per banker, name, count and status, in TOGBank's colour", function()
			installStale({ Abe = { items = { { ID = 2589, Count = 7 } } },
			               Zed = { items = { { ID = 2589, Count = 3 } } } },
			             { "Abe", "Zed" }, { Abe = "current", Zed = "behind" })
			local lines = {}
			_G.GameTooltip = {
				AddLine = function(_, t) lines[#lines + 1] = t end,
				AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. " | " .. r end,
			}
			local btn = {}
			ns.Bank.Decorate(btn, 2589)
			ns.Bank.AddStatusLines(btn)
			assert.equal(3, #lines)
			assert.equal(" ", lines[1])
			assert.equal("|cff00ff00" .. DOT .. "|r Abe (7) | |cff00ff00Current|r", lines[2])
			assert.equal("|cffff0000" .. DOT .. "|r Zed (3) | |cffff0000Behind|r",  lines[3])
		end)

		it("adds nothing for a button with no item, or when TOGBank reports no state", function()
			local lines = {}
			_G.GameTooltip = {
				AddLine = function(_, t) lines[#lines + 1] = t end,
				AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. r end,
			}
			ns.Bank.AddStatusLines({})
			ns.Bank.AddStatusLines(nil)
			installBank({ Abe = { items = { { ID = 2589, Count = 7 } } } }, { "Abe" })
			ns.Bank.AddStatusLines({ _bankItemId = 2589 })
			assert.same({}, lines)
		end)

		it("gives the same per-banker lines as one text block for a list button's tip", function()
			installStale({ Abe = { items = { { ID = 2589, Count = 7 } } },
			               Zed = { items = { { ID = 2589, Count = 3 } } } },
			             { "Abe", "Zed" }, { Abe = "current", Zed = "behind" })
			assert.equal("|cff00ff00" .. DOT .. "|r Abe (7) - |cff00ff00Current|r\n"
				.. "|cffff0000" .. DOT .. "|r Zed (3) - |cffff0000Behind|r", ns.Bank.StatusText(2589))
		end)

		it("gives no text block when there is no item or no banker state", function()
			assert.is_nil(ns.Bank.StatusText(nil))
			installBank({ Abe = { items = { { ID = 2589, Count = 7 } } } }, { "Abe" })
			assert.is_nil(ns.Bank.StatusText(2589))
		end)
	end)
end)
