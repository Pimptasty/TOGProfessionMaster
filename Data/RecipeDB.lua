local _, addon = ...

local lib = LibStub and LibStub("LibProfessionDB-1.0", true)
if not lib then
    return
end

addon.recipeDB = addon.recipeDB or {}
for _, profId in ipairs(lib:GetProfessions()) do
    addon.recipeDB[profId] = lib:GetRecipes(profId)
end
addon.recipeDBFromLib = true
