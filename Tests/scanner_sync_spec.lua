-- Scanner's wire half: what we put on the wire, and what we do with what
-- arrives.
--
-- The rules being pinned here are the ones the sync protocol lives or dies by:
--   * A cooldown leaf ships ABSOLUTE expiry plus the owner's minted token, and a
--     receiver adopts both VERBATIM. Reconstructing "now + remaining" on each hop
--     inflated the value by the transmission latency, changed the hash, and kept
--     guild:cooldowns from ever converging.
--   * Nobody may overwrite our OWN cooldowns; we mint those locally.
--   * A leaf we hold no DATA for must advertise a stamp of -1, not the timestamp
--     of a leftover orphan hash — otherwise the owner's real copy isn't "strictly
--     newer", it stays silent, and the data can never reach us.
--
-- DeltaSync is represented here by a recorder: what is under test is Scanner's
-- DECISION (which keys to request, with which stamps), not the library's
-- delivery, which has its own suite.

---@diagnostic disable: duplicate-set-field, redundant-return-value, redundant-parameter
package.path = "./Tests/?.lua;" .. package.path
local env = require("env_togpm")

local ns, S, gdb, DS
local ME    = "Testchar-Testrealm"
local OWNER = "Bob-Testrealm"
local ALCHEMY = 171
local NOW = 1000000

-- A DeltaSync stand-in that RECORDS what Scanner asks for while delegating the
-- hashing to the REAL library — the receive path recomposes roll-ups through
-- HashManager, and faking those hashes would let a convergence bug pass.
local function recorder()
	local real = env.deltaSync()
	local r = { requests = {}, completed = {}, casts = {} }
	r.RequestData = function(_, peer, req)
		r.requests[#r.requests + 1] = { peer = peer, req = real:DeserializeBaseline(real:SerializeBaseline(req)) }
	end
	r.BroadcastData = function(_, payload)
		r.casts[#r.casts + 1] = payload
		return true, 200
	end
	r.p2p = { OnItemCompleted = function(_, key, peer)
		r.completed[#r.completed + 1] = { key = key, peer = peer }
	end }
	r.ComputeHash           = function(_, t) return real:ComputeHash(t) end
	r.ComputeStructuredHash = function(_, t) return real:ComputeStructuredHash(t) end
	return r
end

setup(function()
	ns = env.initDb()
	env.loadModule("Data/CooldownIds.lua")
	-- Loaded for its side effect: Scanner reaches HashManager through the addon
	-- namespace, so it has to exist before Scanner runs.
	env.loadModule("Modules/HashManager.lua")
	S  = env.loadModule("Scanner.lua").Scanner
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
	S:ForgetPlayerPulls()
	S._lastLeafBroadcast, S._lastSubhashBroadcast = nil, nil
end)

describe("BuildLeafPayload — cooldowns", function()
	it("ships absolute expiry, flagged as the absolute format", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 3600 }
		local p = S:BuildLeafPayload("cooldown:" .. OWNER)
		local leaf = p.leaves["cooldown:" .. OWNER]
		assert.equal(1, leaf.abs)
		assert.equal(NOW + 3600, leaf.data[17187])
	end)

	it("ships the owner's minted token, not a recomputed one", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 3600 }
		gdb.hashes["cooldown:" .. OWNER] = { hash = 4242, updatedAt = 77, abs = true }
		local leaf = S:BuildLeafPayload("cooldown:" .. OWNER).leaves["cooldown:" .. OWNER]
		assert.equal(4242, leaf.hash)
		assert.equal(77, leaf.updatedAt)
	end)

	it("piggybacks the owner's scan time", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		gdb.lastScan[OWNER] = { cooldowns = 555, skills = 999 }
		local p = S:BuildLeafPayload("cooldown:" .. OWNER)
		assert.same({ [OWNER] = { cooldowns = 555 } }, p.lastScan)
	end)

	it("refuses to build a payload for a bucket we do not hold", function()
		assert.is_nil(S:BuildLeafPayload("cooldown:Nobody-Testrealm"))
		gdb.cooldowns[OWNER] = {}
		assert.is_nil(S:BuildLeafPayload("cooldown:" .. OWNER))
	end)

	it("drops a non-numeric expiry rather than shipping it", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60, [999] = "soon" }
		local leaf = S:BuildLeafPayload("cooldown:" .. OWNER).leaves["cooldown:" .. OWNER]
		assert.is_nil(leaf.data[999])
	end)

	it("sends no presence beacon, which makes a released client send a request DeltaSync strips", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		assert.is_nil(S:BuildLeafPayload("cooldown:" .. OWNER).subsync)
	end)
end)

describe("BuildLeafPayload — other leaves", function()
	it("ships an alt-group claim", function()
		gdb.altClaims[OWNER] = { OWNER, "Alt-Testrealm" }
		local leaf = S:BuildLeafPayload("accountchars:" .. OWNER).leaves["accountchars:" .. OWNER]
		assert.same({ OWNER, "Alt-Testrealm" }, leaf.data)
	end)

	it("refuses an empty alt-group claim", function()
		gdb.altClaims[OWNER] = {}
		assert.is_nil(S:BuildLeafPayload("accountchars:" .. OWNER))
	end)

	it("ships the full profession snapshot", function()
		gdb.skills[OWNER] = {
			[ALCHEMY] = { skillRank = 300, skillMax = 300 },
			[182]     = { skillRank = 150, skillMax = 300 },
		}
		local leaf = S:BuildLeafPayload("professions:" .. OWNER).leaves["professions:" .. OWNER]
		assert.same({ ["171"] = { r = 300, m = 300 }, ["182"] = { r = 150, m = 300 } }, leaf.data)
	end)

	it("ships only GATHERING skills on the legacy skills leaf", function()
		gdb.skills[OWNER] = {
			[ALCHEMY] = { skillRank = 300, skillMax = 300 },
			[182]     = { skillRank = 150, skillMax = 300 },
		}
		local leaf = S:BuildLeafPayload("skills:" .. OWNER).leaves["skills:" .. OWNER]
		assert.same({ ["182"] = { r = 150, m = 300 } }, leaf.data)
	end)

	it("refuses a skills leaf for a character with only crafting skills", function()
		gdb.skills[OWNER] = { [ALCHEMY] = { skillRank = 300, skillMax = 300 } }
		assert.is_nil(S:BuildLeafPayload("skills:" .. OWNER))
		assert.is_nil(S:BuildLeafPayload("professions:Nobody-Testrealm"))
	end)

	it("refuses a leaf key it does not recognise", function()
		assert.is_nil(S:BuildLeafPayload("banana:1"))
	end)
end)

