--[[
================================================================================
DragonUI Options Panel - Classless Tab (mod-classless-wildcard)
================================================================================
Settings for a classless Hero. Everything here is inert for a normal class.
================================================================================
]]

local addon = DragonUI
if not addon then return end

local LO = addon.LO
local C = addon.PanelControls
local Panel = addon.OptionsPanel

local function Refresh()
    if addon.RefreshHeroResources then addon.RefreshHeroResources() end
    if addon.SyncClasslessAddonBars then addon.SyncClasslessAddonBars() end
end

local function BuildClasslessTab(scroll)
    C:AddLabel(scroll, "|cffFFD700" .. LO["Classless"] .. "|r", { color = C.Theme.textGold })
    local hero = addon.Classless and addon.Classless.IsHero()
    C:AddDescription(scroll, hero
        and LO["This character is a classless Hero."]
        or LO["This character is not a classless Hero; these settings apply only to Heroes."])
    C:AddDescription(scroll, LO["For a Hero, DragonUI always pages the main bar by form, opens the Hero Advancement panel from the Talents button, and leaves Paladin trainer spells out of the level-up list and the spellbook."])
    C:AddSpacer(scroll)

    local section = C:AddSection(scroll, LO["Hero Resources"])
    C:AddToggle(section, {
        label = LO["Show Hero Resources"],
        desc = LO["Mana, rage and energy bars under the player frame for every pool that is not your main bar. Click one to make it the main bar. Move it in Editor Mode."],
        dbPath = "classless.resources",
        callback = Refresh,
    })
    C:AddToggle(section, {
        label = LO["Runes and Runic Power"],
        desc = LO["Once you own an ability that uses them."],
        dbPath = "classless.runes",
        callback = Refresh,
    })
    C:AddToggle(section, {
        label = LO["Replace the Classless Addon's Bars"],
        desc = LO["Hide the ClasslessWildcard addon's own resource bars while DragonUI's are shown."],
        dbPath = "classless.replace_addon_bars",
        callback = Refresh,
    })

    local windowSection = C:AddSection(scroll, LO["Windows"])
    C:AddToggle(windowSection, {
        label = LO["Restyle the Classless Addon's Windows"],
        desc = LO["Hero Advancement and its flyouts in DragonUI's style: metal frame, inner panes, red buttons. Takes effect after /reload."],
        dbPath = "classless.skin_windows",
    })

    local rollSection = C:AddSection(scroll, LO["Roll Reveal"])
    C:AddSlider(rollSection, {
        label = LO["Roll Reveal Scale"],
        desc = LO["Size of the ClasslessWildcard addon's roll reveal (the d20 that deals a new ability or talent). Move it in Editor Mode."],
        dbPath = "classless.reveal_scale",
        min = 0.4, max = 1.5, step = 0.05,
        isPercent = true,
        width = 200,
        callback = function()
            if addon.ApplyClasslessReveal then addon.ApplyClasslessReveal() end
        end,
    })
end

-- After Unit Frames (6) and Nameplates (6.5)
Panel:RegisterTab("classless", LO["Classless"], BuildClasslessTab, 6.7)
