-- Paragon Anniversary (Grim-Batol) client UI under DragonUI.
--
-- Paragon ships as a FrameXML patch (MPQ), so its frames exist before any addon loads. They are
-- anchored to the stock layout, which DragonUI rebuilds:
--   * ParagonCharacterLevel / ParagonTargetLevel: fixed offsets from PlayerFrame / TargetFrame centre
--     (meant for the stock portraits) -> pinned under DragonUI's portraits instead.
--   * ParagonMicroButton: a child of MainMenuBarArtFrame chained after CharacterMicroButton; DragonUI
--     adopts the art frame's children and lays out its own twelve-button strip, so the button would sit
--     on top of the next one -> moved to the left end of DragonUI's strip, beside its first button
--     (on NamdalNode Hero Advancement or Progression, so the server's windows sit together).
--   * ParagonExpBar: stacked above MainMenuBar / ReputationWatchBar; DragonUI moves the XP and
--     reputation bars into their own frames -> stacked above those, and movable in Editor Mode
--     ("ParagonXPBar", saved under widgets.paragonbar).
-- Nothing here runs when the Paragon patch is not installed.

local addon = select(2, ...)

if not (_G.ParagonExpBar or _G.ParagonCharacterLevel or _G.ParagonMicroButton) then
    return
end

local CreateFrame = CreateFrame
local UIParent = UIParent

local mover

local function SavedPosition()
    local widgets = addon.db and addon.db.profile and addon.db.profile.widgets
    local saved = widgets and widgets.paragonbar
    if saved and saved.posX and saved.posY then
        return saved
    end
end

-- The highest visible bar of DragonUI's XP/reputation stack, or nil when neither is placed yet.
local function StackTop()
    local frames = addon.ActionBarFrames
    if not frames then return nil end
    local rep, xp = frames.repbar, frames.xpbar
    if rep and ReputationWatchBar and ReputationWatchBar:IsShown() and ReputationWatchBar:GetAlpha() > 0 then
        return rep
    end
    return xp
end

local function PlaceMover()
    if not mover then return end
    mover:ClearAllPoints()
    local saved = SavedPosition()
    if saved then
        mover:SetPoint(saved.anchor or "CENTER", UIParent, saved.anchor or "CENTER", saved.posX, saved.posY)
        return
    end
    local top = StackTop()
    if top then
        mover:SetPoint("BOTTOM", top, "TOP", 0, 2)
    else
        mover:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 40)
    end
end

local function EnsureMover()
    if mover or not _G.ParagonExpBar or not addon.CreateUIFrame then return mover end
    local bar = _G.ParagonExpBar
    mover = addon.CreateUIFrame(bar:GetWidth(), bar:GetHeight(), "ParagonXPBar")
    if addon.RegisterEditableFrame then
        addon:RegisterEditableFrame({
            name = "ParagonXPBar",
            frame = mover,
            configPath = { "widgets", "paragonbar" },
            hasTarget = function() return true end,
            editorVisible = function() return true end,
            resetPosition = function()
                local widgets = addon.db and addon.db.profile and addon.db.profile.widgets
                if widgets then widgets.paragonbar = nil end
                PlaceMover()
            end,
            isDefaultPosition = function() return SavedPosition() == nil end,
        })
    end
    return mover
end

-- Replaces Paragon's global: it is called by name from ParagonExpBar's OnEvent.
function ParagonExpBar_UpdatePosition()
    local bar = _G.ParagonExpBar
    if not bar or not EnsureMover() then return end
    PlaceMover()
    bar:SetParent(UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", mover, "CENTER", 0, 0)
end

local function PlaceLevelRings()
    -- Stock geometry: the ring's centre sat 2 px right of and 4 px below the portrait's bottom edge.
    local ring = _G.ParagonCharacterLevel
    if ring and PlayerPortrait then
        ring:ClearAllPoints()
        ring:SetPoint("CENTER", PlayerPortrait, "BOTTOM", 2, -4)
    end
    local targetRing = _G.ParagonTargetLevel
    if targetRing and TargetFramePortrait then
        targetRing:ClearAllPoints()
        targetRing:SetPoint("CENTER", TargetFramePortrait, "BOTTOM", -1, -4)
    end
end

local function PlaceMicroButton()
    if InCombatLockdown() then return end
    local button = _G.ParagonMicroButton
    local first = (addon.MicromenuFirstButton and addon.MicromenuFirstButton()) or _G.CharacterMicroButton
    if not (button and first) or first == button then return end
    button:SetParent(first:GetParent() or UIParent)
    button:SetFrameStrata(first:GetFrameStrata())
    button:SetFrameLevel(first:GetFrameLevel())
    button:ClearAllPoints()
    button:SetPoint("BOTTOMRIGHT", first, "BOTTOMLEFT", -2, 0)
    button:Show()
end

addon.PlaceParagonMicroButton = PlaceMicroButton

local function ApplyAll()
    if InCombatLockdown() then return end
    PlaceLevelRings()
    PlaceMicroButton()
    ParagonExpBar_UpdatePosition()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_FACTION")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function()
    -- After DragonUI's own layout passes, which also run on PLAYER_ENTERING_WORLD.
    if addon.After then
        addon:After(1, ApplyAll)
    else
        ApplyAll()
    end
end)