describe("BuildLeafPayload — crafters", function()
	local TAG
	before_each(function()
		TAG = ns:GetCurrentGuildTag()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = TAG } } }
	end)

	it("ships each crafter's ORIGIN tag so attribution survives a relay", function()
		local leaf = S:BuildLeafPayload("crafters:" .. ALCHEMY).leaves["crafters:" .. ALCHEMY]
		assert.equal(TAG, leaf.data[2330][OWNER])
	end)

	it("piggybacks skill ranks and specialisations for that profession", function()
		gdb.skills[OWNER] = { [ALCHEMY] = { skillRank = 275, skillMax = 300 } }
		gdb.specializations[OWNER] = { [ALCHEMY] = 28672 }
		local p = S:BuildLeafPayload("crafters:" .. ALCHEMY)
		assert.same({ skillRank = 275, skillMax = 300 }, p.skills[ALCHEMY][OWNER])
		assert.equal(28672, p.specializations[ALCHEMY][OWNER])
	end)

	it("narrows to the requested players when the peer asked for a subset", function()
		local other = "Other-Testrealm"
		gdb.recipes[ALCHEMY][2331] = { crafters = { [other] = TAG } }
		gdb.skills[other] = { [ALCHEMY] = { skillRank = 1, skillMax = 300 } }
		local p = S:BuildLeafPayload("crafters:" .. ALCHEMY, { [OWNER] = true })
		assert.is_true(p.leaves["crafters:" .. ALCHEMY].data[2330] ~= nil)
		assert.is_nil(p.leaves["crafters:" .. ALCHEMY].data[2331])
		assert.is_nil(p.skills and p.skills[ALCHEMY] and p.skills[ALCHEMY][other])
	end)

	it("refuses a profession with no crafters at all", function()
		gdb.recipes[ALCHEMY][2330].crafters = {}
		assert.is_nil(S:BuildLeafPayload("crafters:" .. ALCHEMY))
		assert.is_nil(S:BuildLeafPayload("crafters:999"))
		assert.is_nil(S:BuildLeafPayload("crafters:notanumber"))
	end)
end)

