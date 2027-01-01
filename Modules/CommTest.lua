local _, addon = ...
local Ace = addon.lib

local SendAddon =
    (C_ChatInfo and C_ChatInfo.SendAddonMessage) or _G.SendAddonMessage
local RegisterPrefix =
    C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix

local RAW_PREFIX = "TOGPMprobe"
local ACE_PREFIX = "TOGPMprobeA"
local PROBE_CHAN = "TOGPMprobechan"

local LISTEN_SECONDS = 8

local run = nil
local seq = 0

local rawFrame
local timerFrame

local function recordReceipt(message, channel, sender)
    if not run then return end
    local nonce = message and message:match("^([^|]+)|")
    if not nonce then return end
    local probe = run.byNonce[nonce]
    if not probe then return end
    if probe.recv then return end
    probe.recv    = true
    probe.recvVia = channel or "?"
    probe.recvFrom = sender or "?"
    probe.recvAfter = (GetTime() - probe.sentAt) * 1000
end

local function ensureRawListener()
    if rawFrame then return end
    rawFrame = CreateFrame("Frame")
    rawFrame:SetScript("OnEvent", function(_, _, prefix, message, channel, sender)
        if prefix ~= RAW_PREFIX then return end
        recordReceipt(message, channel, sender)
    end)
end

local function newNonce()
    seq = seq + 1
    return string.format("%d.%d", math.floor(GetTime() * 1000) % 1000000, seq)
end

