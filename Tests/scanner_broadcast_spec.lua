---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb, DS
local ME  = "Testchar-Testrealm"
local OWNER = "Bob-Testrealm"
local ALCHEMY = 171
local NOW = 1000000

local function recorder()
	local real = env.deltaSync()
	local r = { hashCasts = {}, dataCasts = {}, completed = {} }
	r.BroadcastItemHashes = function(_, map, prio)
		r.hashCasts[#r.hashCasts + 1] = { map = map, prio = prio }
		return true, 100
	end
	r.BroadcastData = function(_, payload, dist, prio)
		r.dataCasts[#r.dataCasts + 1] = { payload = payload, dist = dist, prio = prio }
		return true, 200
	end
	r.p2p = { OnItemCompleted = function(_, key, who)
		r.completed[#r.completed + 1] = { key = key, who = who }
	end }
	r.ComputeHash           = function(_, t) return real:ComputeHash(t) end
	r.ComputeStructuredHash = function(_, t) return real:ComputeStructuredHash(t) end
	return r
end

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	env.loadModule("Modules/HashManager.lua")
	S = env.loadModule("Scanner.lua").Scanner
end)

before_each(function()
	env.install()
	env.serverTime = NOW
	gdb = env.resetDb()
	env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = true } })
	env.setRecipeDB({ [ALCHEMY] = { [2330] = { name = "Minor Healing Potion", craftedItemId = 118 } } })
	DS = recorder()
	S.DS = DS
	S.GuildRoster = ns.Scanner and ns.Scanner.GuildRoster
	S._lastBroadcastHashes = nil
	S._lastBroadcastAt     = 0
	S._lastLeafBroadcast   = nil
	S._lastSubhashBroadcast = nil
	S._broadcastSeconds    = S._broadcastSeconds or 30
end)

