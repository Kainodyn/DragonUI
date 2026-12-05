-- Host for the "Progression" window of the server's AIO modules (NamdalNode, mod-item-upgrade).
--
-- mod-item-upgrade (Kainodyn fork, branch classless) builds a Progression window with side tabs when a
-- host lends it a micro button and its UI art. Its first host was ForeverUI; under DragonUI there is no
-- ForeverUI, so DragonUI is the host:
--   * ProgressionMicroButton: a micro button of our own, hidden until a module asks for it, laid out by
--     micromenu.lua like the Professions button (so this file loads before micromenu.lua).
--   * DragonUI.ProgressionHost: what the modules call, the same shape as ForeverUI's
--       AddMicroButton{ name, tooltip(), onClick(), ready() }   show the button; ready() once, when shown
--       UpdateMicro(name, pressed)                             pushed while the window is open
--       Atlas(name)                                            { file, u1, u2, v1, v2, w, h } from the
--                                                              Forever kit or the Professions atlas
--       CardDrawing(frame, key, layer)                         the profession drawing on a card-base card
--       PanelColor()                                           the Forever window's panel colour
-- The modules arrive by AIO after login; nothing here runs before one of them asks.

local addon = select(2, ...)

if _G.ProgressionMicroButton then return end

local ICON = addon._dir .. "Progression\\MicroButton"
local NAME = "ProgressionMicroButton"

local btn = CreateFrame("Button", NAME, UIParent)
btn:SetSize(32, 40)
btn:SetPoint("CENTER")
btn:Hide()
-- Skipped by the micro menu until a module asks for it.
btn.dragonUISuppressed = true

-- layoutMicroButtons re-points all four; they only have to exist for its getters to return one.
btn:SetNormalTexture(ICON)
btn:SetPushedTexture(ICON)
btn:SetDisabledTexture(ICON)
btn:SetHighlightTexture(ICON)
btn:GetHighlightTexture():SetBlendMode("ADD")
btn:RegisterForClicks("LeftButtonUp")

local spec

local function text(v)
    if type(v) == "function" then return v() end
    return v
end

btn:SetScript("OnClick", function()
    if spec and spec.onClick then spec.onClick() end
end)
btn:SetScript("OnEnter", function(self)
    if SHOW_NEWBIE_TIPS == "1" then
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
    else
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    end
    GameTooltip:SetText((spec and text(spec.tooltip)) or "Progression", 1, 1, 1)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local Host = {}
addon.ProgressionHost = Host

local pending = CreateFrame("Frame")
pending:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    Host.AddMicroButton(spec)
end)

function Host.AddMicroButton(s)
    if not s then return end
    spec = s
    if InCombatLockdown() then
        pending:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if not btn.dragonUISuppressed then return end
    btn.dragonUISuppressed = nil
    if addon.RefreshMicromenuButtons then addon.RefreshMicromenuButtons() end
    -- Once, when the button first shows: the module's ready() calls AddMicroButton again.
    if spec.ready then spec.ready() end
end

function Host.UpdateMicro(name, pressed)
    if name ~= NAME then return end
    btn:SetButtonState(pressed and "PUSHED" or "NORMAL", pressed and true or false)
end

-- The Forever kit, the Professions atlas and DragonUI's own atlas (utils/atlas.lua) all keep
-- { sheet, w, h, left, right, top, bottom }; the modules read { file, u1, u2, v1, v2, w, h },
-- ForeverUI's order.
function Host.Atlas(name)
    if not name then return nil end
    local e = addon.ForeverAtlas and addon.ForeverAtlas[name]
    if not e and addon.Professions and addon.Professions.Atlas then
        e = addon.Professions.Atlas[name]
    end
    if not e and addon.atlasinfo then
        e = addon.atlasinfo[name]
    end
    if not (e and e[4]) then return nil end
    return { e[1], e[4], e[5], e[6], e[7], e[2], e[3] }
end

-- The Professions cards are one parchment (card-base) and a drawing per profession, clipped to the
-- card, where the Professions window puts it (ArtLayout.cardDraw).
function Host.CardDrawing(frame, key, layer)
    local P = addon.Professions
    local at = P and P.ArtLayout and P.ArtLayout.cardDraw
    local e = P and P.Atlas and P.Atlas["carddraw-" .. (key or "")]
    if not (frame and at and e) then return nil end
    local roomW = frame:GetWidth() - at[1]
    local roomH = frame:GetHeight() + at[2]
    local w, h = math.min(roomW, e[2]), math.min(roomH, e[3])
    if w <= 0 or h <= 0 then return nil end
    local t = frame:CreateTexture(nil, layer or "BORDER")
    t:SetTexture(e[1])
    t:SetTexCoord(e[4], e[4] + (e[5] - e[4]) * w / e[2], e[6], e[6] + (e[7] - e[6]) * h / e[3])
    t:SetSize(w, h)
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", at[1], at[2])
    return t
end

function Host.PanelColor()
    local colors = addon.ForeverUI and addon.ForeverUI.Colors
    return (colors and colors.panel) or { 0.1216, 0.1176, 0.1294, 0.93 }
end
