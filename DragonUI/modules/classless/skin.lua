-- mod-classless-wildcard: the ClasslessWildcard addon's windows in DragonUI's (Forever) style, without
-- touching that addon. Off with classless.skin_windows = false (takes a /reload).
--
-- Main panel (ClasslessWildcardFrame, 950x600): its whole look is one baked image on frame.art, the only
-- region on its BACKGROUND layer (3.3.5 cannot order two regions on one layer), plus a backdrop border.
--   * frame.art keeps its job: CW.PANEL_ART becomes a white texture, tinted the Forever panel colour.
--     The addon's own RefreshPanelArt (re-run after a cinematic purges textures) re-applies it.
--   * The backdrop goes; the metal frame takes its place on BORDER, the inner frames of the three panes
--     (Abilities, Talents, My Build, where the baked outlines were) also on BORDER, and their header
--     strips on ARTWORK, under the pane titles (OVERLAY). All are regions of the panel itself,
--     anchored to empty frames, so nothing new draws over the addon's text.
--   * Title in the metal title bar, red close button where Forever windows put it.
-- Flyouts: the full-page ones (Runs, Stats, Archetypes, Help, Settings) get the same metal frame and
-- panel colour, the small ones (Rebirth, plan, share, summary, wizard, talent reroll) the diamond
-- dialog border. Buttons become red buttons, close buttons red exits, scroll bars and input boxes the
-- Forever ones. The roll reveal, the Starting Hand, the intro and the tracker keep their own art.
-- Frames the addon builds later (most flyouts are made on first use) are caught by a CreateFrame hook
-- and skinned on the next frame, after the addon has set them up.

local addon = select(2, ...)
local ForeverUI = addon.ForeverUI
local ForeverAtlas = addon.ForeverAtlas

local WHITE = "Interface\\Buttons\\WHITE8X8"

local function Config()
    local profile = addon.db and addon.db.profile
    return profile and profile.classless or {}
end

local function Panel()
    local c = ForeverUI and ForeverUI.Colors and ForeverUI.Colors.panel
    return c or { 0.1216, 0.1176, 0.1294, 0.93 }
end

-- Pane rectangles in the panel (x1, x2, top, bottom from its top-left), from the baked image's outlines
-- (1024x512 stretched to 950x600) around the addon's lists (ABIL_X 24, TAL_X 336, BUILD_X 668).
local PANES = {
    { 18, 327, 129, 536 },
    { 330, 638, 129, 536 },
    { 661, 932, 129, 536 },
}
local HEADER_TOP, HEADER_H, HEADER_SIDE = 131, 24, 4

-- ---------------------------------------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------------------------------------

local function Put(texture, name)
    local info = ForeverAtlas[name]
    if info then
        texture:SetTexture(info[1])
        texture:SetTexCoord(info[4], info[5], info[6], info[7])
    end
    return info
end

-- ForeverUI.ApplyNineSlice, but the regions belong to `owner` while they follow `anchor`: a child frame
-- would draw over the owner's own text.
local function NineSlice(owner, anchor, layoutName, layer)
    local layout = ForeverUI.ChromeLayouts[layoutName]
    local scale = layout.scale or 1
    local pieces = {}
    local function Corner(position, point)
        local spec = layout.corners[position]
        local t = owner:CreateTexture(nil, layer)
        local info = Put(t, spec[1])
        t:SetSize(info[2] * scale, info[3] * scale)
        t:SetPoint(point, anchor, point, spec[2], spec[3])
        pieces[position] = t
        return t
    end
    local tl, tr = Corner("TopLeft", "TOPLEFT"), Corner("TopRight", "TOPRIGHT")
    local bl, br = Corner("BottomLeft", "BOTTOMLEFT"), Corner("BottomRight", "BOTTOMRIGHT")
    local e = layout.edges
    local function Edge(name, a1, r1, p1, a2, r2, p2, wide)
        local t = owner:CreateTexture(nil, layer)
        local info = Put(t, name)
        if wide then t:SetWidth(info[2] * scale) else t:SetHeight(info[3] * scale) end
        t:SetPoint(a1, r1, p1)
        t:SetPoint(a2, r2, p2)
        return t
    end
    pieces.Top = Edge(e.Top, "TOPLEFT", tl, "TOPRIGHT", "TOPRIGHT", tr, "TOPLEFT")
    pieces.Bottom = Edge(e.Bottom, "BOTTOMLEFT", bl, "BOTTOMRIGHT", "BOTTOMRIGHT", br, "BOTTOMLEFT")
    pieces.Left = Edge(e.Left, "TOPLEFT", tl, "BOTTOMLEFT", "BOTTOMLEFT", bl, "TOPLEFT", true)
    pieces.Right = Edge(e.Right, "TOPRIGHT", tr, "BOTTOMRIGHT", "BOTTOMRIGHT", br, "TOPRIGHT", true)
    if layout.center then
        local c = owner:CreateTexture(nil, layer)
        Put(c, layout.center)
        c:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT", 0, 0)
        c:SetPoint("BOTTOMRIGHT", br, "TOPLEFT", 0, 0)
        pieces.Center = c
    end
    return pieces