describe("BroadcastHashes", function()
	it("does nothing without a sync host or a guild", function()
		S.DS = nil
		S:BroadcastHashes()
		S.DS = DS
		env.guildName = nil
		S:BroadcastHashes()
		env.guildName = "Testguild"
		assert.equal(0, #DS.hashCasts)
	end)

	it("sends the leaf hashes we hold", function()
		gdb.cooldowns[ME] = { [17187] = NOW + 60 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, ME)
		S:BroadcastHashes()
		assert.equal(1, #DS.hashCasts)
		assert.is_true(DS.hashCasts[1].map["guild:cooldowns"] ~= nil)
	end)

	it("pads a placeholder for professions we hold nothing for", function()
		gdb.cooldowns[ME] = { [17187] = NOW + 60 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, ME)
		S:BroadcastHashes()
		assert.is_true(DS.hashCasts[1].map["crafters:" .. ALCHEMY] ~= nil)
	end)

	it("sends only what changed since the last broadcast", function()
		gdb.cooldowns[ME] = { [17187] = NOW + 60 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, ME)
		S:BroadcastHashes()

		env.serverTime = NOW + 100
		S._lastBroadcastAt = 0
		gdb.cooldowns[OWNER] = { [17187] = NOW + 999 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, OWNER)
		S:BroadcastHashes()
		assert.equal(2, #DS.hashCasts)
		assert.is_true(DS.hashCasts[2].map["guild:cooldowns"] ~= nil)
		assert.is_nil(DS.hashCasts[2].map["crafters:" .. ALCHEMY])
	end)

	it("skips the send entirely when nothing changed", function()
		gdb.cooldowns[ME] = { [17187] = NOW + 60 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, ME)
		S:BroadcastHashes()
		S._lastBroadcastAt = 0
		S:BroadcastHashes()
		assert.equal(1, #DS.hashCasts)
	end)

	it("respects the debounce window", function()
		gdb.cooldowns[ME] = { [17187] = NOW + 60 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, ME)
		S._lastBroadcastAt = NOW - 1
		S:BroadcastHashes()
		assert.equal(0, #DS.hashCasts)
	end)
end)

describe("BroadcastLeafToGuild", function()
	before_each(function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		gdb.hashes["cooldown:" .. OWNER] = { hash = 111, updatedAt = 50, abs = true }
	end)

	it("broadcasts the leaf and completes its session", function()
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		assert.equal(1, #DS.dataCasts)
		assert.equal("GUILD", DS.dataCasts[1].dist)
		assert.equal("cooldown:" .. OWNER, DS.completed[1].key)
	end)

	it("swallows a repeat of the SAME version within the window", function()
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		assert.equal(1, #DS.dataCasts)
	end)

	it("does not build the payload again for a repeat it will not send", function()
		local real, builds = S.BuildLeafPayload, 0
		S.BuildLeafPayload = function(...) builds = builds + 1; return real(...) end
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		S.BuildLeafPayload = real
		assert.equal(1, builds)
	end)

	it("always sends a CHANGED version immediately", function()
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		gdb.hashes["cooldown:" .. OWNER].hash = 222
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		assert.equal(2, #DS.dataCasts)
	end)

	it("re-sends the same version once the window has passed", function()
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		env.serverTime = NOW + 11
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		assert.equal(2, #DS.dataCasts)
	end)

	it("holds a large leaf for as long as it takes to leave the client", function()
		DS.BroadcastData = function(_, payload)
			DS.dataCasts[#DS.dataCasts + 1] = { payload = payload }
			return true, 80000
		end
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		env.serverTime = NOW + 100
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		assert.equal(1, #DS.dataCasts)
		env.serverTime = NOW + 111
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		assert.equal(2, #DS.dataCasts)
	end)

	it("does not repeat a leaf a guildmate just sent to the guild", function()
		S:OnGuildDataReceived("Bob", { charKey = OWNER, guildKey = ns:GetGuildKey(), leaves = {
			["cooldown:" .. OWNER] = { data = { [17187] = NOW + 60 }, abs = 1, hash = 111, updatedAt = 50 },
		} }, 300)
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		assert.equal(0, #DS.dataCasts)
	end)

	it("swallows a repeated scoped crafters reply but not one for another player", function()
		local tag = ns:GetCurrentGuildTag()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = tag, [ME] = tag } } }
		S:BroadcastLeafToGuild("crafters:" .. ALCHEMY, { [OWNER] = true })
		S:BroadcastLeafToGuild("crafters:" .. ALCHEMY, { [OWNER] = true })
		assert.equal(1, #DS.dataCasts)
		S:BroadcastLeafToGuild("crafters:" .. ALCHEMY, { [ME] = true })
		assert.equal(2, #DS.dataCasts)
	end)

	it("drops an orphan hash when asked for a leaf we hold no data for", function()
		local leaf = "cooldown:Ghost-Testrealm"
		gdb.hashes[leaf] = { hash = 9, updatedAt = 5, abs = true }
		S:BroadcastLeafToGuild(leaf)
		assert.equal(0, #DS.dataCasts)
		assert.is_nil(gdb.hashes[leaf])
	end)

	it("does NOT drop the hash on an empty SCOPED reply", function()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = ns:GetCurrentGuildTag() } } }
		gdb.hashes["crafters:" .. ALCHEMY] = { hash = 5, updatedAt = 5 }
		S:BroadcastLeafToGuild("crafters:" .. ALCHEMY, { ["Nobody-Testrealm"] = true })
		assert.is_true(gdb.hashes["crafters:" .. ALCHEMY] ~= nil)
	end)

	it("stays quiet without a guild", function()
		env.guildName = nil
		S:BroadcastLeafToGuild("cooldown:" .. OWNER)
		env.guildName = "Testguild"
		assert.equal(0, #DS.dataCasts)
	end)
end)

describe("BroadcastSubhashesToGuild", function()
	before_each(function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, OWNER)
	end)

	it("sends the per-character list for a roll-up it knows", function()
		S:BroadcastSubhashesToGuild("guild:cooldowns")
		assert.equal(1, #DS.dataCasts)
		local p = DS.dataCasts[1].payload
		assert.equal("subhashes", p.type)
		assert.equal("guild:cooldowns", p.parent)
		assert.is_true(p.subhashes["cooldown:" .. OWNER] ~= nil)
		assert.is_nil(p.subsync)
	end)

	it("serves every roll-up family", function()
		gdb.altClaims[OWNER] = { OWNER }
		gdb.skills[OWNER] = { [182] = { skillRank = 1, skillMax = 300 } }
		ns.HashManager:RebuildOnFirstLoad(DS, gdb)
		for _, parent in ipairs({ "guild:accountchars", "guild:skills", "guild:professions" }) do
			S._lastSubhashBroadcast = nil
			S:BroadcastSubhashesToGuild(parent)
		end
		assert.equal(3, #DS.dataCasts)
	end)

	it("refuses a parent it does not know", function()
		S:BroadcastSubhashesToGuild("guild:bananas")
		assert.equal(0, #DS.dataCasts)
	end)

	it("coalesces a burst for an unchanged roll-up", function()
		S:BroadcastSubhashesToGuild("guild:cooldowns")
		S:BroadcastSubhashesToGuild("guild:cooldowns")
		assert.equal(1, #DS.dataCasts)
	end)

	it("sends again once the roll-up has changed", function()
		S:BroadcastSubhashesToGuild("guild:cooldowns")
		gdb.cooldowns["Third-Testrealm"] = { [17187] = NOW + 5 }
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, "Third-Testrealm")
		S:BroadcastSubhashesToGuild("guild:cooldowns")
		assert.equal(2, #DS.dataCasts)
	end)
end)

describe("BroadcastPlayerSubhashes", function()
	it("sends a per-player hash list for the profession", function()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = ns:GetCurrentGuildTag() } } }
		S:BroadcastPlayerSubhashes(ALCHEMY)
		local p = DS.dataCasts[1].payload
		assert.equal("crafter-hashes", p.type)
		assert.is_nil(p.leaves)
		assert.equal(ALCHEMY, p.profId)
		assert.is_true(p.players[OWNER] ~= nil)
		assert.same(ns.HashManager:GetProfessionPlayerSubhashes(DS, gdb, ALCHEMY), p.players)
	end)

	it("sends nothing for a profession with no crafters", function()
		S:BroadcastPlayerSubhashes(ALCHEMY)
		assert.equal(0, #DS.dataCasts)
	end)
end)

describe("ServeCrafters", function()
	it("answers a whole-profession request with the per-player hash list", function()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = ns:GetCurrentGuildTag() } } }
		S:ServeCrafters("crafters:" .. ALCHEMY)
		S:ServeCrafters("crafters:" .. ALCHEMY)
		assert.equal(1, #DS.dataCasts)
		assert.equal("crafter-hashes", DS.dataCasts[1].payload.type)
	end)

	it("answers a released client, which does not ask per player, with the whole crafter list", function()
		local tag = ns:GetCurrentGuildTag()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = tag, [ME] = tag } } }
		S:ServeLeaves({ "crafters:" .. ALCHEMY })
		assert.equal(1, #DS.dataCasts)
		assert.same({ [2330] = { [OWNER] = tag, [ME] = tag } },
			DS.dataCasts[1].payload.leaves["crafters:" .. ALCHEMY].data)
	end)

	it("drops the orphan hash of a profession with no crafters", function()
		gdb.hashes["crafters:" .. ALCHEMY] = { hash = 5, updatedAt = 5 }
		S:ServeCrafters("crafters:" .. ALCHEMY)
		assert.equal(0, #DS.dataCasts)
		assert.is_nil(gdb.hashes["crafters:" .. ALCHEMY])
	end)
end)

describe("a guild broadcast still on its way out", function()
	local LEAF = "cooldown:" .. OWNER
	local sync

	before_each(function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		gdb.hashes[LEAF] = { hash = 111, updatedAt = 50, abs = true }
		DS.BROADCAST_DATA_ONCOMPLETE = true
		DS.BroadcastData = function(_, payload, dist, prio, onComplete)
			DS.dataCasts[#DS.dataCasts + 1] = { payload = payload, dist = dist, prio = prio, onComplete = onComplete }
			if sync then onComplete(sync) end
			return true, 200
		end
		sync = nil
	end)

	local function finish(n, verdict)
		DS.dataCasts[n].onComplete({ verdict = verdict })
	end

	it("is not sent again while it is queued, long after the old hold", function()
		S:BroadcastLeafToGuild(LEAF)
		env.serverTime = NOW + 120
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(1, #DS.dataCasts)
	end)

	it("starts the resend hold when the send completes", function()
		S:BroadcastLeafToGuild(LEAF)
		env.serverTime = NOW + 50
		finish(1, "delivered")
		env.serverTime = NOW + 59
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(1, #DS.dataCasts)
		env.serverTime = NOW + 60
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(2, #DS.dataCasts)
	end)

	it("may be sent again at once after the client refused it", function()
		S:BroadcastLeafToGuild(LEAF)
		finish(1, "refused")
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(2, #DS.dataCasts)
	end)

	it("may be sent again at once when it was never attempted", function()
		S:BroadcastLeafToGuild(LEAF)
		finish(1, "not-attempted")
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(2, #DS.dataCasts)
	end)

	it("is sent again when no completion ever arrives", function()
		S:BroadcastLeafToGuild(LEAF)
		env.serverTime = NOW + 599
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(1, #DS.dataCasts)
		env.serverTime = NOW + 600
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(2, #DS.dataCasts)
	end)

	it("handles a completion that arrives before the send call returns", function()
		sync = { verdict = "delivered" }
		S:BroadcastLeafToGuild(LEAF)
		sync = nil
		env.serverTime = NOW + 10
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(2, #DS.dataCasts)
	end)

	it("ignores a late completion for a version it has since replaced", function()
		S:BroadcastLeafToGuild(LEAF)
		gdb.hashes[LEAF].hash = 222
		S:BroadcastLeafToGuild(LEAF)
		finish(1, "refused")
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(2, #DS.dataCasts)
		assert.is_true(S._lastLeafBroadcast[LEAF].pending)
	end)

	it("tracks the roll-up and per-player lists the same way", function()
		ns.HashManager:InvalidateCharCooldowns(DS, gdb, OWNER)
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = ns:GetCurrentGuildTag() } } }
		S:BroadcastSubhashesToGuild("guild:cooldowns")
		S:BroadcastPlayerSubhashes(ALCHEMY)
		assert.equal(2, #DS.dataCasts)
		assert.equal("function", type(DS.dataCasts[1].onComplete))
		assert.equal("function", type(DS.dataCasts[2].onComplete))
		env.serverTime = NOW + 120
		S:BroadcastSubhashesToGuild("guild:cooldowns")
		S:BroadcastPlayerSubhashes(ALCHEMY)
		assert.equal(2, #DS.dataCasts)
	end)

	it("passes no callback to a DeltaSync that does not report completion", function()
		DS.BROADCAST_DATA_ONCOMPLETE = nil
		S:BroadcastLeafToGuild(LEAF)
		local fields = {}
		for k in pairs(DS.dataCasts[1]) do fields[#fields + 1] = k end
		table.sort(fields)
		assert.same({ "dist", "payload", "prio" }, fields)
		env.serverTime = NOW + 11
		S:BroadcastLeafToGuild(LEAF)
		assert.equal(2, #DS.dataCasts)
	end)
end)

describe("BroadcastSubhashesToGuild with the requester's buckets", function()
	local HM
	before_each(function()
		HM = ns.HashManager
		for i = 1, 40 do
			gdb.hashes["professions:P" .. i] = { hash = i, updatedAt = 50 }
		end
	end)

	it("sends only the buckets that differ", function()
		local buckets = HM:GetBuckets(gdb, "guild:professions")
		gdb.hashes["professions:P7"].hash = 7007
		S:BroadcastSubhashesToGuild("guild:professions", buckets)
		local sent, n = DS.dataCasts[1].payload.subhashes, 0
		for _ in pairs(sent) do n = n + 1 end
		assert.equal(7007, sent["professions:P7"].hash)
		assert.is_true(n < 10)
	end)

	it("answers with an empty list when nothing differs, so the session completes", function()
		S:BroadcastSubhashesToGuild("guild:professions", HM:GetBuckets(gdb, "guild:professions"))
		assert.same({}, DS.dataCasts[1].payload.subhashes)
	end)

	it("includes a leaf the requester does not hold at all", function()
		local buckets = HM:GetBuckets(gdb, "guild:professions")
		gdb.hashes["professions:New"] = { hash = 99, updatedAt = 50 }
		S:BroadcastSubhashesToGuild("guild:professions", buckets)
		assert.equal(99, DS.dataCasts[1].payload.subhashes["professions:New"].hash)
	end)

	it("sends the whole list for buckets of another size", function()
		S:BroadcastSubhashesToGuild("guild:professions", { 1, 2, 3 })
		local n = 0
		for _ in pairs(DS.dataCasts[1].payload.subhashes) do n = n + 1 end
		assert.equal(40, n)
	end)

	it("has no buckets for an unknown roll-up", function()
		assert.is_nil(HM:GetBuckets(gdb, "guild:bananas"))
	end)
end)

