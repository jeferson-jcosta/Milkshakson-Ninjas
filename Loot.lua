-- Loot watch: who won an item by Need that their class can't use.
-- From the game's loot messages (CHAT_MSG_LOOT, read with the game's own
-- format strings) and the item's "Classes:" tooltip line (C_TooltipInfo).
local _, ns = ...
local Lw = {}
ns.Loot = Lw

local function issecret(v) local f = issecretvalue return f ~= nil and f(v) or false end

local FORMATS = {
    { "LOOT_ROLL_WON_NO_SPAM_NEED", "won", "need", { "player", "roll", "item" } },
    { "LOOT_ROLL_WON_NO_SPAM_GREED", "won", "greed", { "player", "roll", "item" } },
    { "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "roll", "need", { "roll", "item", "player" } },
    { "LOOT_ROLL_ROLLED_NEED", "roll", "need", { "roll", "item", "player" } },
    { "LOOT_ROLL_ROLLED_GREED", "roll", "greed", { "roll", "item", "player" } },
    { "LOOT_ROLL_NEED", "choice", "need", { "player", "item" } },
    { "LOOT_ROLL_GREED", "choice", "greed", { "player", "item" } },
    { "LOOT_ROLL_WON", "won", nil, { "player", "item" } },
}

local function Compile(fmt)
    local order, n = {}, 0
    local p = fmt:gsub("%%(%d?)%$?([sd])", function(pos, kind)
        n = n + 1
        order[#order + 1] = tonumber(pos) or n
        return kind == "d" and "\2" or "\1"
    end)
    p = p:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("\1", "(.-)"):gsub("\2", "(%%d+)")
    return "^" .. p .. "$", order
end
Lw.Compile = Compile

local compiled
local function Patterns()
    if compiled then return compiled end
    compiled = {}
    for _, f in ipairs(FORMATS) do
        local fmt = _G[f[1]]
        if type(fmt) == "string" and fmt ~= "" then
            local pat, order = Compile(fmt)
            compiled[#compiled + 1] = { pat = pat, order = order, what = f[2], kind = f[3], roles = f[4], len = #fmt }
        end
    end
    table.sort(compiled, function(a, b) return a.len > b.len end)
    return compiled
end

function Lw:Parse(text)
    if type(text) ~= "string" or issecret(text) or not text:find("|Hitem:") then return nil end
    for _, c in ipairs(Patterns()) do
        local caps = { text:match(c.pat) }
        if #caps > 0 then
            local r = { what = c.what, kind = c.kind }
            for i, v in ipairs(caps) do
                local role = c.roles[c.order[i]]
                if role then r[role] = v end
            end
            if r.item and r.item:find("|Hitem:") and r.player then return r end
        end
    end
end

-- Class names allowed by the item ("Classes: Mage"), or nil when any class.
function Lw:ItemClasses(link)
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    local fmt = ITEM_CLASSES_ALLOWED or "Classes: %s"
    local pat = "^" .. fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)"):gsub("%%s", "(.+)") .. "$"
    for _, line in ipairs(data.lines) do
        local t = line.leftText
        if type(t) == "string" and not issecret(t) then
            local list = t:match(pat)
            if list then
                local out = {}
                for c in list:gmatch("[^,]+") do out[#out + 1] = c:gsub("^%s+", ""):gsub("%s+$", "") end
                return out
            end
        end
    end
end

-- The group member with this chat name: unit, localized class, class file.
function Lw:Member(name)
    local short = (name or ""):match("^([^%-]+)") or name
    local units = { "player" }
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do units[#units + 1] = "raid" .. i end
    else
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    for _, u in ipairs(units) do
        local ok, n = pcall(UnitName, u)
        if ok and n and not issecret(n) and (n == name or n == short or n:lower() == (short or ""):lower()) then
            local _, lclass, file = pcall(UnitClass, u)
            return u, lclass, file
        end
    end
end

local needed = {}    -- item link -> { [player] = true } (chose / rolled Need)

-- Returns a suggestion { player, class, item, classes } when the winner took by
-- Need an item his class can't use.
function Lw:OnLoot(text)
    local r = Lw:Parse(text)
    if not r then return nil end
    if r.kind == "need" and (r.what == "choice" or r.what == "roll") then
        needed[r.item] = needed[r.item] or {}
        needed[r.item][r.player] = true
        return nil
    end
    if r.what ~= "won" then return nil end
    local byNeed = r.kind == "need" or (needed[r.item] and needed[r.item][r.player])
    needed[r.item] = nil
    if not byNeed then return nil end
    local classes = Lw:ItemClasses(r.item)
    if not classes or #classes == 0 then return nil end
    local unit, lclass, file = Lw:Member(r.player)
    if not lclass then return nil end
    for _, c in ipairs(classes) do
        if c == lclass then return nil end
    end
    return { player = r.player, class = file, lclass = lclass, item = r.item, classes = table.concat(classes, ", "), unit = unit }
end

-- Same check from the game's loot history (C_LootHistory), which keeps working
-- when the loot chat lines are hidden (secret) inside instances.
local seen = {}
local function Plain(v) return v ~= nil and not issecret(v) end
function Lw:FromDrop(info, id)
    if type(info) ~= "table" or not Plain(info.itemHyperlink) then return nil end
    local w = info.winner
    if type(w) ~= "table" or not Plain(w.playerName) or (w.state ~= 0 and w.state ~= 1) then return nil end
    if id then
        if seen[id] then return nil end
        seen[id] = true
    end
    local item = info.itemHyperlink
    local classes = Lw:ItemClasses(item)
    if not classes or #classes == 0 then return nil end
    local unit, lclass, file = Lw:Member(w.playerName)
    file = file or (Plain(w.playerClass) and w.playerClass) or nil
    if not lclass and file then
        lclass = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[file]) or nil
    end
    if not lclass then return nil end
    local female = LOCALIZED_CLASS_NAMES_FEMALE and file and LOCALIZED_CLASS_NAMES_FEMALE[file]
    for _, c in ipairs(classes) do
        if c == lclass or c == female then return nil end
    end
    return { player = w.playerName, class = file, lclass = lclass, item = item, classes = table.concat(classes, ", "), unit = unit }
end

-- Don't suggest twice when both the chat line and the history report the same win.
local recent = {}
function Lw:Once(s)
    local k = (s.player or "") .. "|" .. (s.item or "")
    local now = time()
    if recent[k] and now - recent[k] < 600 then return false end
    recent[k] = now
    return true
end
