-- mod-classless-wildcard: every pool a Hero carries, drawn in DragonUI's style.
--
-- A Hero has mana, rage and energy at once, and runes and runic power once it owns an ability that
-- spends them. The player frame draws one pool (the "main bar", which the server picks and the player
-- can change); this frame draws the rest under the player frame, the way the classless addon's own
-- mini-bars do, and takes over from those when "replace" is on:
--   * mana, rage, energy: every one that is not the main bar, live from UnitPower;
--   * runic power and the six runes: from the server's RU messages (see hero.lua), because the client
--     keeps neither for a character that is not a Death Knight.
-- The stock "druid mana" bar (PlayerFrameAlternateManaBar), which the client patch shows for a Hero
-- whose main bar is not mana, is hidden: mana is already one of ours, and it pushed the frame around.
-- The bars sit right under the player frame's main bar, at its width and scale.
-- Clicking a pool makes it the main bar (the module's "BAR <power>" request).
-- Movable in Editor Mode ("HeroResources", saved under widgets.heroresources).

local addon = select(2, ...)
local Hero = addon.Classless
if not Hero then return end

local UF = addon.UF
local TEX = UF and UF.TEXTURES and UF.TEXTURES.player or {}
local POWER_TEX = TEX.POWER_BARS or {}
local FONT = addon.Fonts and addon.Fonts.PRIMARY or "Fonts\\FRIZQT__.TTF"

local W, BAR_H, GAP, RUNE, RUNE_GAP = 120, 9, 3, 16, 4
local DROP = 8   -- below the main bar, clear of the frame's bottom edge

local POOLS = {
    { index = 0, token = "MANA",   name = MANA or "Mana",     color = { 0.00, 0.55, 1.00 } },
    { index = 1, token = "RAGE",   name = RAGE or "Rage",     color = { 1.00, 0.10, 0.10 } },
    { index = 3, token = "ENERGY", name = ENERGY or "Energy", color = { 1.00, 0.85, 0.10 } },
}
local RUNIC = { token = "RUNIC_POWER", name = RUNIC_POWER or "Runic Power", color = { 0.00, 0.82, 1.00 } }

-- DragonUI's rune sheet, indexed by the client's rune type (1 blood, 2 unholy, 3 frost, 4 death).
-- The server sends 0-3, so a server kind k is the client's k + 1.
local RUNE_COORDS = {
    [1] = { 0 / 128, 34 / 128, 0 / 128, 34 / 128 },
    [2] = { 0 / 128, 34 / 128, 68 / 128, 102 / 128 },
    [3] = { 34 / 128, 68 / 128, 0 / 128, 34 / 128 },
    [4] = { 38 / 128, 72 / 128, 68 / 128, 102 / 128 },
}

local function Config()
    local profile = addon.db and addon.db.profile
    return profile and profile.classless or {}
end

local function Enabled()
    return Hero.IsHero() and Config().resources ~= false
end

-- ---------------------------------------------------------------------------------------------------
-- Frames
-- ---------------------------------------------------------------------------------------------------

local mover, holder
local bars, runic, pips = {}, nil, {}

local function SavedPosition()
    local widgets = addon.db and addon.db.profile and addon.db.profile.widgets
    local saved = widgets and widgets.heroresources
    return saved and saved.posX and saved
end

-- The editor box measures in UIParent's scale; the bars in the player frame's.
local function SyncMoverSize()
    if not (mover and holder) or InCombatLockdown() then return end
    local ratio = holder:GetEffectiveScale() / UIParent:GetEffectiveScale()
    mover:SetSize(holder:GetWidth() * ratio, holder:GetHeight() * ratio)
end

-- Straight under the main bar until moved in the editor; then on the editor box (widgets.heroresources).
local function PlaceMover()
    if not (mover and holder) or InCombatLockdown() then return end
    local saved = SavedPosition()
    mover:ClearAllPoints()
    holder:ClearAllPoints()
    if saved then
        mover:SetPoint(saved.anchor or "CENTER", UIParent, saved.anchor or "CENTER", saved.posX, saved.posY or 0)
        holder:SetPoint("TOPLEFT", mover, "TOPLEFT", 0, 0)
    else
        local main = _G.PlayerFrameManaBar
        if main then
            holder:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 0, -DROP)
        else
            holder:SetPoint("CENTER", UIParent, "CENTER", -260, -120)
        end
        mover:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    end
    SyncMoverSize()
end

-- The druid-mana bar: hidden for a Hero (its mana is ours), left alone for everyone else.
local function HideAltMana(bar)
    if bar and Hero.IsHero() and Config().resources ~= false then bar:Hide() end