describe("OnGuildDataReceived — gates", function()
	it("ignores a malformed payload", function()
		S:OnGuildDataReceived("Bob", nil)
		S:OnGuildDataReceived("Bob", "not a table")
		S:OnGuildDataReceived("Bob", {})                    -- no charKey
		S:OnGuildDataReceived("Bob", { charKey = 42 })      -- charKey not a string
		assert.equal(0, #DS.requests)
	end)

	it("ignores the echo of our own broadcast", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		S:OnGuildDataReceived("Testchar", {
			charKey = ME,
			leaves = { ["cooldown:" .. OWNER] = { data = { [17187] = NOW + 999 }, abs = 1, hash = 1, updatedAt = 9 } },
		})
		assert.equal(NOW + 60, gdb.cooldowns[OWNER][17187])
	end)

	it("ignores everything while guildless", function()
		env.guildName = nil
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER,
			leaves = { ["cooldown:" .. OWNER] = { data = { [17187] = NOW + 60 }, abs = 1, hash = 1, updatedAt = 9 } },
		})
		env.guildName = "Testguild"
		assert.is_nil(gdb.cooldowns[OWNER])
	end)

	it("drops a payload from a guild we do not federate with", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER,
			guildKey = "Horde-Strangers",
			leaves = { ["cooldown:" .. OWNER] = { data = { [17187] = NOW + 60 }, abs = 1, hash = 1, updatedAt = 9 } },
		})
		assert.is_nil(gdb.cooldowns[OWNER])
	end)

	it("merges incoming scan times, newest wins", function()
		gdb.lastScan[OWNER] = { cooldowns = 500 }
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER,
			leaves  = {},
			lastScan = { [OWNER] = { cooldowns = 400, skills = 900 } },
		})
		assert.equal(500, gdb.lastScan[OWNER].cooldowns)   -- ours was newer
		assert.equal(900, gdb.lastScan[OWNER].skills)
	end)

	it("still merges a released client's payload that carries the retired subsync marker", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER,
			subsync = 1,
			leaves = { ["cooldown:" .. OWNER] = { data = { [17187] = NOW + 60 }, abs = 1, hash = 1, updatedAt = 9 } },
		})
		assert.equal(NOW + 60, gdb.cooldowns[OWNER][17187])
		assert.equal(0, #DS.requests)
	end)

	it("skips a leaf whose key is not text and still merges the good one beside it", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER,
			leaves = {
				[1] = { data = {}, hash = 1, updatedAt = 9 },
				["cooldown:" .. OWNER] = { data = { [17187] = NOW + 60 }, abs = 1, hash = 1, updatedAt = 9 },
			},
		})
		assert.equal(NOW + 60, gdb.cooldowns[OWNER][17187])
	end)

	it("reads a ride-along skill rank that arrives as text, and treats a garbled one as zero", function()
		gdb.skills[OWNER] = { [ALCHEMY] = { skillRank = 100, skillMax = 150 } }
		local function deliver(rank, max)
			S:OnGuildDataReceived("Bob", {
				charKey = OWNER,
				leaves = { ["crafters:" .. ALCHEMY] = { data = { [2330] = { [OWNER] = true } }, hash = 1, updatedAt = 9 } },
				skills = { [ALCHEMY] = { [OWNER] = { skillRank = rank, skillMax = max } } },
			})
		end
		deliver("250", "300")
		assert.same({ skillRank = 250, skillMax = 300 }, gdb.skills[OWNER][ALCHEMY])
		deliver({}, {})
		assert.same({ skillRank = 250, skillMax = 300 }, gdb.skills[OWNER][ALCHEMY])
	end)

	it("skips a sub-hash whose key is not text and still asks for the good one beside it", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "subhashes", parent = "guild:cooldowns",
			subhashes = {
				[1] = { hash = 2, updatedAt = 10 },
				["cooldown:" .. OWNER] = { hash = 2, updatedAt = 10 },
			},
		})
		assert.equal(1, #DS.requests)
		assert.equal(1, #DS.requests[1].req.keys)
		assert.equal("cooldown:" .. OWNER, DS.requests[1].req.keys[1])
	end)

	it("ignores a per-player list whose profession is not a number", function()
		local list = {
			charKey = OWNER, type = "crafter-hashes", profId = { ALCHEMY },
			players = { [OWNER] = { h = 999999, ts = 100 } },
		}
		S:OnGuildDataReceived("Bob", list)
		assert.equal(0, #DS.requests)
		assert.equal(0, #DS.completed)
		assert.is_nil(S._playerPulls)
		list.profId = ALCHEMY
		S:OnGuildDataReceived("Bob", list)
		assert.equal(1, #DS.requests)
		assert.equal(1, #DS.completed)
		assert.is_table(S._playerPulls)
	end)

	it("reads a per-player list whose profession arrives as text", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "crafter-hashes", profId = tostring(ALCHEMY),
			players = { [OWNER] = { h = 999999, ts = 100 } },
		})
		assert.equal(1, #DS.requests)
		assert.equal("crafters:" .. ALCHEMY, DS.requests[1].req.parent)
		assert.is_table(S._playerPulls[ALCHEMY][OWNER])
		assert.is_nil(S._playerPulls[tostring(ALCHEMY)])
	end)
end)

describe("OnGuildDataReceived — cooldown adoption", function()
	local function deliver(token, ts, expiry, owner)
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER,
			leaves = { ["cooldown:" .. (owner or OWNER)] = {
				data = { [17187] = expiry }, abs = 1, hash = token, updatedAt = ts,
			} },
		})
	end

	it("adopts a leaf we hold nothing for, verbatim", function()
		deliver(1234, 500, NOW + 7200)
		assert.equal(NOW + 7200, gdb.cooldowns[OWNER][17187])
		assert.equal(1234, gdb.hashes["cooldown:" .. OWNER].hash)
		assert.equal(500, gdb.hashes["cooldown:" .. OWNER].updatedAt)
	end)

	it("ignores a re-send of the same token", function()
		deliver(1234, 500, NOW + 7200)
		deliver(1234, 500, NOW + 1)
		assert.equal(NOW + 7200, gdb.cooldowns[OWNER][17187])
	end)

	it("takes a strictly newer version", function()
		deliver(1234, 500, NOW + 7200)
		deliver(5678, 600, NOW + 9999)
		assert.equal(NOW + 9999, gdb.cooldowns[OWNER][17187])
	end)

	it("refuses an equally-aged different token, so two peers cannot ping-pong", function()
		-- Mixed-version rollout: two upgraded clients can hold different drifted
		-- tokens with the same owner timestamp. `>=` would let them adopt each
		-- other's copy forever and churn the Cooldowns tab.
		deliver(1234, 500, NOW + 7200)
		deliver(9999, 500, NOW + 1)
		assert.equal(NOW + 7200, gdb.cooldowns[OWNER][17187])
	end)

	it("upgrades a legacy copy to the authoritative absolute one", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 10 }
		gdb.hashes["cooldown:" .. OWNER] = { hash = 111, updatedAt = 900 }  -- no .abs
		deliver(222, 1, NOW + 7200)
		assert.equal(NOW + 7200, gdb.cooldowns[OWNER][17187])
	end)

	it("never lets a peer overwrite our OWN cooldowns", function()
		gdb.cooldowns[ME] = { [17187] = NOW + 60 }
		deliver(4321, 99999, NOW + 99999, ME)
		assert.equal(NOW + 60, gdb.cooldowns[ME][17187])
	end)
end)

describe("OnGuildDataReceived — alt-group adoption", function()
	local function deliver(entry)
		entry.data = entry.data or { OWNER, "Alt-Testrealm" }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["accountchars:" .. OWNER] = entry } })
	end

	it("takes a newer group whose revision-2 hash differs even when revision 1 matches", function()
		gdb.altClaims[OWNER] = { OWNER }
		gdb.hashes["accountchars:" .. OWNER] = { hash = 7, hashV2 = 70, updatedAt = 500 }
		deliver({ hash = 7, hashV2 = 71, updatedAt = 600 })
		assert.same({ "Alt-Testrealm", OWNER }, gdb.altClaims[OWNER])
		assert.equal(71, gdb.hashes["accountchars:" .. OWNER].hashV2)
		assert.equal(600, gdb.hashes["accountchars:" .. OWNER].updatedAt)
	end)

	it("takes a newer cooldown leaf whose revision-2 hash differs even when revision 1 matches", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 10 }
		gdb.hashes["cooldown:" .. OWNER] = { hash = 7, hashV2 = 70, updatedAt = 500, abs = true }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["cooldown:" .. OWNER] = {
			data = { [17187] = NOW + 7200 }, abs = 1, hash = 7, hashV2 = 71, updatedAt = 600,
		} } })
		assert.equal(NOW + 7200, gdb.cooldowns[OWNER][17187])
		assert.equal(71, gdb.hashes["cooldown:" .. OWNER].hashV2)
	end)

	it("takes a newer professions snapshot whose revision-2 hash differs even when revision 1 matches", function()
		gdb.skills[OWNER] = { [ALCHEMY] = { skillRank = 100, skillMax = 300 } }
		gdb.hashes["professions:" .. OWNER] = { hash = 7, hashV2 = 70, updatedAt = 500 }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["professions:" .. OWNER] = {
			data = { ["171"] = { r = 250, m = 300 } }, hash = 7, hashV2 = 71, updatedAt = 600,
		} } })
		assert.equal(250, gdb.skills[OWNER][ALCHEMY].skillRank)
		assert.equal(71, gdb.hashes["professions:" .. OWNER].hashV2)
	end)

	it("refuses an equal-aged different group", function()
		gdb.altClaims[OWNER] = { OWNER }
		gdb.hashes["accountchars:" .. OWNER] = { hash = 7, hashV2 = 70, updatedAt = 500 }
		deliver({ hash = 8, hashV2 = 80, updatedAt = 500 })
		assert.same({ OWNER }, gdb.altClaims[OWNER])
		assert.equal(70, gdb.hashes["accountchars:" .. OWNER].hashV2)
	end)
