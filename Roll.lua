-- Roll helper (suggest only — never rolls by itself): when a group loot roll
-- starts for a Bind on Equip item (option: every roll), a box shows the item,
-- each group member's choice as it comes in, and the suggestion once everyone
-- else has chosen: someone Need -> Need, else Greed (all passed -> Greed or
-- Pass, option). Need / Greed / Pass buttons on the box roll with your click.
-- Choices come from the game's loot lines (CHAT_MSG_LOOT) and its loot
-- history (C_LootHistory) when those lines are hidden in instances.
local _, ns = ...
local R = {}
ns.Roll = R

local issecret = function(v) local f = issecretvalue return f ~= nil and f(v) or false end
local function S() return ns.Store and ns.Store.DB and ns.Store:DB() and ns.Store:Settings() end
local function Plain(v) return v ~= nil and not issecret(v) end
local function ItemKey(link) return type(link) == "string" and link:match("|H(item:%d+)") or link end
-- a player name as the game writes it in a line: maybe a player link, coloured, with realm
local function Clean(n)
    if type(n) ~= "string" or n:find("|Hitem:") then return nil end
    n = n:match("|Hplayer:[^|]*|h%[?([^%]|]+)%]?|h") or n
    n = n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    n = n:match("^%s*(.-)%s*$")
    if n == "" or n:match("^%d+$") then return nil end
    return n
end
local function Short(n) return (n:match("^([^%-]+)") or n):lower() end

local NEED, GREED, DE, PASS, TRANSMOG = "need", "greed", "de", "pass", "transmog"
local ROLL_ID = { need = 1, greed = 2, de = 3, pass = 0, transmog = 4 }
local COLOR = { need = "|cff40ff40", greed = "|cffffd100", de = "|cffcc88ff", pass = "|cff999999", transmog = "|cff66ccff" }

local rolls = {}       -- rollID -> roll