end

local altHooked = false
local function SyncAltMana()
    local bar = _G.PlayerFrameAlternateManaBar
    if not bar then return end
    if not altHooked then
        altHooked = true
        bar:HookScript("OnShow", HideAltMana)
    end
    if Hero.IsHero() and Config().resources ~= false then
        bar:Hide()
    elseif _G.AlternatePowerBar_UpdatePowerType then
        _G.AlternatePowerBar_UpdatePowerType(bar)   -- give it back to the stock rules
    end
end

local function SetText(bar, cur, max)
    bar.text:SetText(cur .. " / " .. max)
end

local function MakeBar(info)
    local bar = CreateFrame("StatusBar", nil, holder)
    bar:SetSize(W, BAR_H)
    bar:SetStatusBarTexture(POWER_TEX[info.token] or "Interface\\TargetingFrame\\UI-StatusBar")
    -- DragonUI's power art is coloured already; the stock fallback needs the tint
    if not POWER_TEX[info.token] then bar:SetStatusBarColor(unpack(info.color)) end
    bar:SetMinMaxValues(0, 1)

    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetPoint("TOPLEFT", -1, 1)
    bar.bg:SetPoint("BOTTOMRIGHT", 1, -1)
    bar.bg:SetTexture(0, 0, 0, 0.75)

    bar.text = bar:CreateFontString(nil, "OVERLAY")
    bar.text:SetFont(FONT, 8, "OUTLINE")
    bar.text:SetPoint("CENTER", 0, 0)
    bar.text:SetTextColor(1, 1, 1)

    bar.info = info
    bar:EnableMouse(true)
    bar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.info.name)
        if self.info.index then
            GameTooltip:AddLine("Click to make this your main resource bar.", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if info.index then
        bar:SetScript("OnMouseUp", function(self, button)
            if button == "LeftButton" then Hero.Send("BAR " .. self.info.index) end
        end)
    end
    return bar
end

local function MakePip(i)
    local pip = CreateFrame("Frame", nil, holder)
    pip:SetSize(RUNE, RUNE)
    pip.rune = pip:CreateTexture(nil, "ARTWORK")
    pip.rune:SetAllPoints(pip)
    pip.rune:SetTexture(TEX.RUNE_TEXTURE or "Interface\\PlayerFrame\\UI-PlayerFrame-Deathknight-Blood")
    pip:EnableMouse(true)
    pip:SetScript("OnEnter", function(self)
        local ready = 0
        for _, r in ipairs(Hero.runes or {}) do if r.ready then ready = ready + 1 end end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(RUNES or "Runes")
        GameTooltip:AddLine(string.format("%d of 6 ready.", ready), 1, 1, 1)
        GameTooltip:Show()
    end)
    pip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pips[i] = pip
    return pip
end

local function Build()
    if holder then return end
    mover = addon.CreateUIFrame(W, BAR_H, "HeroResources")
    -- On the player frame, so the bars take its scale and go where it goes
    holder = CreateFrame("Frame", "DragonUI_HeroResourcesHolder", PlayerFrame or UIParent)
    local main = _G.PlayerFrameManaBar
    W = main and math.floor(main:GetWidth() + 0.5) or W
    holder:SetSize(W, BAR_H)
    -- The bars ride on the editor box while it is dragged; the drop saves the spot and re-places them.
    local startDrag = mover:GetScript("OnDragStart")
    mover:SetScript("OnDragStart", function(self, ...)
        holder:ClearAllPoints()
        holder:SetPoint("TOPLEFT", mover, "TOPLEFT", 0, 0)
        if startDrag then return startDrag(self, ...) end
    end)
    mover:HookScript("OnDragStop", PlaceMover)
    for i, info in ipairs(POOLS) do bars[i] = MakeBar(info) end
    runic = MakeBar(RUNIC)
    for i = 1, 6 do MakePip(i) end
    PlaceMover()

    if addon.RegisterEditableFrame then
        addon:RegisterEditableFrame({
            name = "heroresources",
            frame = mover,
            configPath = { "widgets", "heroresources" },
            editorVisible = Enabled,
            hasTarget = Enabled,
            resetPosition = function()
                local widgets = addon.db and addon.db.profile and addon.db.profile.widgets
                if widgets then widgets.heroresources = nil end
                PlaceMover()
            end,
            isDefaultPosition = function() return SavedPosition() == nil end,
            applyPosition = PlaceMover,
        })
    end
end

-- ---------------------------------------------------------------------------------------------------
-- Layout and values
-- ---------------------------------------------------------------------------------------------------

local function Layout()
    if not holder then return end
    if not Enabled() or (UnitHasVehicleUI and UnitHasVehicleUI("player")) then
        holder:Hide()
        return
    end

    local main = UnitPowerType("player")
    local y = 0
    for _, bar in ipairs(bars) do
        if bar.info.index ~= main then
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
            bar:Show()
            y = y + BAR_H + GAP
        else
            bar:Hide()
        end
    end

    if (Hero.runicMax or 0) > 0 and Config().runes ~= false then
        runic:ClearAllPoints()
        runic:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
        runic:Show()
        y = y + BAR_H + GAP
    else
        runic:Hide()
    end

    local runes = Config().runes ~= false and Hero.runes
    if runes then
        local x = math.floor((W - (6 * RUNE + 5 * RUNE_GAP)) / 2 + 0.5)
        for i = 1, 6 do
            local pip, r = pips[i], runes[i]
            if r then
                pip:ClearAllPoints()
                pip:SetPoint("TOPLEFT", holder, "TOPLEFT", x + (i - 1) * (RUNE + RUNE_GAP), -(y + 1))
                pip:Show()
            else
                pip:Hide()
            end
        end
        y = y + RUNE + GAP
    else
        for i = 1, 6 do pips[i]:Hide() end
    end

    local height = math.max(BAR_H, y - GAP)
    holder:SetHeight(height)
    SyncMoverSize()
    holder:Show()
end

local function UpdateValues()
    if not holder or not holder:IsShown() then return end
    for _, bar in ipairs(bars) do
        if bar:IsShown() then
            local cur = UnitPower("player", bar.info.index) or 0
            local max = UnitPowerMax("player", bar.info.index) or 0
            bar:SetMinMaxValues(0, math.max(1, max))
            bar:SetValue(cur)
            SetText(bar, cur, max)
        end
    end
    if runic:IsShown() then
        runic:SetMinMaxValues(0, math.max(1, Hero.runicMax))
        runic:SetValue(Hero.runic)
        -- the server counts runic power in tenths, as it does rage; the client shows whole points
        SetText(runic, math.floor(Hero.runic / 10), math.floor(Hero.runicMax / 10))
    end
    for i = 1, 6 do
        local pip, r = pips[i], Hero.runes and Hero.runes[i]
        if r and pip:IsShown() then
            local coords = RUNE_COORDS[(r.kind or 0) + 1] or RUNE_COORDS[1]
            pip.rune:SetTexCoord(unpack(coords))
            pip.rune:SetAlpha(r.ready and 1 or 0.35)
            pip.rune:SetDesaturated(not r.ready)
        end
    end
end

local function Refresh()
    SyncAltMana()
    if not Enabled() then
        if holder then holder:Hide() end
        return
    end
    Build()
    Layout()
    UpdateValues()
end
addon.RefreshHeroResources = Refresh

-- ---------------------------------------------------------------------------------------------------
-- The classless addon's own mini-bars: off while ours are on, so the pools are not drawn twice.
-- ---------------------------------------------------------------------------------------------------

local function ReplacingAddonBars()
    return Enabled() and Config().replace_addon_bars ~= false
end

local hookedAddon = false
local function SyncAddonBars()
    local api = _G.ClasslessWildcard_API
    if not api or not api.barsFrame then return end
    if not hookedAddon and api.UpdateBarsVisibility then
        hookedAddon = true
        hooksecurefunc(api, "UpdateBarsVisibility", function()
            if ReplacingAddonBars() then api.barsFrame:Hide() end
        end)
    end
    if ReplacingAddonBars() then
        api.barsFrame:Hide()
    elseif api.UpdateBarsVisibility then
        api.UpdateBarsVisibility()
    end
end
addon.SyncClasslessAddonBars = SyncAddonBars

-- ---------------------------------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------------------------------

Hero.On(function(what)
    if what == "hero" then SyncAddonBars() end
    Refresh()
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UNIT_DISPLAYPOWER")
events:RegisterEvent("UNIT_MAXMANA")
events:RegisterEvent("UNIT_MAXRAGE")
events:RegisterEvent("UNIT_MAXENERGY")
events:RegisterEvent("UNIT_ENTERED_VEHICLE")
events:RegisterEvent("UNIT_EXITED_VEHICLE")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_ENTERING_WORLD" then
        SyncAddonBars()
        Refresh()
    elseif unit == "player" then
        Refresh()
    end
end)

-- Pools tick several times a second (energy, mana regen); a light poll beats nine UNIT_* events.
local elapsed = 0
events:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.1 then return end
    elapsed = 0
    UpdateValues()
end)