end)

describe("OnGuildDataReceived — subhashes diff", function()
	local function subhashes(map, parent)
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "subhashes", parent = parent or "guild:cooldowns",
			subhashes = map,
		})
	end

	it("asks only for the leaves whose hash differs", function()
		gdb.hashes["cooldown:A"] = { hash = 1, updatedAt = 10, abs = true }
		gdb.cooldowns.A = { [17187] = NOW }
		subhashes({
			["cooldown:A"] = { hash = 1, updatedAt = 10 },   -- same
			["cooldown:B"] = { hash = 2, updatedAt = 10 },   -- new to us
		})
		assert.equal(1, #DS.requests)
		assert.equal("leaf-data", DS.requests[1].req.type)
		assert.same({ "cooldown:B", stamps = { ["cooldown:B"] = -1 } }, DS.requests[1].req.keys)
	end)

	it("stamps -1 for a cooldown we hold NO data for", function()
		-- An orphan hash with a real timestamp would make the owner think our copy
		-- is current, so it stays silent and we never receive the data.
		gdb.hashes["cooldown:B"] = { hash = 7, updatedAt = 5000, abs = true }
		subhashes({ ["cooldown:B"] = { hash = 9, updatedAt = 10 } })
		assert.equal(-1, DS.requests[1].req.keys.stamps["cooldown:B"])
	end)

	it("stamps our own updatedAt when we DO hold an authoritative copy", function()
		gdb.cooldowns.B = { [17187] = NOW }
		gdb.hashes["cooldown:B"] = { hash = 7, updatedAt = 5000, abs = true }
		subhashes({ ["cooldown:B"] = { hash = 9, updatedAt = 9000 } })
		assert.equal(5000, DS.requests[1].req.keys.stamps["cooldown:B"])
	end)

	it("does not chase a cooldown copy that is no newer than ours", function()
		gdb.cooldowns.B = { [17187] = NOW }
		gdb.hashes["cooldown:B"] = { hash = 7, updatedAt = 5000, abs = true }
		subhashes({ ["cooldown:B"] = { hash = 9, updatedAt = 4000 } })
		assert.equal(0, #DS.requests)
	end)

	it("does not chase an equal-or-older professions snapshot", function()
		gdb.hashes["professions:B"] = { hash = 7, updatedAt = 5000 }
		subhashes({ ["professions:B"] = { hash = 9, updatedAt = 5000 } }, "guild:professions")
		assert.equal(0, #DS.requests)
	end)

	it("does not chase an equal-or-older alt group, which the receive side would drop", function()
		gdb.hashes["accountchars:B"] = { hash = 7, updatedAt = 5000 }
		subhashes({
			["accountchars:B"] = { hash = 9, updatedAt = 5000 },
			["accountchars:C"] = { hash = 9, updatedAt = 4000 },
		}, "guild:accountchars")
		assert.equal(1, #DS.requests)
		assert.same({ "accountchars:C" }, DS.requests[1].req.keys)
	end)

	it("chases a strictly newer alt group", function()
		gdb.hashes["accountchars:B"] = { hash = 7, updatedAt = 5000 }
		subhashes({ ["accountchars:B"] = { hash = 9, updatedAt = 5001 } }, "guild:accountchars")
		assert.same({ "accountchars:B" }, DS.requests[1].req.keys)
	end)

	it("ignores a legacy skills leaf once we hold the owner's professions snapshot", function()
		gdb.lastScan.B = { professions = 4000 }
		subhashes({ ["skills:B"] = { hash = 9, updatedAt = 9000 } }, "guild:skills")
		assert.equal(0, #DS.requests)
	end)

	it("completes the parent session so the P2P slot frees up", function()
		subhashes({}, "guild:cooldowns")
		assert.equal("guild:cooldowns", DS.completed[1].key)
	end)

	it("stays silent when the peer has gone offline mid-exchange", function()
		env.roster({ { name = "Testchar", isOnline = true } })
		S.GuildRoster = ns.Scanner.GuildRoster
		subhashes({ ["cooldown:B"] = { hash = 2, updatedAt = 10 } })
		assert.equal(0, #DS.requests)
	end)
end)

describe("OnGuildDataReceived — player subhashes", function()
	it("pulls the differing players, newest scan first", function()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = ns:GetCurrentGuildTag() } } }
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "crafter-hashes", profId = ALCHEMY,
			players = {
				[OWNER]            = { h = 999999, ts = 100 },   -- differs
				["Late-Testrealm"] = { h = 888888, ts = 900 },   -- differs, newer
			},
		})
		assert.equal(1, #DS.requests)
		assert.same({ "Late-Testrealm", OWNER }, DS.requests[1].req.keys)
		assert.equal("player-leaf", DS.requests[1].req.type)
		assert.equal("crafters:" .. ALCHEMY, DS.requests[1].req.parent)
	end)

	local function offerBob(hash)
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "crafter-hashes", profId = ALCHEMY,
			players = { [OWNER] = { h = hash or 999999, ts = 100 } },
		})
	end

	it("asks again for a player whose recipes never arrived, after three minutes", function()
		offerBob()
		env.serverTime = NOW + 179
		offerBob()
		assert.equal(1, #DS.requests)
		env.serverTime = NOW + 180
		offerBob()
		assert.equal(2, #DS.requests)
	end)

	it("waits half an hour when they arrived and the two copies still differ", function()
		offerBob()
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["crafters:" .. ALCHEMY] = { data = { [999999] = { [OWNER] = true } }, hash = 1, updatedAt = 1 },
		} })
		env.serverTime = NOW + 1799
		offerBob()
		assert.equal(1, #DS.requests)
		env.serverTime = NOW + 1800
		offerBob()
		assert.equal(2, #DS.requests)
	end)

	it("asks at once when the player has changed, or after the pulls are forgotten", function()
		offerBob()
		offerBob(777777)
		assert.equal(2, #DS.requests)
		S:ForgetPlayerPulls()
		offerBob(777777)
		assert.equal(3, #DS.requests)
	end)

	it("asks at once for a refused player when their newer profession list arrives", function()
		gdb.skills[OWNER]   = { [182] = { skillRank = 1, skillMax = 75 } }
		gdb.lastScan[OWNER] = { professions = 100 }
		gdb.hashes["professions:" .. OWNER] = { hash = 1, updatedAt = 100 }
		local leaf = { ["crafters:" .. ALCHEMY] = {
			data = { [2330] = { [OWNER] = ns:GetCurrentGuildTag() } }, hash = 1, updatedAt = 1,
		} }
		offerBob()
		S:OnGuildDataReceived("Bob", { charKey = "Relay-Testrealm", leaves = leaf })
		local row = gdb.recipes[ALCHEMY] and gdb.recipes[ALCHEMY][2330]
		assert.is_nil(row and row.crafters[OWNER])
		offerBob()
		assert.equal(1, #DS.requests)
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["professions:" .. OWNER] = {
			data = { ["171"] = { r = 5, m = 75 } }, hash = 2, updatedAt = 200,
		} } })
		offerBob()
		assert.equal(2, #DS.requests)
		S:OnGuildDataReceived("Bob", { charKey = "Relay-Testrealm", leaves = leaf })
		assert.equal(ns:GetCurrentGuildTag(), gdb.recipes[ALCHEMY][2330].crafters[OWNER])
	end)

	it("keeps waiting when the newer profession list only raises a skill level", function()
		gdb.skills[OWNER]   = { [ALCHEMY] = { skillRank = 5, skillMax = 75 } }
		gdb.lastScan[OWNER] = { professions = 100 }
		gdb.hashes["professions:" .. OWNER] = { hash = 1, updatedAt = 100 }
		offerBob()
		assert.equal(1, #DS.requests)
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["professions:" .. OWNER] = {
			data = { ["171"] = { r = 6, m = 75 } }, hash = 2, updatedAt = 200,
		} } })
		assert.equal(6, gdb.skills[OWNER][ALCHEMY].skillRank)
		offerBob()
		assert.equal(1, #DS.requests)
	end)

	it("completes the profession's parent session", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "crafter-hashes", profId = ALCHEMY, players = {},
		})
		assert.equal("crafters:" .. ALCHEMY, DS.completed[1].key)
	end)

	it("stays silent when the peer has gone offline mid-exchange", function()
		-- The third copy of the online gate. It had never executed: only the
		-- leaf-data site above was asserted, and this one and onSyncAccepted
		-- were taken on faith because they read the same. They are now ONE
		-- function, and this is the spec that says so for this site.
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = ns:GetCurrentGuildTag() } } }
		env.roster({ { name = "Testchar", isOnline = true } })
		S.GuildRoster = ns.Scanner.GuildRoster
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "crafter-hashes", profId = ALCHEMY,
			players = { [OWNER] = { h = 999999, ts = 100 } },
		})
		assert.equal(0, #DS.requests)
	end)