---------------------------------------------------------------------------
-- Group and decision (pure, tested)
---------------------------------------------------------------------------
function R:Members()
    local out, me = {}, Plain(UnitName and UnitName("player")) and UnitName("player")
    local units = {}
    if IsInRaid and IsInRaid() then for i = 1, 40 do units[#units + 1] = "raid" .. i end
    else for i = 1, 4 do units[#units + 1] = "party" .. i end end
    for _, u in ipairs(units) do
        if UnitExists and UnitExists(u) then
            local ok, n = pcall(UnitName, u)
            if ok and Plain(n) and n ~= me then
                local _, _, file = pcall(UnitClass, u)
                local online = not (UnitIsConnected and UnitIsConnected(u) == false)
                if online then out[#out + 1] = { name = n, class = file } end
            end
        end
    end
    return out
end

-- Suggestion from the others' choices: Need if anyone needs, else Greed when
-- anyone greeds / disenchants / transmogs, else (all passed) the option.
function R.Decide(choices, allPass)
    local any = false
    for _, c in pairs(choices) do if c == NEED then return NEED end end
    for _, c in pairs(choices) do if c == GREED or c == DE or c == TRANSMOG then any = true end end
    if any then return GREED end
    return allPass or GREED
end

function R:State(r)
    local done, total = 0, #r.members
    for _, m in ipairs(r.members) do if r.choices[m.name] then done = done + 1 end end
    return done, total
end

---------------------------------------------------------------------------
-- The box
---------------------------------------------------------------------------
local MAXM = 8
local pool = {}

local function Button(parent, label, kind)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(70, 22)
    b:SetText(label)
    b.kind = kind
    b:SetScript("OnClick", function(self) R:Choose(parent.r, self.kind) end)
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetPoint("TOPLEFT", -3, 3)
    b.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    b.glow:SetColorTexture(0.2, 1, 0.2, 0.35)
    b.glow:Hide()
    return b
end

local function Box(i)
    if pool[i] then return pool[i] end
    local L = ns.L
    local f = CreateFrame("Frame", "MilkshaksonNinjasRoll" .. i, UIParent, "BackdropTemplate")
    f:SetSize(300, 120)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() pool[1]:StartMoving() end)
    f:SetScript("OnDragStop", function()
        pool[1]:StopMovingOrSizing()
        local p, _, rp, x, y = pool[1]:GetPoint(1)
        local s = S()
        if s and type(p) == "string" then s.rollPoint = { p, rp, x, y } end
    end)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0, 0, 0, 0.9)
    end
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(30, 30)
    f.icon:SetPoint("TOPLEFT", 8, -8)
    local hit = CreateFrame("Frame", nil, f)
    hit:SetAllPoints(f.icon)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function()
        if f.r and f.r.link then GameTooltip:SetOwner(hit, "ANCHOR_LEFT"); pcall(GameTooltip.SetHyperlink, GameTooltip, f.r.link); GameTooltip:Show() end
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -1)
    f.name:SetPoint("RIGHT", -30, 0)
    f.name:SetJustifyH("LEFT")
    f.time = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.time:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 8, 1)
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    x:SetSize(22, 22)
    x:SetPoint("TOPRIGHT", -2, -2)
    x:SetScript("OnClick", function() if f.r then f.r.closed = true end; R:Layout() end)
    f.lines = {}
    for k = 1, MAXM do
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", 12 + ((k - 1) % 2) * 140, -44 - math.floor((k - 1) / 2) * 14)
        l:SetWidth(136)
        l:SetJustifyH("LEFT")
        f.lines[k] = l
    end
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.hint:SetJustifyH("LEFT")
    f.need = Button(f, L.R_NEED, NEED)   -- the addon's language, not the game client's
    f.greed = Button(f, L.R_GREED, GREED)
    f.pass = Button(f, L.R_PASS, PASS)
    f.need:SetPoint("BOTTOMLEFT", 10, 8)
    f.greed:SetPoint("LEFT", f.need, "RIGHT", 6, 0)
    f.pass:SetPoint("LEFT", f.greed, "RIGHT", 6, 0)
    f.r = false
    if ns.Theme then ns.Theme:Skin(f, "window", 0); ns.Theme:Skin(f, "tree") end
    f:Hide()
    pool[i] = f
    return f
end

local function Place()
    local f = pool[1]
    if not f then return end
    f:ClearAllPoints()
    local p = S() and S().rollPoint
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -260, 60) end
end
R.Place = Place

