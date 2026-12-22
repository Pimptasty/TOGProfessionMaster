-- Ultimate Profession Master — English (enUS) locale
-- This is the authoritative locale and serves as the fallback for all other
-- locales. Add a new file under Locale/ for each additional language, using
-- the same keys. Missing keys fall back to the enUS string automatically via
-- AceLocale's silent-fill feature.
--
-- Uses addon.NewLocale (defined in Locale/_init.lua, which loads first) so
-- writes flow to BOTH AceLocale (auto-detect path) AND addon.Locales.enUS
-- (UI-language-override path).

local _, addon = ...
local L = addon.NewLocale("enUS", true)   -- true = default fallback for missing keys

-- ---------------------------------------------------------------------------
-- Main window
-- ---------------------------------------------------------------------------
L["WindowTitle"]        = "|c" .. (addon.BrandColor or "ffFF8000") .. "Ultimate Profession Master|r"
L["SyncLogTitle"]       = "Ultimate Profession Master \226\128\148 Sync Log"
L["SyncLogPause"]       = "Pause"
L["SyncLogResume"]      = "Resume"
L["SyncLogPausedNote"]  = "  |cffffcc00(paused \226\128\148 %d buffered)|r"

-- Tab labels
L["TabProfessions"]     = "Professions"
L["TabCooldowns"]       = "Cooldowns"
L["TabReagents"]        = "Reagents"
L["TabMissingRecipes"]  = "Missing Recipes"
L["TabGuild"]           = "Guild"
L["TabCrafting"]        = "Crafting"
L["TabProfitPlanner"]   = "Profit Planner"
L["ProfitSubtabLive"]   = "Live AH Profit"
L["ProfitSubtabHistory"] = "Historical Profit"
L["ProfitCraftTabHidden"]    = "Enable the Crafting tab (Settings) to open recipes there."
L["ProfitCraftNotKnownHere"] = "Your current character doesn't know that recipe — switch to a character that does."

-- ---------------------------------------------------------------------------
-- Crafting tab
-- ---------------------------------------------------------------------------
L["CraftOpenAProfession"] = "Open a profession to craft."
L["CraftBlizzardUI"]      = "WoW UI"
L["CraftHaveMaterials"]   = "Have Materials"
L["CraftCostLabel"]       = "Crafting Cost"
L["CraftCostDesc"]        = "Estimated material cost for one craft. A reagent a vendor sells is priced at the vendor price, even if someone has listed it on the Auction House; anything else is priced from the Auction House (Auctionator if installed, otherwise UPM's own AH scan). \"*\" means one or more reagents had no price yet, so the total is a lower bound. \"~\" means a price is stale (>14 days). When the crafted item also has an Auction House price, AH (its lowest buyout) and Profit (AH price minus crafting cost — green if you'd profit, red if you'd lose) are shown alongside."
L["CraftCostNone"]        = "—"
L["CraftAHPriceLabel"]    = "AH"
L["CraftProfitLabel"]     = "Profit"
L["CraftColCostHdr"]      = "Cost"
L["CraftColCostHdrDesc"]  = "Per-reagent cost: the price for the quantity this recipe needs (unit price × needed). Priced from the Auction House (Auctionator if enabled, else UPM's own scan) or vendor; \"—\" when no price is known yet."
L["CraftSearchDesc"]      = "Filter recipes by name or by what they do. Searches the enriched effect text too, so \"5 damage\", \"agility\", or \"mining\" all find matching recipes. Type a crafter's name to list every recipe that player can make."
L["CraftColRecipe"]       = "Recipe Name"
L["CraftColRecipeDesc"]   = "The recipes you can make in this profession. Colour shows skill-up difficulty (orange/yellow/green/grey)."
L["CraftColCount"]        = "Craft"
L["CraftColCountDesc"]    = "How many you can craft right now with the materials on hand."
L["CraftColSkill"]        = "Skill"
L["CraftSortHint"]        = "Click to sort. Click again to reverse, once more to return to categories."
L["CraftNoRecipes"]       = "No recipes match."
L["CraftSelectRecipe"]    = "Select a recipe to see its reagents."
L["CraftReagents"]        = "Reagents"
L["CraftQuantity"]        = "Qty"
L["CraftMax"]             = "Max"
L["CraftMaxButton"]       = "Craft Max"
L["CraftMaxButtonDesc"]   = "Queue the most of this recipe you can make right now and start crafting it immediately — like Skillet's \"Create All\". Do it across several recipes to stack them all up in a few clicks."
L["CraftCraftAll"]        = "Craft All"
L["CraftCraftAllContinue"] = "Continue (%d left)"
L["SettingsListScrollRows"]     = "List scroll speed"
L["SettingsListScrollRowsDesc"] = "How many rows one turn of the mouse wheel moves in every list in the window: Crafting, Professions, Missing Recipes and the rest."
L["CraftCraftAllDesc"]    = "Work down the whole queue. The game requires a click to start each new recipe, so when a batch finishes this button turns into Continue: click it to craft the next recipe, until the queue is done. (Enchanting still pauses for you to click each target item.)"
L["CraftAllNextNeedsClick"] = "Batch finished. Click Continue to craft the next recipe in the queue."
L["CraftMissingMaterials"] = "Missing Materials"
L["CraftRequires"]        = "Requires"
L["CraftBankReagentDesc"] = "A guild-bank character has this reagent. Click to request it."
L["CraftAHReagentDesc"]   = "The Auction House has this reagent (from your last scan). Click to search for it."
L["CraftReagentsDesc"]    = "Materials required to craft the selected recipe. The number is how many you have vs. how many you need; red means you're short."
L["CraftMissingMaterialsDesc"] = "Appears when you don't have enough of at least one reagent to craft this recipe. The number in front of each reagent (e.g. \"12x\") is how many the recipe needs; the count after it is your inventory — bags / bank — where bags is live and bank is the snapshot from your last visit to your personal bank. Red means bags + bank together are still short of what's needed."
L["CraftQueueHeaderTitle"] = "Queue"
L["CraftQueueHeaderDesc"]  = "Recipes you've queued to craft, in priority order. Drag rows to reorder; Craft Next makes the top one you can craft right now."
L["CraftHaveMaterialsDesc"] = "Show only recipes you can make right now with the materials on hand."
L["CraftButton"]          = "Craft"
L["CraftEnchantButton"]   = "Enchant"
L["CraftNoProfessions"]   = "You don't have any professions."
L["CraftProfessionDesc"]  = "Choose one of your professions. Selecting it opens that profession so you can craft."
L["CraftOpenToView"]      = "Open %s to view and craft its recipes."
L["CraftOpenButton"]      = "Open %s"
L["CraftCantOpenInCombat"] = "Can't open a profession while in combat."
L["CraftOpenBlocked"]     = "The game blocked opening %s this time. Pick it from the menu above, or open it from your spellbook."
L["CraftUnsupportedClient"] = "Crafting from this tab isn't available on this version of the game yet. Open your profession from the spellbook."
L["CraftEnchantViaBlizzard"] = "Enchants are applied from Blizzard's Craft window (the game blocks addons from doing it for you) — opened it; pick the enchant and click Create there."
L["CraftQueueTitle"]      = "Queue (%d)"
L["CraftQueueButton"]     = "Queue"
L["CraftCraftNext"]       = "Craft Next"
L["CraftClearAll"]        = "Clear All"
L["CraftMaxDesc"]         = "Set quantity to the most you can make with materials on hand."
L["CraftIncrease"]        = "Increase quantity"
L["CraftDecrease"]        = "Decrease quantity"
L["CraftButtonDesc"]      = "Craft the selected recipe now."
L["CraftQueueDesc"]       = "Add the selected recipe to the queue."