end)

describe("OnGuildDataReceived — profession merges", function()
	local TAILORING = 197
	local HM, TAG, fired
	local listener = {}

	before_each(function()
		HM = ns.HashManager
		HM._profQueue, HM._drainFrame = nil, nil
		TAG = ns:GetCurrentGuildTag()
		env.setRecipeDB({
			[ALCHEMY]   = { [2330] = { name = "Minor Healing Potion", craftedItemId = 118 } },
			[TAILORING] = { [3914] = { name = "Brown Linen Pants", craftedItemId = 4343 } },
		})
		fired = {}
		ns.RegisterCallback(listener, "GUILD_DATA_UPDATED", function(_, charKey, scopes)
			fired[#fired + 1] = { charKey = charKey, scopes = scopes }
		end)
	end)

	after_each(function()
		ns.UnregisterCallback(listener, "GUILD_DATA_UPDATED")
		HM._profQueue, HM._drainFrame = nil, nil
	end)

	local function crafters(profId, recipeId, extra)
		local payload = {
			charKey = OWNER,
			leaves = { ["crafters:" .. profId] = { data = { [recipeId] = { [OWNER] = TAG } }, hash = 1, updatedAt = 1 } },
		}
		for k, v in pairs(extra or {}) do payload[k] = v end
		S:OnGuildDataReceived("Bob", payload)
	end

	it("hashes the professions a payload touched on later frames, one per frame", function()
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["crafters:" .. ALCHEMY]   = { data = { [2330] = { [OWNER] = TAG } }, hash = 1, updatedAt = 1 },
			["crafters:" .. TAILORING] = { data = { [3914] = { [OWNER] = TAG } }, hash = 1, updatedAt = 1 },
		} })
		assert.equal(TAG, gdb.recipes[ALCHEMY][2330].crafters[OWNER])
		assert.same({ ALCHEMY, TAILORING }, HM._profQueue.order)
		assert.is_nil(gdb.hashes["crafters:" .. ALCHEMY])
		HM:DrainProfessionQueue()
		assert.is_table(gdb.hashes["crafters:" .. ALCHEMY])
		assert.is_nil(gdb.hashes["crafters:" .. TAILORING])
		HM:DrainProfessionQueue()
		assert.is_table(gdb.hashes["crafters:" .. TAILORING])
	end)

	it("prunes a profession the owner's newer snapshot dropped, and says recipes changed", function()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = TAG } } }
		gdb.skills[OWNER] = { [ALCHEMY] = { skillRank = 300, skillMax = 300 } }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["professions:" .. OWNER] = {
			data = { ["182"] = { r = 75, m = 75 } }, hash = 2, updatedAt = 200,
		} } })
		assert.is_nil(gdb.recipes[ALCHEMY][2330].crafters[OWNER])
		assert.is_true(HM._profQueue.pending[ALCHEMY])
		assert.is_true(fired[#fired].scopes.recipes)
		HM:DrainProfessionQueue()
		assert.is_table(gdb.hashes["crafters:" .. ALCHEMY])
	end)

	it("takes a higher gathering rank from an old client's skills leaf", function()
		gdb.skills[OWNER] = { [182] = { skillRank = 100, skillMax = 300, lines = { 7 } } }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["skills:" .. OWNER] = {
			data = { ["182"] = { r = 150, m = 300 }, ["186"] = { r = 50, m = 75 }, bad = { r = 9 } },
			hash = 3, updatedAt = 30,
		} } })
		assert.same({ skillRank = 150, skillMax = 300, lines = { 7 } }, gdb.skills[OWNER][182])
		assert.same({ skillRank = 50, skillMax = 75 }, gdb.skills[OWNER][186])
		assert.is_true(fired[#fired].scopes.skills)
		assert.equal("skills:" .. OWNER, DS.completed[#DS.completed].key)
	end)

	it("keeps the higher rank it holds against an old client's lower one", function()
		gdb.skills[OWNER] = { [182] = { skillRank = 200, skillMax = 300 } }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["skills:" .. OWNER] = {
			data = { ["182"] = { r = "garbled" } }, hash = 3, updatedAt = 30,
		} } })
		assert.same({ skillRank = 200, skillMax = 300 }, gdb.skills[OWNER][182])
		assert.equal(0, #fired)
	end)

	it("ignores an old client's skills leaf once it holds the owner's snapshot", function()
		gdb.lastScan[OWNER] = { professions = 100 }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = { ["skills:" .. OWNER] = {
			data = { ["182"] = { r = 150, m = 300 } }, hash = 3, updatedAt = 30,
		} } })
		assert.is_nil(gdb.skills[OWNER])
		assert.equal("skills:" .. OWNER, DS.completed[#DS.completed].key)
	end)

	it("creates a ride-along skill row for a character with no snapshot", function()
		crafters(ALCHEMY, 2330, { skills = { [ALCHEMY] = { ["Old-Testrealm"] = { skillRank = 120 } } } })
		assert.same({ skillRank = 120, skillMax = 120 }, gdb.skills["Old-Testrealm"][ALCHEMY])
	end)

	it("does not resurrect a profession a character's snapshot left out", function()
		gdb.lastScan["Old-Testrealm"] = { professions = 100 }
		crafters(ALCHEMY, 2330, { skills = { [ALCHEMY] = { ["Old-Testrealm"] = { skillRank = 120 } } } })
		assert.is_nil(gdb.skills["Old-Testrealm"][ALCHEMY])
	end)

	it("records a ride-along specialisation and skips malformed ones", function()
		gdb.specializations = nil
		crafters(ALCHEMY, 2330, { specializations = { [ALCHEMY] = {
			[OWNER] = 28672, [42] = 28675, ["Bad-Testrealm"] = "x",
		} } })
		assert.same({ [OWNER] = { [ALCHEMY] = 28672 } }, gdb.specializations)
		local before = #fired
		crafters(ALCHEMY, 2330, { specializations = { [ALCHEMY] = { [OWNER] = 28672 } } })
		assert.equal(before, #fired)
	end)
end)

describe("OnGuildDataReceived — edge cases", function()
	it("drops everything when there is no guild database", function()
		local realGetGuildDb = ns.GetGuildDb
		ns.GetGuildDb = function() return nil end
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["cooldown:" .. OWNER] = { data = { [17187] = NOW + 60 }, abs = 1, hash = 1, updatedAt = 9 },
		} })
		ns.GetGuildDb = realGetGuildDb
		assert.is_nil(gdb.cooldowns[OWNER])
		assert.equal(0, #DS.completed)
	end)

	it("never asks a peer for our own leaves", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "subhashes", parent = "guild:cooldowns",
			subhashes = {
				["cooldown:" .. ME]    = { hash = 2, updatedAt = 10 },
				["cooldown:" .. OWNER] = { hash = 2, updatedAt = 10 },
			},
		})
		assert.same({ "cooldown:" .. OWNER }, { DS.requests[1].req.keys[1], DS.requests[1].req.keys[2] })
	end)

	it("ignores an old relative-format cooldown leaf", function()
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["cooldown:" .. OWNER] = { data = { [17187] = 3600 }, hash = 1, updatedAt = 9 },
		} })
		assert.is_nil(gdb.cooldowns[OWNER])
		assert.equal("cooldown:" .. OWNER, DS.completed[1].key)
	end)

	it("takes an alt group it has no hash for, and redraws only when the members changed", function()
		local fired = 0
		local listener = {}
		ns.RegisterCallback(listener, "GUILD_DATA_UPDATED", function() fired = fired + 1 end)
		gdb.altClaims[OWNER] = { "Alt-Testrealm", OWNER }
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["accountchars:" .. OWNER] = { data = { OWNER, "Alt-Testrealm", 7 }, hash = 5, updatedAt = 50 },
		} })
		local sameGroup = fired
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["accountchars:" .. OWNER] = { data = { OWNER, "Other-Testrealm" }, hash = 6, updatedAt = 60 },
		} })
		ns.UnregisterCallback(listener, "GUILD_DATA_UPDATED")
		assert.equal(0, sameGroup)
		assert.equal(1, fired)
		assert.same({ OWNER, "Other-Testrealm" }, gdb.altClaims[OWNER])
		assert.equal(6, gdb.hashes["accountchars:" .. OWNER].hash)
	end)

	it("never adopts a profession list a relay made up, one with no owner timestamp", function()
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["professions:" .. OWNER] = { data = { ["171"] = { r = 1, m = 75 } }, hash = 9, updatedAt = 0 },
		} })
		assert.is_nil(gdb.skills[OWNER])
		assert.is_nil(gdb.lastScan[OWNER])
		S:OnGuildDataReceived("Bob", { charKey = OWNER, leaves = {
			["professions:" .. OWNER] = { data = { ["171"] = { r = 1, m = 75 } }, hash = 9, updatedAt = 5 },
		} })
		assert.equal(1, gdb.skills[OWNER][ALCHEMY].skillRank)
	end)
