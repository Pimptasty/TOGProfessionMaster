local _, addon = ...

local VANILLA_COOLDOWNS = {
    [18560] = "Mooncloth",
}

local TBC_COOLDOWNS = {
    [47280] = "Brilliant Glass",
    [28027] = "Prismatic Sphere",
    [31373] = "Spellcloth",
    [36686] = "Shadowcloth",
    [28028] = "Void Sphere",
    [26751] = "Primal Mooncloth",
}

local WRATH_COOLDOWNS = {
    [56002] = "Ebonweave",
    [56005] = "Glacial Bag",
    [62242] = "Icy Prism",
    [61288] = "Minor Inscription Research",
    [56001] = "Moonshroud",
    [60893] = "Northrend Alchemy Research",
    [61177] = "Northrend Inscription Research",
    [56003] = "Spellweave",
    [55208] = "Titansteel Bar",
}

local CATA_COOLDOWNS = {
    [75146] = "Dream of Azshara",
    [75142] = "Dream of Deepholm",
    [75144] = "Dream of Hyjal",
    [75145] = "Dream of Ragnaros",
    [75141] = "Dream of Skywall",
    [73478] = "Fire Prism",
    [86654] = "Forged Documents",
    [89244] = "Forged Documents",
}

local MOP_COOLDOWNS = {
    [139170] = "Balanced Trillium Ingot",
    [125557] = "Imperial Silk",
    [139176] = "Jard's Peculiar Energy Source",
    [140040] = "Magnificence of Leather",
    [140041] = "Magnificence of Scales",
    [138646] = "Lightning Steel Ingot",
    [112996] = "Scroll of Wisdom",
    [116499] = "Sha Crystal",
}

local VANILLA_TRANSMUTES = {
    [17187] = "Transmute: Arcanite",
    [17559] = "Transmute: Air to Fire",
    [17560] = "Transmute: Fire to Earth",
    [17561] = "Transmute: Earth to Water",
    [17562] = "Transmute: Water to Air",
    [11479] = "Transmute: Iron to Gold",
    [11480] = "Transmute: Mithril to Truesilver",
    [17563] = "Transmute: Undeath to Water",
    [17564] = "Transmute: Water to Undeath",
    [17566] = "Transmute: Earth to Life",
    [17565] = "Transmute: Life to Earth",
}

local TBC_TRANSMUTES = {
    [28566] = "Transmute: Primal Air to Fire",
    [28576] = "Transmute: Primal Earth to Life",
    [28567] = "Transmute: Primal Earth to Water",
    [28568] = "Transmute: Primal Fire to Earth",
    [28583] = "Transmute: Primal Fire to Mana",
    [32765] = "Transmute: Earthstorm Diamond",
    [28584] = "Transmute: Primal Life to Earth",
    [28582] = "Transmute: Primal Mana to Fire",
    [28580] = "Transmute: Primal Shadow to Water",
    [32766] = "Transmute: Skyfire Diamond",
    [28569] = "Transmute: Primal Water to Air",
    [28581] = "Transmute: Primal Water to Shadow",
}

local WRATH_TRANSMUTES = {
    [53777] = "Transmute: Eternal Air to Earth",
    [53776] = "Transmute: Eternal Air to Water",
    [66659] = "Transmute: Cardinal Ruby",
    [53781] = "Transmute: Eternal Earth to Air",
    [53782] = "Transmute: Eternal Earth to Shadow",
    [53784] = "Transmute: Eternal Water to Fire",
    [53783] = "Transmute: Eternal Water to Air",
    [53774] = "Transmute: Eternal Fire to Water",
    [53775] = "Transmute: Eternal Fire to Life",
    [66662] = "Transmute: Dreadstone",
    [66658] = "Transmute: Ametrine",
    [66664] = "Transmute: Eye of Zul",
    [66660] = "Transmute: King's Amber",
    [53780] = "Transmute: Eternal Shadow to Life",
    [53779] = "Transmute: Eternal Shadow to Earth",
    [53773] = "Transmute: Eternal Life to Fire",
    [53771] = "Transmute: Eternal Life to Shadow",
    [66663] = "Transmute: Majestic Zircon",
}

local CATA_TRANSMUTES = {
    [78866] = "Transmute: Living Elements",
    [80243] = "Transmute: Truegold",
}

local MOP_TRANSMUTES = {
    [114780] = "Transmute: Living Steel",
}