-- ---------------------------------------------------------------------------
-- Browser tab
-- ---------------------------------------------------------------------------
L["SearchPlaceholder"]  = "Search recipes\226\128\166"
L["ViewGuild"]          = "Guild"
L["ViewMine"]           = "My Characters"
L["AllProfessions"]     = "All Professions"
L["PanelProfessions"]   = "Professions"
L["PanelCharacters"]    = "Characters"
L["SelectProfession"]   = "Select a profession"
L["NoDataYet"]          = "|cffaaaaaa(no data yet)|r"
L["DetailKnownBy"]      = "Known By"
L["SelectProfHint"]     = "|cffaaaaaa\226\134\144 Select a profession to see who knows it.|r"
L["NoProfMembers"]      = "|cffaaaaaa(no guild members with this profession)|r"
L["BackToCharacters"]   = "|cff00aaff\226\134\144 Back to characters|r"
L["NoMatchingRecipes"]  = "|cffaaaaaa(no matching recipes)|r"
L["AddToShoppingList"]  = "+"
L["You"]                = "You"
L["BrowserShowAllRecipes"]     = "Show all recipes"
L["BrowserShowAllRecipesDesc"] = "Include every recipe in the shipped database, even ones nobody in the guild knows. Recipes nobody knows render greyed out so officers can spot which skills the guild still needs to cover. Pairs with the 'Show Missing' entry in the View dropdown for a focused gap view."
L["ViewMissing"]               = "Show Missing"
L["ViewMissingRequiresShowAll"] = "Requires 'Show all recipes' to be enabled."

-- Skill-tier filter (Browser toolbar)
L["BrowserSkillTier"]      = "Skill tier"
L["BrowserSkillTierTip"]   = "Skill Tier Filter"
L["BrowserSkillTierDesc"]  = "Show only recipes in the ticked skill tiers. Untick lower tiers to hide their recipes from the list. Tick multiple tiers; the menu stays open. Use Select All / Clear All at the bottom. Recipes with no known skill level always stay visible."
L["FilterSelectAll"]       = "Select All"
L["FilterClearAll"]        = "Clear All"
-- Trainer-rank names for the skill-tier bands (numeric range appended in code).
L["TierApprentice"]        = "Apprentice"
L["TierJourneyman"]        = "Journeyman"
L["TierExpert"]            = "Expert"
L["TierArtisan"]           = "Artisan"
L["TierMaster"]            = "Master"
L["TierGrandMaster"]       = "Grand Master"
L["TierIllustrious"]       = "Illustrious"
L["TierZenMaster"]         = "Zen Master"

-- Guild tab
L["GuildTabChars"]          = "%d characters tracked"
L["GuildColProfession"]     = "Profession"
L["GuildColProfessionDesc"] = "Each profession and how many guild characters have it. Expand a profession to see every specialization (shown even at zero), then expand a specialization to list its characters."
L["GuildColCount"]          = "Characters"
L["GuildColCountDesc"]      = "Number of guild characters with the profession (or specialization). Counted from synced skills plus everyone known to craft its recipes."
L["GuildUnspecialized"]     = "Unspecialized"
L["GuildTabEmpty"]          = "No profession data yet. It fills in as guildmates running the addon sync their skills."
L["GuildSearchPlaceholder"] = "Search\226\128\166"
L["GuildSearchTip"]         = "Searches everything on the page: profession names, specializations and character names. A matching profession or specialization keeps everyone in it; otherwise only characters whose name matches are kept. Typing the name of any alt on the same account also finds that player's characters, even when the alt's name is not shown. Matches open automatically."
L["GuildMemberClickTip"]    = "Show their recipes"
L["GuildMemberClickDesc"]   = "Click to open the Professions tab with this character's recipes in this profession."
L["GuildMinSkill"]          = "Min skill"
L["GuildMaxSkill"]          = "Max skill"
L["GuildSkillTip"]          = "Show only characters whose crafting skill in each profession is within this range. Type a skill or use - and +; the full range (1 to %d) shows everyone. Characters with no recorded skill above 0 in a profession are hidden from it while the range is narrowed."
L["GuildNoMatches"]         = "No characters match the filter."
-- Guild tab help ("i" tooltip)
L["GuildHelpTitle"]         = "Guild Professions"
L["GuildHelpIntro"]         = "A headcount of the guild's crafting capacity: how many characters have each profession, broken down by specialization."
L["GuildHelpExpand"]        = "Click a profession to expand its specializations, then click a specialization to list the characters in it (online first, offline greyed). Professions without specializations expand straight to the character list."
L["GuildHelpFilter"]        = "Use the strip at the top to narrow the list: the search box matches profession, specialization and character names (an alt's name finds its main), and Min skill / Max skill keep only characters whose crafting skill in each profession is in that range. The counts then show only what matches."
L["GuildHelpSpecs"]         = "Every specialization is listed even at zero, so you can spot coverage gaps at a glance. A character's spec comes from their learned specialization, or is inferred from the spec-only recipes they are known to craft."
L["GuildHelpCoverage"]      = "Counts include everyone the addon knows: synced profession skills plus every character seen crafting the profession's recipes \226\128\148 not only players running the addon."

-- Recipe detail popup
L["PopupCrafters"]       = "Known by"
L["PopupOnList"]         = "On shopping list"
L["PopupNotOnList"]      = "Not on shopping list"