local function addProbe(label, send)
    local nonce = newNonce()
    local probe = {
        label  = label,
        nonce  = nonce,
        sentAt = GetTime(),
        recv   = false,
    }
    run.probes[#run.probes + 1] = probe
    run.byNonce[nonce] = probe

    local ok, err = pcall(send, nonce .. "|" .. label, probe)
    probe.sentOk  = ok
    if not ok then probe.sentErr = tostring(err) end
    return probe
end

local function pad(s, n)
    s = tostring(s)
    if #s >= n then return s end
    return s .. string.rep(" ", n - #s)
end

local function buildReport()
    local p = function(...) Ace:Print(...) end
    local _, _, _, build = GetBuildInfo()
    local ver = addon.isRetail and "Retail"
        or addon.isCata and "Cata" or addon.isMoP and "MoP"
        or addon.isWrath and "Wrath" or addon.isTBC and "TBC"
        or addon.isVanilla and "Vanilla" or "?"
    local guild = addon.GetGuildKey and addon:GetGuildKey() or nil

    p(("|cffFF8000UPM CommTest|r — build %s (%s)  guild: %s"):format(
        tostring(build), ver, guild or "|cff999999none|r"))

    local guildRawRecv, guildAceRecv, guildAceDelivered
    for _, probe in ipairs(run.probes) do
        local status
        if not probe.sentOk then
            status = "|cffff4444SENT-FAIL|r " .. (probe.sentErr or "")
        elseif probe.delivered == false or probe.reason == "rejected"
                or probe.reason == "error" then
            status = ("|cffff4444NOT SENT|r  client refused it (%s)"):format(
                probe.reason or "refused")
        elseif probe.reason == "lost" then
            status = "|cffff4444LOST|r  queue gave up after retries (see /acq status: stalls=N)"
        elseif probe.recv then
            status = ("|cff00ff00RECV|r  via %s from %s  (%dms)"):format(
                probe.recvVia, probe.recvFrom, probe.recvAfter or 0)
        elseif probe.wantsVerdict and probe.delivered == nil then
            status = "|cffff4444NO REPLY|r  (no delivery verdict yet — check /acq status)"
        else
            status = "|cffff4444NO REPLY|r"
        end
        p("  " .. pad(probe.label, 18) .. status)
        if probe.label == "raw GUILD"     then guildRawRecv = probe.recv end
        if probe.label == "ace GUILD"     then
            guildAceRecv      = probe.recv
            guildAceDelivered = probe.delivered
        end
    end

    p("|cffFF8000Verdict:|r")
    if not guild then
        p("  Not in a guild — GUILD probes were skipped. Join a guild and re-run for the decisive test.")
    elseif guildRawRecv == false then
        p("  |cffff4444GUILD addon relay appears BROKEN|r — your own guild addon")
        p("  message never echoed back. The server core is dropping guild addon")
        p("  traffic (the suspected Cata per-channel opcode gap). Sync over GUILD")
        p("  cannot work here; a WHISPER/CHANNEL fallback is needed.")
    elseif guildRawRecv and guildAceDelivered == false then
        p("  |cffffd100GUILD raw works; the client REFUSED the AceComm send|r — that")
        p("  message never reached the wire, so it says nothing about the core. Re-run")
        p("  in a moment; if it keeps happening, check |cffFF8000/acq status|r for a send")
        p("  queue that is blocked or counting refusals.")
    elseif guildRawRecv and guildAceRecv == false then
        p("  |cffffd100GUILD raw works but AceComm GUILD does not|r — the core relays")
        p("  guild addon messages, so the break is in the AceComm/queue/chunking")
        p("  wrapper, not the server. Investigate AceCommQueue under this core.")
    elseif guildRawRecv then
        p("  |cff00ff00GUILD addon relay works.|r If sync still fails, the cause is")
        p("  elsewhere (throttle, whisper restrictions, or higher-level logic).")
    end
    p("  WHISPER/CHANNEL results above show which fallback channels are viable.")
    p("Copy the lines above and paste them back to compare home vs. private server.")
end

local function finish()
    if not run then return end
    if rawFrame then rawFrame:UnregisterAllEvents() end
    if Ace.UnregisterComm then Ace:UnregisterComm(ACE_PREFIX) end
    if run.joinedChannel and LeaveChannelByName then
        LeaveChannelByName(PROBE_CHAN)
    end
    buildReport()
    run = nil
end

function addon:RunCommTest(args)
    if run then
        Ace:Print("|cffFF8000CommTest|r already running — wait for it to finish.")
        return
    end

    local target
    if args then
        local t = strtrim(args)
        if t ~= "" then target = t end
    end

    run = { probes = {}, byNonce = {} }

    ensureRawListener()
    rawFrame:RegisterEvent("CHAT_MSG_ADDON")
    if RegisterPrefix then
        RegisterPrefix(RAW_PREFIX)
        RegisterPrefix(ACE_PREFIX)
    end
    if Ace.RegisterComm then
        Ace:RegisterComm(ACE_PREFIX, function(_, message, distribution, sender)
            recordReceipt(message, distribution, sender)
        end)
    end

    local me = UnitName("player")

    if IsInGuild and IsInGuild() then
        addProbe("raw GUILD", function(msg)
            SendAddon(RAW_PREFIX, msg, "GUILD")
        end)
        if Ace.SendCommMessage then
            addProbe("ace GUILD", function(msg, probe)
                probe.wantsVerdict = true
                Ace:SendCommMessage(ACE_PREFIX, msg, "GUILD", nil, "NORMAL",
                    function(_, _, _, delivered, reason)
                        probe.delivered = delivered
                        probe.reason    = reason
                    end)
            end)
        end
    end

    addProbe("raw WHISPER>self", function(msg)
        SendAddon(RAW_PREFIX, msg, "WHISPER", me)
    end)
    if target then
        addProbe("raw WHISPER>peer", function(msg)
            SendAddon(RAW_PREFIX, msg, "WHISPER", target)
        end)
    end

    if JoinTemporaryChannel and GetChannelName then
        JoinTemporaryChannel(PROBE_CHAN)
        local id = GetChannelName(PROBE_CHAN)
        if id and id > 0 then
            run.joinedChannel = true
            addProbe("raw CHANNEL", function(msg)
                SendAddon(RAW_PREFIX, msg, "CHANNEL", id)
            end)
        end
    end

    if IsInRaid and IsInRaid() then
        addProbe("raw RAID", function(msg)
            SendAddon(RAW_PREFIX, msg, "RAID")
        end)
    elseif IsInGroup and IsInGroup() then
        addProbe("raw PARTY", function(msg)
            SendAddon(RAW_PREFIX, msg, "PARTY")
        end)
    end

    Ace:Print(("|cffFF8000CommTest|r — sent %d probe(s), listening %ds…")
        :format(#run.probes, LISTEN_SECONDS))

    if not timerFrame then timerFrame = CreateFrame("Frame") end
    run.elapsed = 0
    timerFrame:SetScript("OnUpdate", function(f, delta)
        if not run then f:SetScript("OnUpdate", nil); return end
        run.elapsed = run.elapsed + delta
        if run.elapsed >= LISTEN_SECONDS then
            f:SetScript("OnUpdate", nil)
            finish()
        end
    end)
end