local FEATURED_REAGENT = {
    [55208] = 41163,
    [62242] = 43102,
    [56005] = 41594,
}

local ITEM_REAGENTS = {
    [15846] = { id = 8150, qty = 1 },
}

local REAGENT_FALLBACK = {
    [18560] = { id = 14256, qty = 2  },
    [28027] = { id = 22449, qty = 4  },
    [28028] = { id = 22450, qty = 2  },
    [56001] = { id = 41511, qty = 1  },
    [56002] = { id = 41511, qty = 1  },
    [56003] = { id = 41511, qty = 1  },
    [75141] = { id = 53643, qty = 8  },
    [75142] = { id = 53643, qty = 8  },
    [75144] = { id = 53643, qty = 8  },
    [75145] = { id = 53643, qty = 8  },
    [75146] = { id = 53643, qty = 8  },
    [125557] = { id = 82441,  qty = 8  },
    [138646] = { id = 72096,  qty = 10 },
}

local OUTPUT_OVERRIDES = {
    [15846] = "Refined Deeprock Salt",
}

local SPEC_BONUSES = {
    [28672] = {
        bonusType = "proc",
        spells = {
            [28566] = true, [28567] = true, [28568] = true, [28569] = true,
            [28576] = true, [28580] = true, [28581] = true, [28582] = true,
            [28583] = true, [28584] = true, [32765] = true, [32766] = true,
            [53771] = true, [53773] = true, [53774] = true, [53775] = true,
            [53776] = true, [53777] = true, [53779] = true, [53780] = true,
            [53781] = true, [53782] = true, [53783] = true, [53784] = true,
            [66658] = true, [66659] = true, [66660] = true, [66662] = true,
            [66663] = true, [66664] = true,
        },
        affectsAllTransmutes = true,
    },

    [26798] = { bonusType = "guaranteed", spells = { [26751] = true } },
    [26801] = { bonusType = "guaranteed", spells = { [36686] = true } },
    [26797] = { bonusType = "guaranteed", spells = { [31373] = true } },
}

local ICON_OVERRIDES = {
    [18560] = 14342,
    [15846] = 15846,
    [26751] = 21845,
    [31373] = 24271,
    [36686] = 24272,
}

local COOLDOWN_GROUPS = {
    {
        groupKey = "bs_ingot",
        label    = "BS Ingot",
        spells   = { [138646] = "Balanced Trillium Ingot", [139170] = "Lightning Steel Ingot" },
    },
    {
        groupKey = "dreamcloth",
        label    = "Dreamcloth",
        spells   = { [75141] = "Dream of Azshara", [75142] = "Dream of Deepholm",
                     [75144] = "Dream of Hyjal",   [75145] = "Dream of Ragnaros",
                     [75146] = "Dream of Skywall" },
    },
    {
        groupKey = "inscription_research",
        label    = "Inscription Research",
        spells   = { [61288] = "Minor Inscription Research", [61177] = "Northrend Inscription Research" },
    },
    {
        groupKey = "jc_daily",
        label    = "JC Daily Cut",
        spells   = { [131593] = "River's Heart",   [131686] = "Primordial Ruby",
                     [131695] = "Sun's Radiance",  [131690] = "Vermilion Onyx",
                     [131691] = "Imperial Amethyst",[131688] = "Wild Jade",
                     [140050] = "Serpent's Heart" },
    },
    {
        groupKey = "magnificence",
        label    = "Magnificence",
        spells   = { [140040] = "Magnificence of Leather", [140041] = "Magnificence of Scales" },
    },
}

local PROFESSION_OF = {
    [140040] = 165, [140041] = 165,
    [15846] = 165,
    [18560] = 197,
    [26751] = 197,
    [31373] = 197,
    [36686] = 197,
    [56001] = 197,
    [56002] = 197,
    [56003] = 197,
    [56005] = 197,
    [75141] = 197, [75142] = 197, [75144] = 197, [75145] = 197, [75146] = 197,
    [125557] = 197,
    [28027] = 333,
    [28028] = 333,
    [116499] = 333,
    [47280] = 755,
    [62242] = 755,
    [73478] = 755,
    [131593] = 755, [131686] = 755, [131695] = 755, [131690] = 755,
    [131691] = 755, [131688] = 755, [140050] = 755,
    [61288] = 773,
    [61177] = 773,
    [86654] = 773, [89244] = 773,
    [112996] = 773,
    [55208] = 164,
    [139170] = 164,
    [138646] = 164,
    [139176] = 202,
    [60893] = 171,
}

