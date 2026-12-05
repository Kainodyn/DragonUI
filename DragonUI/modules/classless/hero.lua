-- mod-classless-wildcard support: is the player a Hero, and what does the server say about its pools.
--
-- A Hero is a classless character. To every addon it is a Paladin (the chassis class), so anything
-- DragonUI decides by class token is wrong for it. The server talks to its own addon over the "CWCL"
-- addon channel, whispered to the player; we read the same whispers so DragonUI does not depend on the
-- ClasslessWildcard addon's load order or internals:
--   S|mode|ae|te|pity|chance|scrolls|level|deadline|rebirth|cost|rerolls|universal|...
--      field 13 (universal) is 1 for a Hero and 0 for an exempt account (playerbots): the one test the
--      classless addon itself trusts for "this character carries every pool".
--   RU|<runic>|<maxRunic>|<type>,<ready> x6
--      sent while the Hero owns a rune or runic power ability; "RU|0|0" when it no longer does.
-- Nothing here does anything on a realm without the module: IsHero() stays false.

local addon = select(2, ...)

local PREFIX = "CWCL"

local Hero = {
    hero = false,      -- a Hero, per the server
    known = false,     -- an S message has arrived this session
    mode = 255,        -- 0 Classless, 1 Wildcard, 255 not chosen
    runes = nil,       -- { { kind = 1-4, ready = bool } x6 } while the Hero owns rune abilities
    runic = 0,
    runicMax = 0,
}
addon.Classless = Hero

local listeners = {}

-- fn(what): what is "hero" (IsHero changed or became known) or "runes" (RU arrived)
function Hero.On(fn)
    listeners[#listeners + 1] = fn
end

local function Fire(what)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what)
        if not ok and addon.Print then addon:Print("Classless: " .. tostring(err)) end
    end
end

function Hero.IsHero()
    return Hero.hero
end

-- Sends a request to the module, as the classless addon does (e.g. "BAR 1" makes rage the main bar).
function Hero.Send(msg)
    SendAddonMessage(PREFIX, msg, "WHISPER", UnitName("player"))
end

-- The client patch lowers the client's copy of every talent-reducible cost to the least any build could
-- pay, so IsUsableAction/IsUsableSpell call a button ready below its real cost (Heroic Strike at 12 rage
-- for a Hero without the talent). The classless addon holds the server's true cost for every owned spell
-- (spellFix, keyed by "name|rank" in spellFixByName, in display units). True when the player cannot pay it.
function Hero.ShortOfPowerForSpell(name, rank)
    local api = _G.ClasslessWildcard_API
    local byName, fixes = api and api.spellFixByName, api and api.spellFix
    if not name or not byName or not fixes then return false end
    local id = byName[name .. "|" .. (rank or "")]
    local fix = id and fixes[id]
    if not fix or not fix.cost or fix.cost <= 0 then return false end
    local powerType = select(6, GetSpellInfo(id))
    if type(powerType) ~= "number" or powerType < 0 then return false end
    return UnitPower("player", powerType) < fix.cost
end

-- The same for an action slot: a spell, or a macro that casts one.
function Hero.ShortOfPower(action)
    if not Hero.hero or not action then return false end
    local kind, slot = GetActionInfo(action)
    if not slot or slot == 0 then return false end
    if kind == "spell" then
        return Hero.ShortOfPowerForSpell(GetSpellName(slot, BOOKTYPE_SPELL))
    elseif kind == "macro" then
        return Hero.ShortOfPowerForSpell(GetMacroSpell(slot))
    end
    return false
end

-- The Hero Advancement panel, when the classless addon is loaded. True when it handled the request.
function Hero.TogglePanel()
    if not Hero.hero then return false end
    if type(_G.ClasslessWildcard_TogglePanel) == "function" then
        _G.ClasslessWildcard_TogglePanel()
        return true
    end
    return false
end

-- Pipes split with empty fields kept: "a||b" is three fields.
local function Split(msg)
    local out, start = {}, 1
    while true do
        local bar = string.find(msg, "|", start, true)
        if not bar then
            out[#out + 1] = string.sub(msg, start)
            return out
        end
        out[#out + 1] = string.sub(msg, start, bar - 1)
        start = bar + 1
    end
end

local function SetHero(isHero)
    local changed = (Hero.hero ~= isHero) or not Hero.known
    Hero.hero = isHero
    Hero.known = true
    if changed then Fire("hero") end
end

local function Handle(msg)
    local p = Split(msg)
    local kind = p[1]
    if kind == "S" then
        Hero.mode = tonumber(p[2]) or 255
        SetHero(tonumber(p[13]) == 1)
    elseif kind == "RU" then
        Hero.runic = tonumber(p[2]) or 0
        Hero.runicMax = tonumber(p[3]) or 0
        local list = {}
        for i = 1, 6 do
            local field = p[3 + i]
            -- not `field and string.match(...)`: `and` keeps only the first of match's two results
            if field then
                local k, r = string.match(field, "^(%d+),(%d+)$")
                if k then list[i] = { kind = tonumber(k), ready = r == "1" } end
            end
        end
        Hero.runes = next(list) and list or nil
        Fire("runes")
    end
end

-- The classless addon may have read the first S before we were listening (a /reload keeps its state).
local function AdoptAddonState()
    local api = _G.ClasslessWildcard_API
    local s = api and api.state
    if not s or Hero.known then return end
    if s.universalResources == 1 then
        Hero.mode = s.mode or 255
        Hero.runes = s.runes
        Hero.runic, Hero.runicMax = s.runic or 0, s.runicMax or 0
        SetHero(true)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, prefix, msg, _, sender)
    if event == "CHAT_MSG_ADDON" then
        if prefix == PREFIX and sender == UnitName("player") and msg then Handle(msg) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        AdoptAddonState()
        -- Without the classless addon nobody says HELLO, and the server only answers one.
        if not _G.ClasslessWildcard_API and not Hero.known then
            Hero.Send("HELLO")
        end
    end
end)