end)

describe("BuildLeafPayload — scan times", function()
	it("piggybacks the owner's alt-group and gathering scan times", function()
		gdb.altClaims[OWNER] = { OWNER }
		gdb.skills[OWNER] = { [182] = { skillRank = 150, skillMax = 300 } }
		gdb.lastScan[OWNER] = { accountchars = 11, skills = 22, cooldowns = 33 }
		assert.same({ [OWNER] = { accountchars = 11 } }, S:BuildLeafPayload("accountchars:" .. OWNER).lastScan)
		assert.same({ [OWNER] = { skills = 22 } }, S:BuildLeafPayload("skills:" .. OWNER).lastScan)
	end)
end)

describe("BroadcastSubhashesToGuild", function()
	it("sends one answer for a repeat ask about the same buckets", function()
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		gdb.hashes["cooldown:" .. OWNER] = { hash = 7, updatedAt = 5, abs = true }
		local buckets = ns.HashManager:GetBuckets(gdb, "guild:cooldowns")
		S:BroadcastSubhashesToGuild("guild:cooldowns", buckets)
		S:BroadcastSubhashesToGuild("guild:cooldowns", buckets)
		assert.equal(1, #DS.casts)
		assert.equal("subhashes", DS.casts[1].type)
	end)
end)

describe("allied-guild data", function()
	local TAG
	local OTHER = "ffffff"

	before_each(function()
		TAG = ns:GetCurrentGuildTag()
		env.guild.model.canViewOfficerNote = true
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = TAG, ["Ally-Otherrealm"] = OTHER } } }
		gdb.recipes[182] = { [9999] = { crafters = { ["Ally-Otherrealm"] = OTHER } } }
		gdb.recipes[333] = { [7777] = {} }
	end)

	it("shares nothing until an allied guild is configured", function()
		assert.is_nil(S:BuildFullGuildPayload())
	end)

	it("shares nothing while guildless", function()
		ns:SetSisterGuilds("Alpha")
		env.guildName = nil
		local p = S:BuildFullGuildPayload()
		env.guildName = "Testguild"
		assert.is_nil(p)
	end)

	it("shares only our own guild's crafters, with their ranks, specialisations and scan times", function()
		ns:SetSisterGuilds("Alpha")
		gdb.hashes["crafters:" .. ALCHEMY] = { hash = 55, updatedAt = 66 }
		gdb.skills[OWNER] = { [ALCHEMY] = { skillRank = 280, skillMax = 300, lines = { 1 } } }
		gdb.skills["Ally-Otherrealm"] = { [ALCHEMY] = { skillRank = 1, skillMax = 75 } }
		gdb.specializations[OWNER] = { [ALCHEMY] = 28672 }
		gdb.lastScan[OWNER] = { [ALCHEMY] = 444, cooldowns = 5 }
		local p = S:BuildFullGuildPayload()
		assert.equal(ME, p.charKey)
		assert.equal(ns:GetGuildKey(), p.guildKey)
		assert.equal(NOW, p.timestamp)
		assert.same({ ["crafters:" .. ALCHEMY] = {
			data = { [2330] = { [OWNER] = true } }, hash = 55, updatedAt = 66,
		} }, p.leaves)
		assert.same({ [ALCHEMY] = { [OWNER] = { skillRank = 280, skillMax = 300 } } }, p.skills)
		assert.same({ [ALCHEMY] = { [OWNER] = 28672 } }, p.specializations)
		assert.same({ [OWNER] = { [ALCHEMY] = 444 } }, p.lastScan)
	end)

	it("sends zero stamps and no ride-alongs when it holds no hash, rank, specialisation or scan time", function()
		ns:SetSisterGuilds("Alpha")
		local p = S:BuildFullGuildPayload()
		assert.equal(0, p.leaves["crafters:" .. ALCHEMY].hash)
		assert.equal(0, p.leaves["crafters:" .. ALCHEMY].updatedAt)
		assert.is_nil(p.skills)
		assert.is_nil(p.specializations)
		assert.is_nil(p.lastScan)
	end)

	it("shares nothing when it holds no crafter of our own", function()
		ns:SetSisterGuilds("Alpha")
		gdb.recipes[ALCHEMY][2330].crafters[OWNER] = nil
		assert.is_nil(S:BuildFullGuildPayload())
	end)

	it("asks an allied peer with our guild and our allied-guild list as proof", function()
		ns:SetSisterGuilds("Alpha")
		S:RequestSisterData("Ally-Otherrealm")
		assert.equal(1, #DS.requests)
		assert.equal("Ally-Otherrealm", DS.requests[1].peer)
		assert.equal("sister-pull", DS.requests[1].req.type)
		assert.equal(ns:GetGuildKey(), DS.requests[1].req.parent)
		assert.same(ns:GetSisterGuildKeySet(), DS.requests[1].req.keys)
	end)

	it("asks nobody without a peer or a sync host", function()
		S:RequestSisterData(nil)
		S:RequestSisterData("")
		S.DS = nil
		S:RequestSisterData("Ally-Otherrealm")
		S.DS = DS
		assert.equal(0, #DS.requests)
	end)
end)

describe("requests over the real DeltaSync wire format", function()
	local KEY = "crafters:" .. ALCHEMY
	local TAG
	local function wire() return DS.requests[#DS.requests].req end

	before_each(function()
		TAG = ns:GetCurrentGuildTag()
		gdb.recipes[ALCHEMY] = { [2330] = { crafters = { [OWNER] = TAG, [ME] = TAG } } }
		gdb.cooldowns[OWNER] = { [17187] = NOW + 60 }
		gdb.hashes["cooldown:" .. OWNER] = { hash = 111, updatedAt = 50, abs = true }
	end)

	it("a crafters offer is answered with the per-player list", function()
		S:RequestOffered(KEY, "Bob")
		assert.same({ KEY, perPlayer = 1 }, wire().keys)
		S:ServeLeaves(wire().keys)
		assert.equal(1, #DS.casts)
		assert.equal("crafter-hashes", DS.casts[1].type)
	end)

	it("a released client's plain crafters request still gets the whole list", function()
		S:ServeLeaves({ KEY })
		assert.same({ [OWNER] = TAG, [ME] = TAG }, DS.casts[1].leaves[KEY].data[2330])
	end)

	it("a player pull is answered with only those players", function()
		S:OnGuildDataReceived("Bob", {
			charKey = OWNER, type = "crafter-hashes", profId = ALCHEMY,
			players = { [OWNER] = { h = 1, ts = 1 } },
		})
		S:ServePlayers(wire().parent, wire().keys)
		assert.equal(1, #DS.casts)
		assert.same({ [OWNER] = TAG }, DS.casts[1].leaves[KEY].data[2330])
	end)

	it("answering a player pull leaves our own request for that profession open", function()
		S:ServePlayers(KEY, { OWNER })
		assert.equal(1, #DS.casts)
		assert.equal(0, #DS.completed)
		S:ServeLeaves({ KEY })
		assert.equal(2, #DS.casts)
		assert.equal(KEY, DS.completed[1].key)
	end)

	it("a one-player reply to somebody else leaves our own request open, a whole list closes it", function()
		S:ServePlayers(KEY, { OWNER })
		local reply = DS.casts[1]
		reply.charKey = OWNER
		S:OnGuildDataReceived("Bob", reply)
		assert.equal(0, #DS.completed)
		S:ServeLeaves({ KEY })
		local whole = DS.casts[2]
		whole.charKey = OWNER
		assert.is_nil(whole.scoped)
		S:OnGuildDataReceived("Bob", whole)
		assert.equal(2, #DS.completed)
		assert.same({ key = KEY, peer = "Bob" }, DS.completed[2])
	end)

	it("ignores a player pull for anything but a profession", function()
		S:ServePlayers("cooldown:" .. OWNER, { OWNER })
		S:ServePlayers(nil, { OWNER })
		S:ServePlayers(KEY, { 42 })
		assert.equal(0, #DS.casts)
	end)

	it("a roll-up offer carries our buckets", function()
		S:RequestOffered("guild:cooldowns", "Bob")
		assert.equal("subhashes", wire().type)
		assert.equal("guild:cooldowns", wire().parent)
		assert.same(ns.HashManager:GetBuckets(gdb, "guild:cooldowns"), wire().keys)
	end)

	it("a single-leaf offer asks for that leaf, and an unknown one asks for nothing", function()
		S:RequestOffered("cooldown:" .. OWNER, "Bob")
		assert.same({ "cooldown:" .. OWNER }, wire().keys)
		S:RequestOffered("guild:bananas", "Bob")
		assert.equal(1, #DS.requests)
	end)

	it("asks nothing of a peer who has gone offline", function()
		env.roster({ { name = "Testchar", isOnline = true } })
		S.GuildRoster = ns.Scanner.GuildRoster
		S:RequestOffered(KEY, "Bob")
		assert.equal(0, #DS.requests)
	end)

	it("serves a cooldown only to a requester whose copy is older", function()
		local leaf = "cooldown:" .. OWNER
		S:ServeLeaves({ leaf, stamps = { [leaf] = 50 } })
		assert.equal(0, #DS.casts)
		S:ServeLeaves({ leaf, stamps = { [leaf] = 49 } })
		assert.equal(1, #DS.casts)
	end)

	it("holds one player's repeat even when another player's recipes changed", function()
		S:ServePlayers(KEY, { OWNER })
		gdb.recipes[ALCHEMY][2331] = { crafters = { [ME] = TAG } }
		gdb.hashes[KEY] = { hash = 5, updatedAt = 5 }
		S:ServePlayers(KEY, { OWNER })
		assert.equal(1, #DS.casts)
		gdb.recipes[ALCHEMY][2331].crafters[OWNER] = TAG
		S:ServePlayers(KEY, { OWNER })
		assert.equal(2, #DS.casts)
	end)
end)

--- The gate itself, because it now has one implementation and three call sites.
--- Every outbound RequestData is behind it, so a wrong answer here is either
--- "sync stops working" or "we send to someone who left".
describe("Scanner:PeerIsOffline", function()
	it("is true for a guildmate the roster reports offline", function()
		env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = false } })
		S.GuildRoster = ns.Scanner.GuildRoster
		assert.is_true(S:PeerIsOffline("Bob"))
	end)

	it("is false for one it reports online", function()
		env.roster({ { name = "Testchar", isOnline = true }, { name = "Bob", isOnline = true } })
		S.GuildRoster = ns.Scanner.GuildRoster
		assert.is_false(S:PeerIsOffline("Bob"))
	end)

	it("is FALSE with no roster library, which is the load-bearing case", function()
		-- Knowing nothing about who is online must not be read as "everyone is
		-- offline": that would refuse every send and disable sync entirely,
		-- rather than protect it. This is why the gate is a named function and
		-- not an inline `and` -- the nil case is a decision, not an accident.
		S.GuildRoster = nil
		assert.is_false(S:PeerIsOffline("Bob"))
	end)

	it("answers a boolean, never a nil, so a caller can assert on it", function()
		S.GuildRoster = nil
		assert.equal("boolean", type(S:PeerIsOffline("Bob")))
	end)
end)