local _cache = nil

local function Build()
    local a = addon
    local cooldowns, transmutes = {}, {}

    if a.isVanilla or a.isTBC or a.isWrath or a.isCata or a.isMoP then
        for id, name in pairs(VANILLA_COOLDOWNS)   do cooldowns[id]  = name end
        for id, name in pairs(VANILLA_TRANSMUTES)  do transmutes[id] = name end
    end
    if a.isTBC or a.isWrath or a.isCata or a.isMoP then
        for id, name in pairs(TBC_COOLDOWNS)       do cooldowns[id]  = name end
        for id, name in pairs(TBC_TRANSMUTES)      do transmutes[id] = name end
    end
    if a.isWrath or a.isCata or a.isMoP then
        for id, name in pairs(WRATH_COOLDOWNS)     do cooldowns[id]  = name end
        for id, name in pairs(WRATH_TRANSMUTES)    do transmutes[id] = name end
    end
    if a.isCata or a.isMoP then
        for id, name in pairs(CATA_COOLDOWNS)      do cooldowns[id]  = name end
        for id, name in pairs(CATA_TRANSMUTES)     do transmutes[id] = name end
    end
    if a.isMoP then
        for id, name in pairs(MOP_COOLDOWNS)       do cooldowns[id]  = name end
        for id, name in pairs(MOP_TRANSMUTES)      do transmutes[id] = name end
    end

    local groupBySpell = {}
    for _, group in ipairs(COOLDOWN_GROUPS) do
        for spellId in pairs(group.spells) do
            groupBySpell[spellId] = group
        end
    end

    local professionOf = {}
    for id in pairs(transmutes) do professionOf[id] = 171 end
    for id, profId in pairs(PROFESSION_OF) do professionOf[id] = profId end

    local reagents, multiReagents = {}, {}

    local function reagentsFor(spellId)
        local profId = professionOf[spellId]
        if not profId then return nil end
        local profMeta = a.recipeDB and a.recipeDB[profId]
        local meta     = profMeta and profMeta[spellId]
        local list     = meta and meta.reagents
        if type(list) ~= "table" or next(list) == nil then return nil end
        return list
    end

    for _, set in ipairs({ cooldowns, transmutes }) do
        for spellId in pairs(set) do
            local list = reagentsFor(spellId)
            if list then
                local only, n = nil, 0
                for itemId, qty in pairs(list) do
                    n = n + 1
                    only = { id = itemId, qty = qty }
                end
                local featured = FEATURED_REAGENT[spellId]
                if n == 1 then
                    reagents[spellId] = only
                elseif featured and list[featured] then
                    reagents[spellId] = { id = featured, qty = list[featured] }
                else
                    local rows = {}
                    for itemId, qty in pairs(list) do
                        rows[#rows + 1] = { id = itemId, qty = qty }
                    end
                    table.sort(rows, function(x, y) return x.id < y.id end)
                    multiReagents[spellId] = rows
                end
            elseif REAGENT_FALLBACK[spellId] then
                reagents[spellId] = REAGENT_FALLBACK[spellId]
            end
        end
    end

    for itemId, rg in pairs(ITEM_REAGENTS) do reagents[itemId] = rg end

    return {
        cooldowns      = cooldowns,
        transmutes     = transmutes,
        professionOf   = professionOf,
        reagents       = reagents,
        multiReagents  = multiReagents,
        transReagents  = reagents,
        iconOverrides  = ICON_OVERRIDES,
        outputOverrides = OUTPUT_OVERRIDES,
        groups         = COOLDOWN_GROUPS,
        groupBySpell   = groupBySpell,
        specBonuses    = SPEC_BONUSES,
        saltShakerItem = 15846,
    }
end

function addon:GetCooldownData()
    if not _cache then _cache = Build() end
    return _cache
end

function addon:RefreshTransmuteCatalogueFromRecipes()
    local data = self:GetCooldownData()
    if not data or not data.transmutes then return 0 end
    local profMeta = self.recipeDB and self.recipeDB[171]
    if not profMeta then return 0 end

    local added = 0
    for _, meta in pairs(profMeta) do
        if type(meta.name) == "string" and meta.name:find("[Tt]ransmute") then
            local spellId = meta.teaches
            if spellId and not data.transmutes[spellId] then
                data.transmutes[spellId] = meta.name
                added = added + 1
            end
        end
    end
    return added
end