end

local function Anchor(parent, x1, x2, top, bottom)
    local a = CreateFrame("Frame", nil, parent)
    a:SetPoint("TOPLEFT", parent, "TOPLEFT", x1, -top)
    a:SetPoint("BOTTOMRIGHT", parent, "TOPLEFT", x2, -bottom)
    return a
end

local function TextureFile(region)
    local file = region and region.GetTexture and region:GetTexture()
    return type(file) == "string" and file:lower() or ""
end

local function SkinClose(button, x, y)
    if button._cwSkinned then return end
    button._cwSkinned = true
    button:SetSize(24, 24)
    for _, v in ipairs({
        { "SetNormalTexture", "GetNormalTexture", "redbutton-exit" },
        { "SetPushedTexture", "GetPushedTexture", "redbutton-exit-pressed" },
        { "SetDisabledTexture", "GetDisabledTexture", "redbutton-exit-disabled" },
    }) do
        local info = ForeverAtlas[v[3]]
        button[v[1]](button, info[1])
        button[v[2]](button):SetTexCoord(info[4], info[5], info[6], info[7])
    end
    local hl = ForeverAtlas["redbutton-highlight"]
    button:SetHighlightTexture(hl[1], "ADD")
    button:GetHighlightTexture():SetTexCoord(hl[4], hl[5], hl[6], hl[7])
    if x then
        button:ClearAllPoints()
        button:SetPoint("TOPRIGHT", button:GetParent(), "TOPRIGHT", x, y)
    end
end

local function HasInputArt(box)
    for _, region in ipairs({ box:GetRegions() }) do
        if TextureFile(region):find("common%-input%-border") then return true end
    end
end

local PAGES

-- Buttons, close buttons, scroll bars and input boxes anywhere under `root`, except under the flyouts
-- skinned on their own (a close button moves only on its own window); safe to repeat.
local function SkinControls(root, closeX, closeY)
    for _, child in ipairs({ root:GetChildren() }) do
        local kind = child:GetObjectType()
        if kind == "Button" and not child._fuSkinned and not child._cwSkinned then
            local file = TextureFile(child:GetNormalTexture())
            if file:find("ui%-panel%-button%-up") then
                ForeverUI.SkinButton(child)
            elseif file:find("ui%-panel%-minimizebutton%-up") then
                SkinClose(child, child:GetParent() == root and closeX or nil, closeY)
            end
        elseif kind == "ScrollFrame" and not child._cwSkinned then
            child._cwSkinned = true
            ForeverUI.SkinScrollBar(child)
        elseif kind == "EditBox" and not child._cwSkinned and HasInputArt(child) then
            child._cwSkinned = true
            ForeverUI.SkinEditBox(child, { height = child:GetHeight() })
        end
        if kind ~= "Slider" and not PAGES[child:GetName() or ""] then SkinControls(child) end
    end
end

