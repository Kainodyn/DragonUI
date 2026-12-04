-- mod-classless-wildcard: fixes to the ClasslessWildcard addon's own frames, without touching that addon.
--
-- Roll reveal (ClasslessWildcardReveal): a fixed 360x404 die with a 470px shadow, always at CENTER(0, 170)
-- of its parent. We give it (and its shadow frame, reveal.under) a parent of our own, so it takes a scale
-- (classless.reveal_scale) and goes where the Editor Mode box "ClasslessReveal" is (widgets.classlessreveal).
-- The addon keeps calling SetPoint("CENTER", x, 170) on it, including its shake; that is now relative to
-- our holder, which sits 170 below the editor box in the same scale, so the reveal lands on the box.
--
-- Talent reroll dialog (ClasslessWildcardTalentReroll): the body text is anchored at -36 and the
-- stake row (-/+ and the odds) at a fixed -96, in a 200px frame. The body runs past -96, so the text
-- went under the buttons. After every render we put the stake row below the body and size the frame.

local addon = select(2, ...)
local Hero = addon.Classless

local REVEAL_W, REVEAL_H, REVEAL_Y = 360, 404, 170

local function Config()
    local profile = addon.db and addon.db.profile
    return profile and profile.classless or {}
end

local function RevealScale()
    local s = tonumber(Config().reveal_scale) or 0.85
    if s < 0.4 then s = 0.4 elseif s > 1.5 then s = 1.5 end
    return s
end

-- ---------------------------------------------------------------------------------------------------
-- Talent reroll dialog
-- ---------------------------------------------------------------------------------------------------

local PAD, ROW_H, BTN_HALF = 16, 22, 13

local function LayoutRerollFly(fly)
    if not (fly and fly.body and fly.stake and fly.minus and fly.plus) then return end
    -- -/+ stay at least where the addon put them (+-110) and clear of the odds text
    local half = math.max(110, math.ceil((fly.stake:GetStringWidth() or 0) / 2) + 12 + BTN_HALF)
    local width = math.max(360, 2 * (half + BTN_HALF) + 2 * PAD)
    fly:SetWidth(width)
    fly.body:SetWidth(width - 2 * PAD)

    local top = 36 + math.ceil(fly.body:GetHeight() or 0) + 12
    fly.stake:ClearAllPoints()
    fly.stake:SetPoint("TOP", fly, "TOP", 0, -(top + 4))
    fly.minus:ClearAllPoints()
    fly.minus:SetPoint("TOP", fly, "TOP", -half, -top)
    fly.plus:ClearAllPoints()
    fly.plus:SetPoint("TOP", fly, "TOP", half, -top)
    -- stake row, a gap, then Reroll/Cancel 14 from the bottom
    fly:SetHeight(math.max(200, top + ROW_H + 18 + ROW_H + 14))
end

local rerollHooked = false
local function HookRerollFly(api)
    if rerollHooked or type(api.RenderTalentReroll) ~= "function" then return end
    rerollHooked = true
    hooksecurefunc(api, "RenderTalentReroll", function() LayoutRerollFly(api.talentRerollFly) end)
    local fly = api.talentRerollFly or _G.ClasslessWildcardTalentReroll
    if fly then fly:HookScript("OnShow", LayoutRerollFly) end
end

-- ---------------------------------------------------------------------------------------------------
-- Roll reveal
-- ---------------------------------------------------------------------------------------------------

local reveal, mover, holder

local function SavedPosition()
    local widgets = addon.db and addon.db.profile and addon.db.profile.widgets
    local saved = widgets and widgets.classlessreveal
    return saved and saved.posX and saved
end

local function ApplyReveal()
    if not (reveal and mover and holder) or InCombatLockdown() then return end
    local s = RevealScale()
    holder:SetScale(s)
    mover:SetSize(REVEAL_W * s, REVEAL_H * s)
    mover:ClearAllPoints()
    local saved = SavedPosition()
    if saved then
        mover:SetPoint(saved.anchor or "CENTER", UIParent, saved.anchor or "CENTER", saved.posX, saved.posY or 0)
    else
        mover:SetPoint("CENTER", UIParent, "CENTER", 0, REVEAL_Y)  -- where the addon puts it
    end
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", mover, "CENTER", 0, -REVEAL_Y)  -- in holder units, as the addon's 170 is
end
addon.ApplyClasslessReveal = ApplyReveal

local function AdoptReveal()
    if reveal or InCombatLockdown() then return end
    local frame = _G.ClasslessWildcardReveal
    if not frame then return end
    reveal = frame

    holder = CreateFrame("Frame", "DragonUI_ClasslessRevealHolder", UIParent)
    holder:SetSize(1, 1)
    holder:SetFrameStrata("FULLSCREEN_DIALOG")
    mover = addon.CreateUIFrame(REVEAL_W, REVEAL_H, "ClasslessReveal")

    -- The shadow frame first: the reveal's OnShow puts it one level under the reveal.
    local under = reveal.under
    if under then
        under:SetParent(holder)
        under:SetFrameStrata("FULLSCREEN_DIALOG")
    end
    local shown = reveal:IsShown()
    reveal:SetParent(holder)
    reveal:SetFrameStrata("FULLSCREEN_DIALOG")
    if under then reveal:SetFrameLevel(under:GetFrameLevel() + 2) end
    reveal:ClearAllPoints()
    reveal:SetPoint("CENTER", 0, REVEAL_Y)
    if shown then reveal:Show() end
    ApplyReveal()

    if addon.RegisterEditableFrame then
        local function Visible() return Hero.IsHero() end
        addon:RegisterEditableFrame({
            name = "classlessreveal",
            frame = mover,
            configPath = { "widgets", "classlessreveal" },
            editorVisible = Visible,
            hasTarget = Visible,
            resetPosition = function()
                local widgets = addon.db and addon.db.profile and addon.db.profile.widgets
                if widgets then widgets.classlessreveal = nil end
                ApplyReveal()
            end,
            isDefaultPosition = function() return SavedPosition() == nil end,
            applyPosition = ApplyReveal,
        })
    end
end

-- ---------------------------------------------------------------------------------------------------

local function Adopt()
    local api = _G.ClasslessWildcard_API
    if not api then return end
    HookRerollFly(api)
    AdoptReveal()
end

-- At login: the classless addon (if any) has loaded by then, and so has our profile.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and reveal then return end
    Adopt()
    ApplyReveal()
end)
