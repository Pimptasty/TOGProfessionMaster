local _, addon = ...
addon.Locales = addon.Locales or {}

function addon.NewLocale(code, isDefault)
    addon.Locales[code] = addon.Locales[code] or {}
    local store = addon.Locales[code]

    local AceL = LibStub("AceLocale-3.0"):NewLocale("TOGProfessionMaster", code, isDefault)

    return setmetatable({}, {
        __newindex = function(_, k, v)
            store[k] = v
            if AceL then AceL[k] = v end
        end,
    })
end