-- ---------------------------------------------------------------------------
-- Cooldowns tab
-- ---------------------------------------------------------------------------
L["ReadyOnly"]              = "Ready Only"
L["ShowAll"]                = "All"
L["ReadyOnlyTooltip"]       = "Toggle: show only cooldowns that are Ready, or show every cooldown."
L["FilterColProfession"]    = "Profession"
L["FilterColCooldown"]      = "Cooldown"
L["FilterColView"]          = "View"
L["FilterProfessionDesc"]   = "Filter the cooldown list to a single profession (Alchemy, Tailoring, etc.)."
L["FilterCooldownDesc"]     = "Within the selected profession, filter to a single shared-timer cooldown (e.g. Transmute, Mooncloth)."
L["FilterViewDesc"]         = "Switch between every guild member's cooldowns and just your own characters."
L["AllCooldowns"]           = "All Cooldowns"
-- Cooldown filter entry labels (one per shared-timer entry in
-- COOLDOWN_BY_PROFESSION). Display names shown in the cooldown dropdown.
L["FilterTransmute"]            = "Transmute"
L["FilterAlchResearch"]         = "Alchemy Research"
L["FilterMooncloth"]            = "Mooncloth"
L["FilterSpecialtyCloth"]       = "Specialty Cloth"
L["FilterGlacialBag"]           = "Glacial Bag"
L["FilterDreamcloth"]           = "Dreamcloth"
L["FilterImperialSilk"]         = "Imperial Silk"
L["FilterSaltShaker"]           = "Salt Shaker"
L["FilterMagicSphere"]          = "Magic Sphere"
L["FilterShaCrystal"]           = "Sha Crystal"
L["FilterBrilliantGlass"]       = "Brilliant Glass"
L["FilterIcyPrism"]             = "Icy Prism"
L["FilterFirePrism"]            = "Fire Prism"
L["FilterJcDaily"]              = "JC Daily Cut"
L["FilterInscriptionResearch"]  = "Inscription Research"
L["FilterForgedDocuments"]      = "Forged Documents"
L["FilterScrollOfWisdom"]       = "Scroll of Wisdom"
L["FilterTitansteelBar"]        = "Titansteel Bar"
L["FilterBsIngot"]              = "Smelting"
L["FilterMagnificence"]         = "Magnificence"
L["FilterJards"]                = "Jard's Energy"
L["ColCharacter"]           = "Character"
L["ColCooldown"]            = "Cooldown"
L["ColReagent"]             = "Reagent"
L["ColTimeLeft"]            = "Time Left"
L["NoCooldownData"]         = "|cffaaaaaa(no cooldown data yet \226\128\148 open a trade skill window)|r"
L["Ready"]                  = "|cff00ff00Ready|r"
L["Transmute"]              = "Transmute"
L["MailBtn"]                = "Mail"
L["MailBtnTooltip"]         = "Send Supply Mail"
L["MailBtnTooltipDesc"]     = "Open a mailbox, then click to attach reagents and compose a supply mail to this player. Click again to send it."
L["BankBtn"]                = "[Bank]"
L["CloseBtn"]               = "Close"

-- Profession-spec bonus-output indicator (small icon left of crafter name).
-- The header line on the indicator's tooltip is the spec's name, pulled
-- automatically from GetSpellInfo and localized by the WoW client.
L["SpecBonusGuaranteedDouble"]  = "Guaranteed 2x output"
L["SpecBonusProcChance"]        = "Chance to proc extra output"

-- ---------------------------------------------------------------------------
-- Shopping list tab
-- ---------------------------------------------------------------------------
L["SectionShoppingList"]    = "Shopping List"
L["SectionMissingReagents"] = "Missing Reagents"
L["SectionReagentWatch"]    = "Reagent Watch"
L["ShoppingListEmpty"]      = "|cffaaaaaa(empty \226\128\148 click a recipe row in the Professions tab to add items to your shopping list)|r"
L["MissingReagentsEmpty"]   = "|cffaaaaaa(shopping list is empty or all reagents are in bags)|r"
L["ReagentWatchEmpty"]      = "|cffaaaaaa(no items being watched \226\128\148 enter an item ID or link above)|r"
L["ReagentWatchModuleMissing"] = "|cffaaaaaa(ReagentWatch module not loaded)|r"
L["WatchInputLabel"]        = "Item ID or link"
L["WatchBtn"]               = "Watch"
L["WatchedItemsHeading"]    = "Watched Items"
L["ColHave"]                = "Have"
L["ColNeed"]                = "Need"
L["ColShort"]               = "Short"
L["ColItem"]                = "Item"

