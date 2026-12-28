-- Data: the ninja list, account-wide. MilkshaksonNinjasDB.ninjas[key]
-- key = lower-case "name" or "name-realm" (players from another realm).
local _, ns = ...
local S = {}
ns.Store = S

local DEFAULTS = {
    warnGroup = true,     -- warn when a ninja is in your group
    tooltip = true,       -- NINJA line on the player's tooltip
    suggest = true,       -- suggest marking whoever wins by Need an item not for their class
    sound = true,
    lootAlert = true,     -- good loot you receive shows on screen
    lootQuality = 3,      -- 0 off, 2 uncommon, 3 rare, 4 epic: this rarity or better counts as good
    lootBoE = true,       -- Bind on Equip counts as good
    lootUpgrade = true,   -- an upgrade (Pawn, else item level) counts as good
    lootSeconds = 12,     -- how long each line stays
    lootAll = true,       -- every other item you loot: a small line under the cards, fading out
    rollHelper = true,    -- roll box: the group's choices + a suggestion (never rolls by itself)
    rollBoEOnly = true,   -- only for Bind on Equip items
    rollAllPass = "greed", -- suggestion when everyone else passed: greed / pass
    rollLastSec = 8,      -- seconds left: suggest with the choices so far
    diceOn = true,        -- /roll tracker: the item the leader calls and everyone's roll
    point = nil, winPoint = nil, locale = nil,
}
S.DEFAULTS = DEFAULTS

local db

function S:Init()
    MilkshaksonNinjasDB = MilkshaksonNinjasDB or {}
    db = MilkshaksonNinjasDB
    db.ninjas = db.ninjas or {}
    db.settings = db.settings or {}
    for k, v in pairs(DEFAULTS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    return db
end

function S:DB() return db end
function S:Settings() return db.settings end

-- "Name", "Name-Realm", "Name Realm" -> name, realm (realm nil = same realm / unknown)
function S.Clean(s)
    s = tostring(s or "")
    s = s:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("[%[%]<>:,;\"']", " "):gsub("^%s+", ""):gsub("%s+$", "")
    -- "Name-Realm Name" keeps the realm (realms can have spaces); else just the nick.
    if s:find("-", 1, true) then return (s:gsub("%s*%-%s*", "-")) end
    return (s:match("^(%S+)") or "")
end

function S.Split(full)
    full = S.Clean(full)
    local name, realm = full:match("^([^%-]+)%-(.+)$")
    if not name then name = full end
    return name, (realm and realm ~= "") and realm or nil
end

local function Key(name, realm)
    return (name or ""):lower() .. (realm and ("-" .. realm:lower():gsub("%s", "")) or "")
end
S.Key = Key

-- Finds a ninja by name (+ realm). Without a realm, any realm with that name matches.
function S:Find(name, realm)
    if not name or name == "" then return nil end
    local e = db.ninjas[Key(name, realm)]
    if e then return e end
    if realm then return db.ninjas[Key(name)] end
    local lname = name:lower()
    for _, n in pairs(db.ninjas) do
        if n.name and n.name:lower() == lname then return n end
    end
end

-- info = { name, realm, class, guid, reason, item, zone }
function S:Add(info)
    local key = Key(info.name, info.realm)
    local e = db.ninjas[key]
    if not e then
        e = { key = key, added = time(), items = {} }
        db.ninjas[key] = e
    end
    e.name, e.realm = info.name, info.realm or e.realm
    e.class, e.guid = info.class or e.class, info.guid or e.guid
    if info.reason and info.reason ~= "" then e.reason = info.reason end
    if info.item then
        e.items[#e.items + 1] = { link = info.item, t = time(), zone = info.zone }
        while #e.items > 10 do table.remove(e.items, 1) end
    end
    e.zone = info.zone or e.zone
    e.by = info.by or e.by
    return e
end

function S:SetReason(e, reason)
    reason = (reason or ""):gsub("^%s+", ""):gsub("%s+$", "")
    e.reason = reason ~= "" and reason or nil
end

function S:Delete(key) db.ninjas[key] = nil end

function S:List(search)
    local out = {}
    search = (search or ""):lower()
    for _, e in pairs(db.ninjas) do
        local hay = ((e.name or "") .. " " .. (e.realm or "") .. " " .. (e.reason or "")):lower()
        for _, it in ipairs(e.items or {}) do hay = hay .. " " .. ((it.link or ""):match("%[(.-)%]") or ""):lower() end
        if search == "" or hay:find(search, 1, true) then out[#out + 1] = e end
    end
    table.sort(out, function(a, b) return (a.added or 0) > (b.added or 0) end)
    return out
end