function R:Draw(f, r)
    local L = ns.L
    f.r = r
    f.need:SetText(L.R_NEED); f.greed:SetText(L.R_GREED); f.pass:SetText(L.R_PASS)
    f.icon:SetTexture(r.texture or 134400)
    f.name:SetText(r.link or r.name or "?")
    local list = r.members
    for k, l in ipairs(f.lines) do
        local m = list[k]
        if m then
            local c = r.choices[m.name]
            local cc = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
            local nm = cc and ("|c" .. (cc.colorStr or "ffffffff") .. m.name .. "|r") or m.name
            l:SetText(nm .. ": " .. (c and (COLOR[c] .. L["R_" .. c:upper()] .. "|r") or ("|cff777777" .. L.R_WAITING .. "|r")))
            l:Show()
        else
            l:Hide()
        end
    end
    if #list > MAXM then f.lines[MAXM]:SetText(L.R_MORE:format(#list - MAXM + 1)) end
    local rowsH = math.ceil(math.min(#list, MAXM) / 2) * 14
    f.hint:ClearAllPoints()
    f.hint:SetPoint("TOPLEFT", 12, -48 - rowsH)
    f.hint:SetPoint("RIGHT", -10, 0)
    local done, total = R:State(r)
    local sug = R.Decide(r.choices, (S() or {}).rollAllPass)
    if r.mine then
        f.hint:SetText(L.R_YOU:format(COLOR[r.mine] .. L["R_" .. r.mine:upper()] .. "|r"))
    elseif total == 0 then
        f.hint:SetText(L.R_ALONE)
        sug = nil
    elseif done < total then
        f.hint:SetText(L.R_WAIT:format(done, total))
        sug = r.late and sug or nil
        if r.late then f.hint:SetText(L.R_LATE:format(done, total, COLOR[sug] .. L["R_" .. sug:upper()] .. "|r")) end
    else
        f.hint:SetText(L.R_SUGGEST:format(COLOR[sug] .. L["R_" .. sug:upper()] .. "|r"))
    end
    r.suggest = sug
    f.need:SetEnabled(r.canNeed ~= false and not r.mine)
    f.greed:SetEnabled(r.canGreed ~= false and not r.mine)
    f.pass:SetEnabled(not r.mine)
    for _, b in ipairs({ f.need, f.greed, f.pass }) do b.glow:SetShown(sug == b.kind and not r.mine) end
    f:SetHeight(48 + rowsH + 22 + 34)
end

function R:Layout()
    local list = {}
    for _, r in pairs(rolls) do if not r.closed then list[#list + 1] = r end end
    table.sort(list, function(a, b) return a.start < b.start end)
    for i = 1, math.max(#list, #pool) do
        local r = list[i]
        if r and i <= 4 then
            local f = Box(i)
            if i == 1 then Place() else f:ClearAllPoints(); f:SetPoint("TOP", pool[i - 1], "BOTTOM", 0, -4) end
            R:Draw(f, r)
            f:Show()
        elseif pool[i] then
            pool[i].r = false
            pool[i]:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
function R:Start(rollID, ms)
    local s = S()
    if not s or s.rollHelper == false then return end
    local texture, name, count, quality, bop, canNeed, canGreed
    if GetLootRollItemInfo then
        local ok
        ok, texture, name, count, quality, bop, canNeed, canGreed = pcall(GetLootRollItemInfo, rollID)
        if not ok then return end
    end
    local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
    if not Plain(link) then link = nil end
    if Plain(bop) and bop and s.rollBoEOnly ~= false then return end
    if not Plain(bop) and s.rollBoEOnly ~= false then
        -- unknown: ask the item itself (bindType 2 = Bind on Equip)
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local bind = link and select(14, get(link))
        if bind ~= 2 then return end
    end
    local now = GetTime and GetTime() or 0
    rolls[rollID] = { id = rollID, link = link, name = Plain(name) and name or nil, texture = texture, quality = quality,
        canNeed = canNeed, canGreed = canGreed, choices = {}, members = R:Members(), start = now,
        ends = now + (tonumber(ms) or 60000) / 1000 }
    R.Log({ ev = "START_LOOT_ROLL", h = tostring(rollID) .. (link and "" or " no link") .. " members=" .. #rolls[rollID].members })
    R:Layout()
end

-- a group member's choice for an item (link) — applies to the open roll(s) of that item
-- (the item link may have been missing when the roll started: then by name;
-- someone not in the list when it started is added)
function R:Seen(player, link, kind)
    if not (Plain(player) and Plain(link) and kind) then return end
    player = Clean(player)
    if not player then return end
    local key, short = ItemKey(link), Short(player)
    local me = UnitName and UnitName("player")
    if Plain(me) and Short(me) == short then return end
    local hit = false
    for _, r in pairs(rolls) do
        local same = r.link and ItemKey(r.link) == key
            or (not r.link and r.name and link:find("[" .. r.name .. "]", 1, true))
        if same then
            hit = true
            if not r.link then r.link = link end
            local found
            for _, m in ipairs(r.members) do
                if Short(m.name) == short then found = m end
            end
            if not found then
                found = { name = player:match("^([^%-]+)") or player }
                r.members[#r.members + 1] = found
            end
            if not r.choices[found.name] then r.choices[found.name] = kind end
        end
    end
    R:Layout()
    return hit
end

local CHOICE = {
    { "LOOT_ROLL_NEED", NEED }, { "LOOT_ROLL_GREED", GREED }, { "LOOT_ROLL_DISENCHANT", DE },
    { "LOOT_ROLL_TRANSMOG", TRANSMOG }, { "LOOT_ROLL_PASSED", PASS }, { "LOOT_ROLL_PASSED_AUTO", PASS },
    { "LOOT_ROLL_PASSED_AUTO_FEMALE", PASS },
}
local pats
local function Patterns()
    if pats and #pats > 0 then return pats end
    pats = {}
    for _, c in ipairs(CHOICE) do
        local f = _G[c[1]]
        if type(f) == "string" and f ~= "" then
            local pat, order = ns.Loot.Compile(f)
            pats[#pats + 1] = { pat = pat, order = order, kind = c[2], len = #f }
        end
    end
    table.sort(pats, function(a, b) return a.len > b.len end)
    return pats
end

-- Diagnostics while a roll is open: what the game sent and what was read
-- (settings.rollLog, last 40, read from SavedVariables).
local function Esc(t) return (tostring(t):gsub("|", "||")) end
local function Log(e)
    local s = S()
    if not (s and next(rolls)) then return end
    s.rollLog = s.rollLog or {}
    e.t = time and time() or 0
    e.i = IsInInstance and select(2, IsInInstance()) or nil
    table.insert(s.rollLog, e)
    while #s.rollLog > 40 do table.remove(s.rollLog, 1) end
end
R.Log = Log

function R:OnChat(text)
    if not Plain(text) then Log({ ev = "CHAT_MSG_LOOT", secret = true }); return end
    if not text:find("|Hitem:") then return end
    for _, p in ipairs(Patterns()) do
        local caps = { text:match(p.pat) }
        if #caps > 0 then
            local player, link
            for _, v in ipairs(caps) do
                if v:find("|Hitem:") then link = v else player = player or Clean(v) end
            end
            local hit = player and link and R:Seen(player, link, p.kind)
            Log({ ev = "CHAT_MSG_LOOT", text = Esc(text):sub(1, 160), m = p.kind .. " " .. tostring(player) .. (hit and "" or " (no roll)") })
            return
        end
    end
    Log({ ev = "CHAT_MSG_LOOT", text = Esc(text):sub(1, 160), m = "no match" })
end

local STATE = { [0] = NEED, [1] = NEED, [2] = TRANSMOG, [3] = GREED, [5] = PASS }
function R:FromDrop(info)
    if type(info) ~= "table" or not Plain(info.itemHyperlink) or type(info.rollInfos) ~= "table" then return end
    for _, ri in ipairs(info.rollInfos) do
        if Plain(ri.playerName) and not ri.isSelf and STATE[ri.state] then R:Seen(ri.playerName, info.itemHyperlink, STATE[ri.state]) end
    end
end

-- The loot history of the current encounter, read again while a roll is open
-- (its update events may come only at the end).
function R:PollHistory()
    local H = C_LootHistory
    if not H then return end
    local enc = R.enc
    if not enc and H.GetAllEncounterInfos then
        local ok, list = pcall(H.GetAllEncounterInfos)
        local last = ok and type(list) == "table" and list[#list]
        enc = last and Plain(last.encounterID) and last.encounterID or nil
    end
    if not (enc and H.GetSortedDropsForEncounter) then return end
    local ok, drops = pcall(H.GetSortedDropsForEncounter, enc)
    if not ok or type(drops) ~= "table" then return end
    for _, d in ipairs(drops) do
        local info = d
        if not d.rollInfos and H.GetSortedInfoForDrop then
            local ok2, i2 = pcall(H.GetSortedInfoForDrop, enc, d.lootListID)
            info = ok2 and i2 or nil
        end
        if info then R:FromDrop(info) end
    end
end

-- Your click on a button of the box (a real click: RollOnLoot is yours).
function R:Choose(r, kind)
    if not r or r.mine then return end
    if RollOnLoot then pcall(RollOnLoot, r.id, ROLL_ID[kind]) end
end

function R:Mine(rollID, choice)
    local r = rolls[rollID]
    if not r then return end
    for k, v in pairs(ROLL_ID) do if v == choice then r.mine = k end end
    r.mine = r.mine or PASS
    R:Layout()
end

function R:End(rollID)
    local r = rolls[rollID]
    if not r then return end
    r.closed = true
    rolls[rollID] = nil
    R:Layout()
end

function R:Tick()
    local now = GetTime and GetTime() or 0
    local last = tonumber((S() or {}).rollLastSec) or 8
    local any = false
    for id, r in pairs(rolls) do
        if now > r.ends + 2 then rolls[id] = nil; any = true
        else
            if not r.link and GetLootRollItemLink then
                local ok, link = pcall(GetLootRollItemLink, id)
                if ok and Plain(link) and link then r.link = link; any = true end
            end
            local left = r.ends - now
            if GetLootRollTimeLeft then
                local ok, ms = pcall(GetLootRollTimeLeft, id)
                if ok and Plain(ms) and ms > 0 then left = ms / 1000 end
            end
            r.left = left
            local late = left <= last
            if late ~= (r.late or false) then r.late = late; any = true end
        end
    end
    for _, f in ipairs(pool) do
        if f:IsShown() and f.r then f.time:SetText(ns.L.R_TIME:format(math.max(0, math.floor((f.r.left or 0) + 0.5)))) end
    end
    if any then R:Layout() end
    if next(rolls) and now >= (R.nextPoll or 0) then
        R.nextPoll = now + 1
        R:PollHistory()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "CHAT_MSG_LOOT", "LOOT_HISTORY_UPDATE_DROP",
    "LOOT_HISTORY_UPDATE_ENCOUNTER" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a, b)
    local ok, err = pcall(function()
        if event == "START_LOOT_ROLL" then R:Start(a, b)
        elseif event == "CANCEL_LOOT_ROLL" then R:End(a)
        elseif event == "CHAT_MSG_LOOT" then R:OnChat(a)
        elseif event == "LOOT_HISTORY_UPDATE_ENCOUNTER" then
            if Plain(a) then R.enc = a end
            Log({ ev = event, h = tostring(Plain(a) and a or "secret") })
            if next(rolls) then R:PollHistory() end
        elseif event == "LOOT_HISTORY_UPDATE_DROP" and next(rolls) then
            if Plain(a) then R.enc = a end
            local H = C_LootHistory
            if H and H.GetSortedInfoForDrop then
                local ok2, info = pcall(H.GetSortedInfoForDrop, a, b)
                Log({ ev = event, h = tostring(a) .. ":" .. tostring(b) .. ((ok2 and type(info) == "table")
                    and (" rolls=" .. #(info.rollInfos or {})) or " no info") })
                if ok2 then R:FromDrop(info) end
            end
        end
    end)
    if not ok then geterrorhandler()(err) end
end)
local acc = 0
ev:SetScript("OnUpdate", function(_, el)
    acc = acc + (el or 0)
    if acc < 0.25 then return end
    acc = 0
    if next(rolls) then R:Tick() end
end)
-- your own roll (the game's buttons or ours): the box shows what you chose
if hooksecurefunc and RollOnLoot then hooksecurefunc("RollOnLoot", function(id, choice) R:Mine(id, choice) end) end

function R:Test()
    local now = GetTime and GetTime() or 0
    rolls.test = { id = "test", link = "|cff1eff00|Hitem:6382::::|h[Forest Leather Belt]|h|r", texture = 132493,
        canNeed = true, canGreed = true, start = now, ends = now + 30,
        members = { { name = ns.L.TEST_P1, class = "ROGUE" }, { name = ns.L.TEST_P2, class = "MAGE" }, { name = ns.L.TEST_P3, class = "PRIEST" } },
        choices = { [ns.L.TEST_P1] = GREED } }
    local p2, p3 = ns.L.TEST_P2, ns.L.TEST_P3
    R:Layout()
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function() if rolls.test then rolls.test.choices[p2] = NEED; R:Layout() end end)
        C_Timer.After(6, function() if rolls.test then rolls.test.choices[p3] = PASS; R:Layout() end end)
    end
end