-- The addon's fill (its file, tiling and colour; `color` replaces the colour), without its border; then
-- a Forever border on BORDER.
local function Reborder(f, layoutName, color)
    local r, g, b, a = f:GetBackdropColor()
    local old = f.GetBackdrop and f:GetBackdrop()
    local inset = layoutName == "metalframe" and 0 or 7
    if not old or old.bgFile then
        f:SetBackdrop({ bgFile = old and old.bgFile or WHITE, tile = old and old.tile or false,
            tileSize = old and old.tileSize, insets = { left = inset, right = inset, top = inset, bottom = inset } })
        if color then
            f:SetBackdropColor(color[1], color[2], color[3], math.max(a or 1, 0.97))
        else
            f:SetBackdropColor(r or 0, g or 0, b or 0, a or 1)
        end
    else
        f:SetBackdrop(nil)
    end
    f._cwBorder = NineSlice(f, f, layoutName, "BORDER")
end

local function Watch(f, closeX, closeY)
    SkinControls(f, closeX, closeY)
    f:HookScript("OnShow", function(self) SkinControls(self, closeX, closeY) end)
end

-- ---------------------------------------------------------------------------------------------------
-- Frames
-- ---------------------------------------------------------------------------------------------------

local function SkinMain(f, api)
    local panel = Panel()
    -- the fill: frame.art, still the only region on BACKGROUND
    api.PANEL_ART = WHITE
    if f.art then
        f.art:SetVertexColor(panel[1], panel[2], panel[3], 1)
    end
    if api.RefreshPanelArt then api.RefreshPanelArt() end
    f:SetBackdrop(nil)
    f._cwBorder = NineSlice(f, f, "metalframe", "BORDER")
    for _, p in ipairs(PANES) do
        local a = Anchor(f, p[1], p[2], p[3], p[4])
        NineSlice(f, a, "innerframe", "BORDER")
        local strip = f:CreateTexture(nil, "ARTWORK")
        Put(strip, "options_categoryheader_1")
        strip:SetPoint("TOPLEFT", f, "TOPLEFT", p[1] + HEADER_SIDE, -HEADER_TOP)
        strip:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", p[2] - HEADER_SIDE, -(HEADER_TOP + HEADER_H))
    end
    -- the title into the metal title bar
    for _, region in ipairs({ f:GetRegions() }) do
        if region:GetObjectType() == "FontString" and region:GetText() == "Hero Advancement" then
            region:ClearAllPoints()
            region:SetPoint("TOP", f, "TOP", 0, -2)
        end
    end
    local M = ForeverUI.ChromeMetrics.window
    Watch(f, M.closeX, M.closeY)
end

-- name -> how
PAGES = {
    ClasslessWildcardRuns = "page", ClasslessWildcardStats = "page", ClasslessWildcardArchetypes = "page",
    ClasslessWildcardHelp = "page", ClasslessWildcardSettings = "page",
    ClasslessWildcardRebirth = "dialog", ClasslessWildcardArchPlan = "dialog", ClasslessWildcardShare = "dialog",
    ClasslessWildcardSummary = "dialog", ClasslessWildcardWizard = "dialog", ClasslessWildcardTalentReroll = "dialog",
    ClasslessWildcardBuildEditor = "controls",
}

local function SkinNamed(name)
    local f = _G[name]
    local how = PAGES[name]
    if not (f and how) or f._cwSkin then return end
    f._cwSkin = how
    if how == "page" then
        Reborder(f, "metalframe", Panel())
        local M = ForeverUI.ChromeMetrics.window
        Watch(f, M.closeX, M.closeY)
    elseif how == "dialog" then
        Reborder(f, "diamond")
        Watch(f)
    else
        Watch(f)
    end
end

-- ---------------------------------------------------------------------------------------------------

local started = false
local pending = {}
local later = CreateFrame("Frame")
later:Hide()
later:SetScript("OnUpdate", function(self)
    self:Hide()
    for name in pairs(pending) do
        pending[name] = nil
        SkinNamed(name)
    end
end)

local function Start()
    if started then return end
    local api = _G.ClasslessWildcard_API
    local main = _G.ClasslessWildcardFrame
    if not (api and main and ForeverUI and ForeverUI.ChromeLayouts) then return end
    if Config().skin_windows == false then return end
    started = true
    SkinMain(main, api)
    for name in pairs(PAGES) do SkinNamed(name) end
    -- the flyouts the addon builds on first use
    hooksecurefunc("CreateFrame", function(_, name)
        if name and PAGES[name] and not pending[name] then
            pending[name] = true
            later:Show()
        end
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    Start()
end)
