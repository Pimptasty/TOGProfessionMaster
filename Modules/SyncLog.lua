local _, addon = ...

local LOG_CAP = 200

local SyncLog = {}
addon.SyncLog = SyncLog

function SyncLog:Record(event, peer, bytes, detail)
    local log = addon.guildDb.global.syncLog
    table.insert(log, {
        ts     = time(),
        event  = event or "?",
        peer   = peer  or "?",
        bytes  = bytes or 0,
        detail = detail,
    })
    while #log > LOG_CAP do
        table.remove(log, 1)
    end
    if addon.callbacks then addon.callbacks:Fire("SYNC_LOG_UPDATED") end
end

function SyncLog:GetEntries()
    local log = addon.guildDb.global.syncLog
    local out = {}
    for i = #log, 1, -1 do
        out[#out + 1] = log[i]
    end
    return out
end

function SyncLog:Clear()
    addon.guildDb.global.syncLog = {}
    if addon.callbacks then addon.callbacks:Fire("SYNC_LOG_UPDATED") end
end

addon.RegisterCallback(SyncLog, "SYNC_SENT", function(_, peer, bytes, detail)
    SyncLog:Record("send", peer, bytes, detail)
end)

addon.RegisterCallback(SyncLog, "SYNC_RECV", function(_, peer, bytes, detail)
    SyncLog:Record("recv", peer, bytes, detail)
end)

addon.RegisterCallback(SyncLog, "SYNC_REQ", function(_, peer)
    SyncLog:Record("request", peer, 0)
end)

addon.RegisterCallback(SyncLog, "SYNC_VER", function(_, peer)
    SyncLog:Record("version", peer, 0)
end)
