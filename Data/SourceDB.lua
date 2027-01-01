local _, addon = ...

local lib = LibStub and LibStub("LibProfessionDB-1.0", true)

addon.sourceDB = addon.sourceDB or {}

if not (lib and lib.GetRecipeSources) then
    return
end

addon.sourceDBFromLib = true

local profCache = setmetatable({}, {
    __index = function(t, profId)
        local recipes = addon.recipeDB and addon.recipeDB[profId]
        local none = {}
        local view = setmetatable({}, {
            __index = function(inner, recipeId)
                if none[recipeId] then return nil end
                local sources = lib:GetRecipeSources(recipeId)
                if sources then rawset(inner, recipeId, sources) else none[recipeId] = true end
                return sources
            end,
        })
        if recipes then
            local scoped = setmetatable({}, {
                __index = function(_, recipeId)
                    if recipes[recipeId] == nil then return nil end
                    return view[recipeId]
                end,
            })
            rawset(t, profId, scoped)
            return scoped
        end
        rawset(t, profId, view)
        return view
    end,
})

setmetatable(addon.sourceDB, { __index = profCache })

function addon:GetRecipeSourceDetail(recipeId)
    if not recipeId then return nil end
    return lib:GetRecipeSources(recipeId)
end