-- ---------------------------------------------------------------------------
-- Missing Recipes tab
-- ---------------------------------------------------------------------------
L["MissingCharacterLabel"]      = "|c" .. (addon.BrandColor or "ffFF8000") .. "Character|r"
L["MissingProfessionLabel"]     = "|c" .. (addon.BrandColor or "ffFF8000") .. "Profession|r"
L["MissingSearchLabel"]         = "|c" .. (addon.BrandColor or "ffFF8000") .. "Search recipes\226\128\166|r"
L["MissingIncludeTrainer"]      = "Include trainer-only"
L["MissingIncludeTrainerDesc"]  = "Include recipes that can only be learned from a trainer (no AH scroll)."
L["MissingCanLearnOnly"]        = "Can learn now"
L["MissingCanLearnOnlyDesc"]    = "Hide recipes the selected character isn't skilled enough to train yet. Strict — requires current skill rank to meet the recipe's required skill. Recipes with unknown skill requirement stay visible."
L["MissingNoCharacters"]        = "|cffaaaaaa(no characters with profession data yet \226\128\148 open a trade skill window)|r"
L["MissingNoProfessions"]       = "|cffaaaaaa(this character has no professions tracked yet \226\128\148 open a trade skill window)|r"
L["MissingSubtabPersonal"]      = "My Character"
L["MissingSubtabGuild"]         = "Guild"
L["MissingAllProfessions"]      = "All Professions"
L["MissingGuildNoData"]         = "|cffaaaaaa(no guild recipe data yet \226\128\148 it fills in as guildmates running the addon sync their recipes)|r"
L["MissingNoneFound"]           = "|cff00ff00All known recipes for this profession have been learned.|r"
L["MissingGuildNoneFound"]      = "|cff00ff00The guild collectively knows every recipe for this profession.|r"
L["MissingPickProfession"]      = "|cffaaaaaa\226\134\144 Pick a profession to see what's missing.|r"
L["MissingNoData"]              = "|cffff8888(no recipe data available for this profession)|r"
L["MissingColIcon"]             = ""
L["MissingColRecipe"]           = "Recipe"
L["MissingColSkill"]            = "Skill"
L["MissingColSource"]           = "Sources"
L["MissingAddToWatch"]          = "+"
L["MissingAddToWatchTooltip"]   = "Watch this recipe scroll"
L["MissingAddToWatchDesc"]      = "Add the recipe scroll to your Reagent Watch list so you'll see it the moment it lands in your bags."
L["MissingRemoveFromWatch"]     = "\226\156\147"
L["MissingRemoveFromWatchTooltip"] = "Already on Reagent Watch \226\128\148 click to stop watching"
-- Format intentionally "%d %s" so the inflected adjective travels with the
-- singular/plural noun phrase (German adjective endings differ; English doesn't).
L["MissingCountFormat"]         = "%d %s"
L["MissingCountSingular"]       = "Missing Recipe"
L["MissingCountPlural"]         = "Missing Recipes"
L["MissingCountAllSingular"]    = "Recipe"
L["MissingCountAllPlural"]      = "Recipes"
L["MissingShowAll"]             = "Show All"
L["MissingShowAllDesc"]         = "Show every recipe for this profession (known and missing), not just the ones you're missing. Recipes you already know are marked with a check."
L["MissingTruncatedHint"]       = "(showing first %d \226\128\148 type in the search box to narrow the list)"
L["MissingCharTooltipTitle"]    = "Character Filter"
L["MissingCharTooltipDesc"]     = "Pick which of your characters to view missing recipes for. Defaults to the currently logged-in character."
L["MissingProfTooltipTitle"]    = "Profession Filter"
L["MissingProfTooltipDesc"]     = "Choose a profession to see scrolls this character hasn't learned yet."
L["MissingSearchTooltipTitle"]  = "Search Recipes"
L["MissingSearchTooltipDesc"]   = "Type to filter the missing-recipe list by name."
L["MissingHdrCountTitle"]       = "Missing Recipes"
L["MissingHdrCountDesc"]        = "Recipes the selected character hasn't learned yet but are obtainable in this version of the game. The number reflects the current filter (profession, search, trainer toggle)."
L["MissingHdrSkillTitle"]       = "Skill Level"
L["MissingHdrSkillDesc"]        = "The four difficulty breakpoints for this recipe, in tier colours: orange (first castable / learn level) \226\134\146 yellow \226\134\146 green \226\134\146 grey (trivial, no skill-up)."
L["MissingHdrSourceTitle"]      = "Sources"
L["MissingHdrSourceDesc"]       = "How to obtain this recipe \226\128\148 trainer, drop, vendor, quest, or crafted. Hover the source text on a row for the specific NPC / mob / step."
L["MissingRowTooltipShift"]     = "Shift-click to link in chat."
L["MissingColAH"]               = "On AH"
L["MissingHdrAHDesc"]           = "The cheapest buyout for this recipe scroll the last time ItemDB scanned the Auction House. Blank when that scan did not see one listed. Run a scan from the ItemDB Scan button on the Auction House window to refresh it."
L["MissingAHSeenFormat"]        = "On the Auction House at your last scan (%s): %s, %d listing(s)."
L["MissingAHAgoFormat"]         = "%s ago"
L["MissingAHJustNow"]           = "just now"
L["MissingVendorOnly"]          = "Vendor only"
L["MissingVendorOnlyDesc"]      = "Show only recipe scrolls you can buy from a vendor your faction can use. A scroll that needs reputation shows once your standing is high enough (needs an up-to-date ItemDB)."
L["CurrentRelease"]             = "Current release"
L["AllUnreleased"]              = "|cffaaaaaaThe recipes here are not out yet. Untick Current release to see them.|r"
L["CurrentReleaseDesc"]         = "Hide recipes that are not out yet in the current release of the game: their materials, the item they make, or the scroll that teaches them cannot be obtained. A recipe somebody already knows always shows."
L["MissingSrcVendor"]           = "Vendor"
L["MissingSrcDrop"]             = "Drop"
L["MissingSrcQuest"]            = "Quest"
L["MissingSrcCrafted"]          = "Crafted"
L["MissingSrcFishing"]          = "Fishing"
L["MissingSrcContainer"]        = "Container"
L["MissingSrcTrainer"]          = "Trainer"
L["MissingSrcOther"]            = "Other"
L["MissingSrcUnknown"]          = "Unknown"

-- Recipe-detail tooltip block (ItemLink.AppendRecipeDetails). Headings only —
-- the source labels themselves are the MissingSrc* strings above, shared so a
-- translator writes "Trainer" once.
L["TooltipDifficulty"]          = "Difficulty"
L["TooltipSources"]             = "Sources"
-- Marks a value ProfessionDB borrowed from another game version (WoW Forever
-- shows Vanilla's trainer skill and sources until its own are known):
-- "Requires Tailoring (85, unconfirmed)", "Sources (unconfirmed)".
L["Unconfirmed"]                = "unconfirmed"
-- Tooltip line on a recipe row marked "(unconfirmed)" because the only list that
-- says it was never in the game is another version's (WoW Forever borrows
-- Vanilla's), so it is shown, but it may not be obtainable here.
L["UnconfirmedRecipe"]          = "Unconfirmed: this recipe may not exist in this version of the game."
-- Trailing colon is deliberate: RecipeMaster puts one on this heading and not on
-- the other two, and the block is meant to read the same whichever addon drew it.
L["TooltipUnlearned"]           = "Unlearned:"
L["TooltipSkill"]               = "Skill %d"
--- What a vendor PAYS YOU for the recipe scroll — GetItemInfo's `sellPrice`.
--- Worded to match TradeSkillMaster's line exactly, because this exists to give
--- players without TSM the same number in the same words. NOT the cost to buy
--- it, which is roughly 4x larger and answered by Modules/Price.lua tier 2c.
L["TooltipVendorPrice"]         = "Vendor Sell Price"

--- The vendor block on EVERY item tooltip, not just recipes.
---
--- TWO INDEPENDENT HEADINGS, not one heading with two sub-rows. Each is a fact
--- in its own right and either can be absent — a drop has a sell price and no
--- buy price, a vendor-only item may have both — so they read as siblings of
--- Difficulty and Sources rather than as a nested pair:
---
---     Vendor Buy Price
---       1g 20s
---     Vendor Sell Price
---       40s
---
--- `TooltipVendorPrice` above is REUSED as the sell heading rather than
--- duplicated. It is already worded to match TradeSkillMaster's line verbatim,
--- which is the whole point of that string, and having two translations of
--- "Vendor Sell Price" would be the same fact maintained twice.
L["TooltipVendorBuyPrice"]      = "Vendor Buy Price"

-- `SettingsTooltipMaxWidth` / `…Desc` were added here for a width slider that
-- was removed the same evening: the cap is not a preference, it is the width WoW
-- itself gave the tooltip, measured per item. Both strings are deleted rather
-- than left in place — an unused locale string is work for every translator and
-- a false signal to the next reader that a setting exists. Audit finding 12.

-- Settings: global item tooltip lines
L["SettingsTooltipHeader"]          = "Item tooltip"
L["SettingsTooltipShowCrafters"]    = "Show guild crafters on item tooltips"
L["SettingsTooltipShowCraftersDesc"]= "Append a [UPM] line listing every guildmate who can craft the item you're hovering. Online crafters in white, offline in grey. Bind-on-Pickup items are skipped (can't be traded anyway)."
L["SettingsTooltipMaxCrafters"]     = "Most crafter names on a tooltip"
L["SettingsTooltipMaxCraftersDesc"] = "How many guild crafters the item tooltip lists before it stops with \"and more!\". Online crafters are listed first. Drag the slider or type a number from 5 to 25."
L["TooltipCraftersAndMore"]         = "and more!"
L["SettingsTooltipShowIds"]         = "Show item ID / spell ID on item tooltips"
L["SettingsTooltipShowIdsDesc"]     = "Append a [UPM] line with the item ID and (if known) the recipe spell ID. Mostly useful for troubleshooting wrong icons or missing recipes — paste the IDs into Wowhead to verify what the addon is matching against."
L["SettingsTooltipRecipeDetails"]       = "Recipe details on tooltips"
L["SettingsTooltipRecipeDetailsDesc"]   = "Add a block showing the recipe's skill-up difficulty (orange / yellow / green / grey) and where it comes from (trainer, drop, vendor, quest, container) — on recipe scrolls and on the items they make, anywhere in the game.\n\nThis addon's own windows always show it (RecipeMaster cannot see a tooltip we build ourselves), except on Never."
L["SettingsTooltipRecipeDetailsAuto"]   = "Automatic — skip it when RecipeMaster is loaded"
L["SettingsTooltipRecipeDetailsAlways"] = "Always — even alongside RecipeMaster"
L["SettingsTooltipRecipeDetailsNever"]  = "Never"
-- One toggle per line the tooltip can carry, so a player can keep the parts they
-- read and drop the rest. The recipe-details select above still decides WHETHER
-- the recipe block may appear (RecipeMaster coexistence); these pick its parts.
L["SettingsTooltipDifficulty"]          = "Show recipe difficulty in tooltips"
L["SettingsTooltipDifficultyDesc"]      = "The skill levels at which the recipe is orange, yellow, green and grey. Applies to item tooltips and to this addon's own windows."
L["SettingsTooltipSources"]             = "Show recipe sources in tooltips"
L["SettingsTooltipSourcesDesc"]         = "Where the recipe comes from: trainer, vendor, drop, quest or container. Applies to item tooltips and to this addon's own windows."
L["SettingsTooltipUnlearned"]           = "Show your characters who haven't learned the recipe"
L["SettingsTooltipUnlearnedDesc"]       = "Lists your characters with the profession who don't know the recipe yet, with their skill level. Applies to item tooltips and to this addon's own windows."
L["SettingsTooltipVendorBuy"]           = "Show vendor buy price on item tooltips"
L["SettingsTooltipVendorBuyDesc"]       = "What a vendor charges for the item. Shown on any item a vendor sells, not only recipes."
L["SettingsTooltipVendorSell"]          = "Show vendor sell price on item tooltips"
L["SettingsTooltipVendorSellDesc"]      = "What a vendor pays you for the item. Hidden automatically when the game already shows its own sell price on the tooltip."

-- Settings: TBC Anniversary phase filter
L["SettingsTBCPhaseHeader"]     = "TBC Anniversary phase"
L["SettingsTBCPhase"]           = "Current content phase"
L["SettingsTBCPhaseDesc"]       = "Hide Missing Recipes that come from later phases than the one Anniversary is currently in. Bump this each time Blizzard advances the phase. (Recipes you can already access on the live phase stay visible.)"
L["SettingsTBCPhase1"]          = "Phase 1 — Karazhan / Gruul / Magtheridon"
L["SettingsTBCPhase2"]          = "Phase 2 — Serpentshrine Cavern / Tempest Keep"
L["SettingsTBCPhase3"]          = "Phase 3 — Black Temple / Mount Hyjal"
L["SettingsTBCPhase4"]          = "Phase 4 — Sunwell / Magisters' Terrace"

-- ---------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------
L["SettingsDisplayHeader"]  = "Display"
L["SettingsMinimapBtn"]          = "Show minimap button"
L["SettingsMinimapBtnDesc"]      = "Show or hide the minimap launcher button."
L["SettingsPersistProfFilter"]     = "Remember profession filter"
L["SettingsPersistProfFilterDesc"] = "Restore the selected profession when you log in or reload."
L["SettingsUGRNicknames"]          = "Show Ultimate Guild Roster nicknames"
L["SettingsUGRNicknamesDesc"]      = "Show guild members by the nickname set in Ultimate Guild Roster, with the character name in brackets: Nickname (Character). A nickname that is just the character's name, first name or last name is not shown. Needs Ultimate Guild Roster."
L["SettingsUGRNicknamesMissing"]   = "Nicknames are off because Ultimate Guild Roster isn't loaded. Install it and turn it on to use them."
L["SettingsUGRNicknamesOutdated"]  = "Nicknames are off because this version of Ultimate Guild Roster doesn't share them. Update Ultimate Guild Roster to use them."
L["SettingsWindowScale"]           = "Window scale"
L["SettingsWindowScaleDesc"]       = "Scale the whole Ultimate Profession Master window (every tab). Lower it to make the window — the Crafting tab included — take less screen space than dragging it smaller allows: scaling shrinks text, columns and panels together instead of squeezing the layout. 100% is default; combine with dragging the window's corner for full control."
L["SettingsWindowOpacity"]         = "Background opacity"
L["SettingsWindowOpacityDesc"]     = "How solid the window's background is. Lower it to see the game world through the window; text, borders and icons stay fully visible. 100% is default. Applies immediately while the window is open."
L["SettingsTrackerScale"]          = "Reagent Tracker scale"
L["SettingsTrackerScaleDesc"]      = "Scale the Reagent Tracker (the shopping-list window opened by right-clicking the minimap button). 100% is default. Applies immediately while it is open."
L["SettingsTrackerOpacity"]        = "Reagent Tracker opacity"
L["SettingsTrackerOpacityDesc"]    = "How dark the Reagent Tracker's background is. 0% shows no background; the text and icons always stay solid. 100% is default. Applies immediately while it is open."
L["SettingsUILangOverride"]        = "UI Language Override"
L["SettingsUILangOverrideDesc"]    = "Force the UPM addon UI (tabs, buttons, tooltips, settings) into a specific language regardless of your WoW client's language. \"Auto\" follows your WoW client's language. In-game item / spell / recipe names still render in the client's actual language since those come from Blizzard's APIs, not from this addon. Includes Thai and Filipino, which Blizzard's client doesn't natively support but UPM ships translations for via this override."
L["SettingsUILangAuto"]            = "Auto (use WoW client language)"
L["SettingsUILangReloadHint"]      = "UI language changed. Type |cffffd100/reload|r for the change to apply everywhere."
L["SettingsSyncHeader"]     = "Sync"
L["SettingsGuildMode"]      = "Guild-only sync mode (private servers)"
L["SettingsGuildModeDesc"]  = "For private or emulated servers (e.g. Whitemane) that don't deliver addon messages over whispers, which stops guild members from receiving each other's profession data. When ON, all sync traffic is routed over the guild channel instead. Turn this on only if guild sync isn't working on your server. |cffffd100Everyone in the guild should enable it|r — it only helps between members who both have it on. Cross-guild sharing is automatically disabled while this is on. Applies to every character on this realm. (Hidden if your installed DeltaSync version doesn't support it.)"
L["SettingsCooldownsHeader"]= "Cooldowns"
L["SettingsMailReadyOnly"]  = "Mail: show ready cooldowns only"
L["SettingsMailReadyOnlyDesc"] = "When composing supply mail from the cooldowns panel, only list guild members whose cooldown is ready."
L["SettingsCraftingHeader"] = "Crafting"
L["SettingsCraftingHandsOff"] = "Don't take over the crafting window (use Blizzard / TSM)"
L["SettingsCraftingHandsOffDesc"] = "On by default. When you open a profession, UPM stays out of the way and lets Blizzard's own crafting window — or another addon such as TSM or Skillet — own it, so no extra window appears beside it. The UPM toggle button still rides on the Blizzard window whenever it's shown (so you can jump to the UPM Crafting tab), and the Crafting tab is always available from the main window. Turn this OFF to let UPM manage the crafting window itself (the takeover settings below then apply). Requires /reload."
L["SettingsHideCraftingTab"] = "Hide the Crafting tab"
L["SettingsHideCraftingTabDesc"] = "Off by default. Removes the Crafting tab from the main window entirely, for those who craft with another addon and never want UPM's crafting UI. Requires /reload."
L["SettingsCraftingReloadHint"] = "|cffFFD100Crafting setting changed.|r Type |cffFF4040/reload|r for it to take effect."
L["SettingsCraftingTakeover"] = "Open the UPM Crafting tab automatically"
L["SettingsCraftingTakeoverDesc"] = "Off by default. When you open a profession, the normal Blizzard crafting window opens — and a UPM button on it lets you switch to the UPM Crafting tab whenever you want. Enable this to open straight into the UPM Crafting tab instead of the Blizzard window."
L["SettingsCraftingRememberLast"] = "Remember the last crafting UI used"
L["SettingsCraftingRememberLastDesc"] = "Off by default. When on, opening a profession reopens whichever crafting UI you used last — the Blizzard window or the UPM Crafting tab — overriding the setting above. Saved per character."
L["SettingsClearQueueOnProfSwitch"] = "Clear craft queue when switching professions"
L["SettingsClearQueueOnProfSwitchDesc"] = "Off by default. The craft queue is normally kept when you switch the Crafting tab's profession dropdown, so you can move between professions toward one goal without losing it. Enable this to empty the queue each time you switch professions."
L["SettingsDevHeader"]      = "Developer"
L["SettingsDebug"]          = "Debug output"
L["SettingsDebugDesc"]      = "Print verbose debug messages to the chat frame."
L["SettingsDataHeader"]     = "Data"
L["SettingsSyncNow"]        = "Force re-sync"
L["SettingsSyncNowDesc"]    = "Broadcast your profession data to the guild immediately."
L["SettingsPurgeGuild"]     = "Purge all guild data"
L["SettingsPurgeGuildDesc"] = "Delete all stored profession and cooldown data for every guild member on this account.  Cannot be undone."
L["SettingsPurgeGuildConfirm"] = "Delete ALL guild data for this account?"
L["SettingsPurgeMine"]      = "Purge my character data"
L["SettingsPurgeMineDesc"]  = "Delete only your own character's stored data from the guild database."
L["SettingsPurgeMineConfirm"] = "Delete your own profession and cooldown data?"
L["SettingsSyncLogHeader"]  = "Sync Log"
L["SettingsViewLog"]        = "View sync log"
L["SettingsViewLogDesc"]    = "Open a scrollable list of recent sync events (last 200)."
L["SettingsClearLog"]       = "Clear sync log"
L["SettingsClearLogConfirm"]= "Clear all sync log entries?"
L["SettingsCrossGuildHeader"] = "Cross-Guild Sharing"
L["SettingsCrossGuildDesc"]   = "Share profession data across allied guilds. The allied-guild list lives in GuildRoster and is shared by every TOG addon (one list, set once); list each allied guild below (one per line, exact in-game name). Their rosters arrive through GuildRoster — pull once from any online member of theirs and it keeps itself current — and UPM syncs recipes, cooldowns and skills with them. Allied guilds must be on the same faction."
L["SettingsSisterGuilds"]     = "Allied guild names"
L["SettingsSisterGuildsDesc"] = "One guild name per line, exactly as it appears in-game (no faction prefix). Officers and the guild leader only — the list is shared with the whole guild. Members see it but can't change it. Same list as /guildroster sisters."
L["SettingsGuildAbbrevs"] = "Allied guild tags"
L["SettingsGuildAbbrevsDesc"] = "Members of an allied guild show a short tag after their name, like Ahmbrai <Other>. Tags are worked out from the words that tell the guild names apart. To pick your own, add a line per guild: Guild Name = Tag. Remove a line to go back to the automatic tag. Only you see these; they apply to all your characters in this guild and to the other TOG addons that show guild tags. Needs an up-to-date GuildRoster addon."
L["SettingsGuildAbbrevsNow"] = "Tags in use:"
L["GuildTagClash"] = "The tag <%s> is also used by %s, so both guilds will look the same. Pick a different tag to tell them apart."
L["SettingsSisterGuildsReadOnly"] ="|cffFFD100Read-only.|r The allied-guild list is set by your guild's officers and shared with the whole guild. You can see it below but only an officer can change it."
L["SettingsSisterGuildsOfficerOnly"] = "Only guild officers (or the guild leader) can change the allied-guild list."
L["SettingsSisterGuildsLibraryTooOld"] = "Cross-guild sharing needs GuildRoster 0.7.0 or newer — update the GuildRoster addon."
L["SettingsTabGeneral"]       = "General"
L["SettingsTabCrossGuild"]    = "Cross-Guild"
L["SettingsCrossGuildDiagHeader"] = "Diagnostics"
L["SettingsCrossGuildDiagRefresh"] = "Refresh"
L["SettingsCrossGuildDiagRefreshDesc"] = "Re-read the live cross-guild state and update the panel above."
L["SettingsCrossGuildPullHeader"] = "Manual pull (testing)"
L["SettingsCrossGuildPull"]   = "Pull from player"
L["SettingsCrossGuildPullDesc"] = "Enter the name of an online member of an allied guild (Name-Realm for another realm) to pull their roster + crafter data now. Same as /upm pullroster. One pull is enough: GuildRoster keeps the roster current from then on. The diagnostics above refresh automatically."
L["SettingsCrossGuildSyncNow"]     = "Sync allied-guild list to my guild now"
L["SettingsCrossGuildSyncNowDesc"] = "Send your allied-guild list and the allied rosters you hold to your guild immediately so other members pick them up. Both also propagate automatically — when the list changes, and every few minutes."

-- ---------------------------------------------------------------------------
-- Sync log
-- ---------------------------------------------------------------------------
L["SyncLogModuleMissing"]   = "|cffaaaaaa(SyncLog module not loaded)|r"
L["SyncLogNoEntries"]       = "|cffaaaaaa(no sync events recorded yet)|r"

-- ---------------------------------------------------------------------------
-- Minimap
-- ---------------------------------------------------------------------------
L["MinimapHidden"]          = "Minimap button hidden. Use |cffFF8000/upm minimap|r to restore."

-- ---------------------------------------------------------------------------
-- Tooltip
-- ---------------------------------------------------------------------------
L["CraftedBy"]              = "Crafted by:"

-- ---------------------------------------------------------------------------
-- Alerts
-- ---------------------------------------------------------------------------
L["AlertReadyFormat"]       = "|cff00ff00Ready to craft:|r %s \195\151 %d  (%s \195\151 %d in bags)"
L["AlertReadyAllFormat"]    = "|cff00ff00Ready to craft:|r %s \195\151 %d  (all %d reagents in bags)"

-- Shopping list crafter alert
L["ShoppingAlertEnable"]               = "Enable crafter alert for this recipe"
L["ShoppingAlertDisable"]              = "Disable crafter alert for this recipe"

-- Shopping list sharing (import / export)
L["ShoppingShareButton"]               = "Share List"
L["ShoppingShareTitle"]                = "Share Shopping List"
L["ShoppingShareTipBody"]              = "Copy your shopping list to another account or a friend, or paste theirs in. Importing adds to your list and never replaces it."
L["ShoppingShareHelp"]                 = "To share: copy the text below (Ctrl+A, then Ctrl+C) and paste it on your other account or send it to a friend.\nTo import: paste a shared list over it and press Import. Items are added to your list, never replaced, and each one remembers which character wants it."
L["ShoppingShareImport"]               = "Import"
L["ShoppingShareCopyHint"]             = "Your list is selected, ready to copy."
L["ShoppingShareEmpty"]                = "Your shopping list is empty. Paste a shared list to import it."
L["ShoppingShareBad"]                  = "That is not a shared shopping list. Copy the whole text and try again."
L["ShoppingShareNothing"]              = "Nothing new to add: your list already has everything in that one."
L["ShoppingShareDone"]                 = "Imported: %d new, %d updated."
L["ShoppingShareSkipped"]              = "%d skipped: not on this game version."
L["ShoppingWantedBy"]                  = "for %s"
L["ShoppingWantedByTip"]               = "Wanted by:"

-- Missing Recipes sharing (import / export between accounts)
L["MissingShareTitle"]                 = "Share Missing Recipes"
L["MissingShareTipBody"]               = "Copy every character's missing recipe scrolls to another account, or paste another account's in. Their characters then appear in the Character list, and \"All characters\" shows every scroll anyone needs."
L["MissingShareHelp"]                  = "To share: copy the text below (Ctrl+A, then Ctrl+C) and paste it on your other account.\nTo import: paste a shared list over it and press Import. Each character in it appears in the Character list; importing a character again replaces what was shared for them before."
L["MissingShareEmpty"]                 = "No character on this account has profession data yet. Paste a shared list to import it."
L["MissingShareBad"]                   = "That is not a shared missing-recipes list. Copy the whole text and try again."
L["MissingShareNothing"]               = "Nothing new: every character in that list is already up to date."
L["MissingShareDone"]                  = "Imported: %d new characters, %d updated."
L["MissingAllCharacters"]              = "All characters"
L["MissingSharedTag"]                  = "shared"
L["MissingForget"]                     = "Forget"
L["MissingForgetDesc"]                 = "Remove this shared character from the list. Import their list again to bring them back."
L["AlertCrafterOnline"]                = "|cffFFD700[UPM]|r %s is online — can craft: %s"
L["AlertCrafterOnlineAlt"]             = "|cffFFD700[UPM]|r %s is online (alt of %s) — can craft: %s"

-- Cooldown-ready alert (own characters only; toggled per row in the Cooldowns tab)
L["CooldownAlertEnable"]               = "Enable ready alert for this cooldown"
L["CooldownAlertDisable"]              = "Disable ready alert for this cooldown"
L["AlertCooldownReady"]                = "|cff00ffff[UPM]|r Cooldown ready: %s — %s"

-- Settings
L["SettingsAlertsHeader"]              = "Crafter Alerts"
L["SettingsCrafterAlert"]              = "Enable crafter alerts"
L["SettingsCrafterAlertDesc"]          = "Play a sound and flash the screen when a guild member who can craft an alerted shopping list item comes online."
L["SettingsCrafterAlertSuppressAudio"]     = "Suppress alert sound"
L["SettingsCrafterAlertSuppressAudioDesc"] = "Disable the audio cue when a crafter comes online (screen flash and chat message still appear)."
L["SettingsCrafterAlertSuppressVisual"]    = "Suppress alert visual"
L["SettingsCrafterAlertSuppressVisualDesc"] = "Disable the on-screen visual alert (screen flash, banner, etc.) when a crafter comes online (sound and chat message still appear)."
L["AlertCrafterOnlineBanner"]               = "Guild crafter online"
L["SettingsCrafterAlertSound"]              = "Alert sound"
L["SettingsCrafterAlertSoundDesc"]          = "Which sound plays when a crafter you can reach comes online. Selecting one previews it. Has no effect while the alert sound is suppressed above."
L["SettingsCrafterAlertVisual"]             = "Alert visual"
L["SettingsCrafterAlertVisualDesc"]         = "Which on-screen effect fires when a crafter comes online \226\128\148 a full-screen flash in your chosen tint, or a taskbar flash for when you're alt-tabbed. Selecting one previews it. Has no effect while the screen flash is suppressed above."
L["SettingsCrafterAlertSuppressLogin"]     = "Suppress alerts on login"
L["SettingsCrafterAlertSuppressLoginDesc"] = "Don't fire alerts during the initial burst of online notifications at login or UI reload."
L["SettingsCooldownAlertSuppressProtected"]     = "Mute alerts in instances"
L["SettingsCooldownAlertSuppressProtectedDesc"] = "Don't ping or print cooldown-ready alerts while in a raid, dungeon, battleground, arena, or scenario. Capital cities are NOT suppressed — your transmute will still ping while you're AFK in Stormwind. Pending alerts fire the moment you leave the instance."
L["SettingsCooldownReminderInterval"]      = "Cooldown ready reminder"
L["SettingsCooldownReminderIntervalDesc"]  = "Re-fire each armed cooldown alert every N minutes while the cooldown stays ready (i.e. until you actually craft). Enter 0, empty, or 'off' to fire only once per ready cycle. Valid range: 1–1440 minutes (24 hours)."
L["SettingsCooldownReminderInvalid"]       = "Enter a whole number from 0 to 1440, or 'off'."

L["SettingsAHHeader"]                      = "Auction House"
L["SettingsAHPriceSources"]                = "Price sources & AH scan (ItemDB)..."
L["SettingsAHPriceSourcesDesc"]            = "Which price sources are used (Auctionator, Auctioneer, TradeSkillMaster, ItemDB's own Auction House scan), their order, auto-scan and the scan delay are set once in ItemDB, for every TOG addon. Opens ItemDB's price window (also /itemdb)."

-- ---------------------------------------------------------------------------
-- Tooltips & button hover-text (column headers, action buttons)
-- ---------------------------------------------------------------------------
L["TooltipRecipeTitle"]          = "Recipe"
L["TooltipRecipeDesc"]           = "The name of the craftable item or spell."
L["TooltipCraftersTitle"]        = "Crafters"
L["TooltipCraftersDesc"]         = "Guild members who know this recipe. Click a recipe for the full list."
L["CraftersColHeader"]           = "Crafters"
L["TooltipBankTitle"]            = "Request from Bank"
L["TooltipBankDescScroll"]       = "Send a request to a TOGBankClassic guild banker for this recipe scroll."
L["TooltipBankDescGeneric"]      = "Send a request to a TOGBankClassic guild banker."
L["TooltipAHTitle"]              = "Search Auction House"
L["TooltipAHDescScroll"]         = "Open this recipe scroll in the AH browse search."
L["TooltipAHDescReagent"]        = "Open this reagent in the AH browse search."
L["WhereBtn"]                    = "[Where]"
L["TooltipWhereTitle"]           = "Where to get it"
L["TooltipWhereDescScroll"]      = "Show every vendor, drop and zone for this recipe scroll. With Questbook installed, click a place in that window to be guided to it."
L["GuideBtn"]                    = "[Guide]"
L["TooltipGuideTitle"]           = "Guide me there"
L["TooltipGuideDesc"]            = "Questbook guides you to the best place to get this recipe scroll: one in your current zone first, then a vendor, then the best drop chance. Use [Where] to pick a different place."
L["TooltipWhereDescTrainer"]     = "Show every trainer who teaches this recipe and where they stand. With Questbook installed, click a trainer in that window to be guided to them."
L["TooltipGuideDescTrainer"]     = "Questbook guides you to a trainer who teaches this recipe: one in your current zone first. Use [Where] to pick a different trainer."
L["WhereTrainerTitleFormat"]     = "Trainers: %s"
L["GuideStartedFormat"]          = "Guiding you to %s. It stops by itself once the scroll is in your bags, or click the red X at the bottom of this window."
L["GuideStartedTrainerFormat"]   = "Guiding you to %s. Click the red X at the bottom of this window to stop."
L["GuideArrived"]                = "You have the scroll -- guide stopped."
L["GuideFailed"]                 = "Questbook could not guide you to that place."
L["GuideStopTitle"]              = "Stop guiding"
L["GuideStopDesc"]               = "Take Questbook's HUD off whatever it is guiding you to -- a place, a quest or a giver. Nothing brings it back until you pick something again."
L["GuideStopIdle"]               = "Questbook is not guiding you to anything."
L["ShopListBtn"]                 = "[List]"
L["TooltipShopListTitle"]        = "Add to shopping list"
L["TooltipShopListDesc"]         = "Add this recipe scroll to your Personal Shopper shopping list."
L["ShopListAddedFormat"]         = "%s added to your shopping list."
L["ShopListFailedFormat"]        = "Could not add %s to your shopping list: %s"
L["ShopListRecipesFormat"]       = "%s Recipes"
L["GuideStopped"]                = "Guide stopped."
L["TooltipSettingsTitle"]        = "Settings"
L["TooltipSettingsDesc"]         = "Open the Ultimate Profession Master settings panel (|cffffd700ESC > Options > AddOns > Ultimate Profession Master|r). Same target as |cffffd700/upm settings|r and Shift+left-click on the minimap button."
L["TooltipWhisperRightClick"]    = "Right-click to whisper"
L["TooltipClickTransmutes"]      = "Click to see transmutes"
L["TooltipClickDetailsFormat"]   = "Click to see %s"
L["TooltipClickDetailsFallback"] = "details"

-- ---------------------------------------------------------------------------
-- Mail composer (Cooldowns tab supply-mail flow)
-- ---------------------------------------------------------------------------
L["MailSubjectFormat"]      = "Cooldown supply: %s"
L["MailBodyFormat"]         = "Hi %s! Please use these materials to make %s. Please send me the %s when you have time to craft it. Thanks!"
L["MailMsgNeedEmptySlots"]  = "Need %d free bag slot(s) to split into \226\128\148 make room, then click Mail again."
L["MailMsgOpenMailbox"]     = "Open a mailbox first."
L["MailMsgHasItems"]        = "Mail already has items attached \226\128\148 send or clear them first."
L["MailMsgCannotFulfill"]   = "Cannot fulfill."
L["MailMsgCouldNotAttach"]  = "Could not attach items."
L["MailMsgNoneInBags"]      = "You have no %s in your bags."
L["MailMsgTooManyStacks"]   = "This would take %d stacks and a mail holds %d \226\128\148 tidy the stacks and try again."
L["MailMsgSplittingFormat"] = "Splitting %s \226\128\148 attaching in a moment."
L["MailMsgSplitNotLanded"]  = "The split stacks did not land in your bags \226\128\148 click Mail again."
L["MailMsgAttachedListFormat"] = "Attached %s for %s."
L["MailMsgSendRefusedFormat"] = "The mail to %s was not sent: %s"
L["MailMsgSendFailedFormat"] = "The mail to %s was not sent. The game gave no reason."
L["MailMsgClickAgainToSend"] = "Supply mail ready \226\128\148 click Mail again to send it."
L["MailMsgStillPreparing"]   = "Still preparing the supply mail \226\128\148 click again in a moment to send it."
L["MailMsgStillSending"]     = "The supply mail is on its way."
L["MailMsgSendNotReady"]     = "The mailbox will not send this yet \226\128\148 check the To and Subject boxes."
L["MailMsgSendBlocked"]      = "The game would not let the addon send this mail \226\128\148 click the mailbox's Send button instead."
L["MailMsgSentFormat"]       = "Supply mail sent to %s."
L["ColMatsSent"]             = "Sent"
L["ColMatsSentDesc"]         = "When you last mailed this crafter the materials for this cooldown. Clears once they use the cooldown."
L["MatsSentTooltipFormat"]   = "Materials mailed %s. Clears once they use the cooldown."
L["SentAgoMinutes"]          = "%dm ago"
L["SentAgoHours"]            = "%dh ago"
L["SentAgoDays"]             = "%dd ago"

-- ---------------------------------------------------------------------------
-- Minimap button tooltip (LDB)
-- ---------------------------------------------------------------------------
L["MinimapTooltipLeftClick"]   = "|cffffd100Left-click|r to toggle profession browser"
L["MinimapTooltipRightClick"]  = "|cffffd100Right-click|r to toggle reagents"
L["MinimapTooltipShiftLeft"]   = "|cffffd100Shift+Left|r to open settings"
L["MinimapButtonShown"]        = "Minimap button shown."

-- ---------------------------------------------------------------------------
-- Slash command help (/upm help)
-- Command names (/upm, reagents, sync, etc.) are NOT translated.
-- ---------------------------------------------------------------------------
L["SlashHelpHeader"]        = "|c" .. (addon.BrandColor or "ffFF8000") .. "Ultimate Profession Master|r \226\128\148 commands:"
L["SlashHelpOpen"]          = "open profession browser"
L["SlashHelpReagents"]      = "open missing reagents"
L["SlashHelpMinimap"]       = "show minimap button"
L["SlashHelpPurge"]         = "open purge dialog"
L["SlashHelpSettings"]      = "open the settings panel"
L["SlashHelpSync"]          = "force full guild re-sync"
L["SlashHelpStatus"]        = "dump sync/comm diagnostic info"
L["SlashHelpVersionCheck"]  = "check addon versions across guild"
L["SlashHelpDebug"]         = "toggle debug output"
L["SlashHelpHelp"]          = "show this list"
L["SlashForceSyncSent"]     = "Force sync sent."
L["AHScannerOpenAH"]        = "Open the auction house to search."
L["AHOpenFirst"]            = "Open the auction house first."
L["AHNoItemsToScan"]        = "No items to scan in the current view."

-- ---------------------------------------------------------------------------
-- Bank request dialog (Compat.lua)
-- ---------------------------------------------------------------------------
L["BankDialogTitle"]        = "Request from Guild Bank"
L["BankDialogBanker"]       = "Banker:"
L["BankDialogQty"]          = "Qty:"
L["BankDialogSend"]         = "Send Request"
L["BankDialogCancel"]       = "Cancel"

-- ---------------------------------------------------------------------------
-- Purge confirmations & misc slash output
-- ---------------------------------------------------------------------------
L["MsgGuildDataPurged"]      = "All guild data purged."
L["MsgOwnDataPurged"]        = "Your character data purged."
L["SlashForceBroadcastSent"] = "Force broadcast sent."
L["SlashDebugEnabled"]       = "|cff00ff00enabled|r"
L["SlashDebugDisabled"]      = "|cffff4444disabled|r"
L["SlashDebugToggleFormat"]  = "Debug output %s"

-- ---------------------------------------------------------------------------
-- Profession display names (feeds addon.PROF_NAMES in TOGProfessionMaster.lua)
-- ---------------------------------------------------------------------------
L["ProfAlchemy"]        = "Alchemy"
L["ProfBlacksmithing"]  = "Blacksmithing"
L["ProfCooking"]        = "Cooking"
L["ProfEnchanting"]     = "Enchanting"
L["ProfEngineering"]    = "Engineering"
L["ProfFirstAid"]       = "First Aid"
L["ProfLeatherworking"] = "Leatherworking"
L["ProfMining"]         = "Mining"
L["ProfTailoring"]      = "Tailoring"
L["ProfHerbalism"]      = "Herbalism"
L["ProfSkinning"]       = "Skinning"
L["ProfJewelcrafting"]  = "Jewelcrafting"
L["ProfInscription"]    = "Inscription"
L["ProfFishing"]        = "Fishing"
L["ProfSmelting"]       = "Smelting"
L["ProfArchaeology"]    = "Archaeology"
