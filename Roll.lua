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
    n = n:gsub("^.*|HlootHistory:[^|]*|h.-|h:%s*", "")   -- "[Loot]: " before the name
    n = n:match("|Hplayer:[^|]*|h%[?([^%]|]+)%]?|h") or n
    n = n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    n = n:match("^%s*(.-)%s*$")
    if n == "" or n:match("^%d+$") then return nil end
    return n
end
-- a name to compare: without realm, lower case, without spaces (also the
-- no-break space), punctuation or control bytes (names on Forever have a space)
local function Short(n)
    -- (the no-break space first: lower() may change its bytes in some locales)
    n = (n:match("^([^%-]+)") or n):gsub("\194\160", "")
    return (n:gsub("[%s%p%c]", ""):lower())
end

R.Clean, R.Short = Clean, Short   -- (Dice.lua)

local NEED, GREED, DE, PASS, TRANSMOG = "need", "greed", "de", "pass", "transmog"
local ROLL_ID = { need = 1, greed = 2, de = 3, pass = 0, transmog = 4 }
local COLOR = { need = "|cff40ff40", greed = "|cffffd100", de = "|cffcc88ff", pass = "|cff999999", transmog = "|cff66ccff" }

local rolls = {}       -- rollID -> roll
local seq = 0
function R:Seq() seq = seq + 1; return seq end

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
                if online then out[#out + 1] = { name = n, class = file, unit = u } end
            end
        end
    end
    return out
end

-- How many others are in the group (the game's count; nil when unknown).
function R.Names(list)
    local t = {}
    for _, m in ipairs(list) do t[#t + 1] = "[" .. tostring(m.name) .. "] " .. #tostring(m.name) .. "b" end
    return table.concat(t, ", ")
end

function R:Others()
    if not GetNumGroupMembers then return nil end
    local ok, n = pcall(GetNumGroupMembers)
    if not ok or not Plain(n) or type(n) ~= "number" or n < 1 then return nil end
    return n - 1
end

-- The member of a roll a name in a loot line is about: one of the group only
-- (the list is read again when the group changed). Someone the game names but
-- who is not readable in the group is added only while the list is short of the
-- game's own count, so the box never shows more players than the group has.
function R:Member(r, player)
    local short = Short(player)
    local function Find()
        for _, m in ipairs(r.members) do if Short(m.name) == short then return m end end
        -- the game itself: is that name this group unit?
        if UnitIsUnit then
            for _, m in ipairs(r.members) do
                if m.unit then
                    local ok, same = pcall(UnitIsUnit, player, m.unit)
                    if ok and Plain(same) and same then return m end
                end
            end
        end
        -- one name the start of the other (first name only on one side), when only one fits
        local hit, n = nil, 0
        for _, m in ipairs(r.members) do
            local k = Short(m.name)
            if k ~= "" and short ~= "" and (k:sub(1, #short) == short or short:sub(1, #k) == k) then hit = m; n = n + 1 end
        end
        if n == 1 then return hit end
    end
    local m = Find()
    if m then return m end
    local fresh = R:Members()
    for _, n in ipairs(fresh) do
        local have = false
        for _, o in ipairs(r.members) do if Short(o.name) == Short(n.name) then have = true end end
        if not have then r.members[#r.members + 1] = n end
    end
    m = Find()
    if m then return m end
    local others = R:Others()
    if #fresh == 0 and others and #r.members < others then
        m = { name = player:match("^([^%-]+)") or player }
        r.members[#r.members + 1] = m
        return m
    end
    -- not matched: what the game wrote and who is in the box (settings.rollLog)
    local names = {}
    for _, o in ipairs(r.members) do names[#names + 1] = "[" .. tostring(o.name) .. "]" end
    R.Log({ ev = "NO_MEMBER", h = "[" .. tostring(player) .. "] " .. #player .. "b vs " .. table.concat(names, " ") })
    return nil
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
-- One window ("Rolls (n)") with a card per open roll: item, time bar, each
-- member's choice, the suggestion and the Need / Greed / Pass buttons.
local MAXM, MAXCARDS, CARDW = 8, 4, 320
local pool, win = {}, nil

local function Button(card, label, kind)
    local b = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    b:SetSize(84, 22)
    b:SetText(label)
    b.kind = kind
    b:SetScript("OnClick", function(self) R:Choose(card.r, self.kind) end)
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetPoint("TOPLEFT", -3, 3)
    b.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    b.glow:SetColorTexture(0.2, 1, 0.2, 0.35)
    b.glow:Hide()
    return b
end

local function Window()
    if win then return win end
    local L = ns.L
    local f = CreateFrame("Frame", "MilkshaksonNinjasRolls", UIParent, "BackdropTemplate")
    f:SetSize(CARDW + 16, 120)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint(1)
        local s = S()
        if s and type(p) == "string" then s.rollPoint = { p, rp, x, y } end
    end)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.05, 0.05, 0.07, 0.94)
    end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    x:SetSize(24, 24)
    x:SetPoint("TOPRIGHT", -3, -3)
    x:SetScript("OnClick", function() for _, r in pairs(rolls) do r.closed = true end; R:Layout() end)
    if ns.Theme and ns.Theme.Switch then
        f.switch = ns.Theme:Switch(f)
        f.switch:SetSize(18, 18)
        f.switch:SetPoint("RIGHT", x, "LEFT", -2, 0)
    end
    f.line = f:CreateTexture(nil, "ARTWORK")
    f.line:SetPoint("TOPLEFT", 8, -28)
    f.line:SetPoint("TOPRIGHT", -8, -28)
    f.line:SetHeight(1)
    f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.more:SetPoint("BOTTOM", 0, 8)
    if ns.Theme then ns.Theme:Skin(f, "window", 0); ns.Theme:Skin(f.title, "title"); ns.Theme:Skin(f.line, "accent", 0.6) end
    f:Hide()
    win = f
    R.Place()
    if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(f) end
    return f
end

local function Card(i)
    if pool[i] then return pool[i] end
    local w = Window()
    local f = CreateFrame("Frame", "MilkshaksonNinjasRoll" .. i, w, "BackdropTemplate")
    f:SetWidth(CARDW)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
        f:SetBackdropColor(0, 0, 0, 0.35)
        f:SetBackdropBorderColor(0.3, 0.3, 0.35, 0.8)
    end
    -- the item's quality as a stripe on the left
    f.stripe = f:CreateTexture(nil, "ARTWORK")
    f.stripe:SetPoint("TOPLEFT", 1, -1)
    f.stripe:SetPoint("BOTTOMLEFT", 1, 1)
    f.stripe:SetWidth(3)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(34, 34)
    f.icon:SetPoint("TOPLEFT", 10, -8)
    local hit = CreateFrame("Frame", nil, f)
    hit:SetAllPoints(f.icon)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function()
        if f.r and f.r.link then GameTooltip:SetOwner(hit, "ANCHOR_LEFT"); pcall(GameTooltip.SetHyperlink, GameTooltip, f.r.link); GameTooltip:Show() end
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -1)
    f.name:SetPoint("RIGHT", -24, 0)
    f.name:SetJustifyH("LEFT")
    f.time = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.time:SetPoint("TOPRIGHT", -8, -24)
    -- time left as a bar under the name
    f.barBg = f:CreateTexture(nil, "ARTWORK")
    f.barBg:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 8, 2)
    f.barBg:SetPoint("RIGHT", f.time, "LEFT", -6, 0)
    f.barBg:SetHeight(6)
    f.barBg:SetColorTexture(1, 1, 1, 0.08)
    f.bar = f:CreateTexture(nil, "OVERLAY")
    f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT")
    f.bar:SetPoint("BOTTOMLEFT", f.barBg, "BOTTOMLEFT")
    f.bar:SetWidth(1)
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    x:SetSize(20, 20)
    x:SetPoint("TOPRIGHT", 0, 0)
    x:SetScript("OnClick", function() if f.r then f.r.closed = true end; R:Layout() end)
    f.lines = {}
    for k = 1, MAXM do
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", 12 + ((k - 1) % 2) * 152, -50 - math.floor((k - 1) / 2) * 14)
        l:SetWidth(148)
        l:SetJustifyH("LEFT")
        f.lines[k] = l
    end
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.hint:SetJustifyH("LEFT")
    local L = ns.L
    f.need = Button(f, L.R_NEED, NEED)   -- the addon's language, not the game client's
    f.greed = Button(f, L.R_GREED, GREED)
    f.pass = Button(f, L.R_PASS, PASS)
    f.need:SetPoint("BOTTOMLEFT", 12, 8)
    f.greed:SetPoint("LEFT", f.need, "RIGHT", 6, 0)
    f.pass:SetPoint("LEFT", f.greed, "RIGHT", 6, 0)
    f.r = false
    if ns.Theme then ns.Theme:Skin(f, "tree") end
    f:Hide()
    pool[i] = f
    return f
end

local function Place()
    if not win then return end
    win:ClearAllPoints()
    local p = S() and S().rollPoint
    if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else win:SetPoint("RIGHT", UIParent, "RIGHT", -260, 60) end
end
R.Place = Place

local function Bar(f, r)
    local total = math.max(1, (r.ends or 0) - (r.start or 0))
    local k = math.max(0, math.min(1, (r.left or total) / total))
    local w = (f.barBg.GetWidth and f.barBg:GetWidth()) or 0
    if not w or w <= 0 then w = CARDW - 110 end
    f.bar:SetWidth(math.max(1, w * k))
    if k > 0.5 then f.bar:SetColorTexture(0.25, 0.85, 0.3, 0.9)
    elseif k > 0.2 then f.bar:SetColorTexture(1, 0.8, 0.1, 0.9)
    else f.bar:SetColorTexture(1, 0.25, 0.2, 0.9) end
    f.time:SetText(ns.L.R_TIME:format(math.max(0, math.floor((r.left or 0) + 0.5))))
end

function R:Draw(f, r)
    local L = ns.L
    f.r = r
    f.need:SetText(L.R_NEED); f.greed:SetText(L.R_GREED); f.pass:SetText(L.R_PASS)
    f.icon:SetTexture(r.texture or 134400)
    f.name:SetText(r.link or r.name or "?")
    local qc = r.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality]
    if qc then f.stripe:SetColorTexture(qc.r or 1, qc.g or 1, qc.b or 1, 1) else f.stripe:SetColorTexture(0.12, 1, 0, 1) end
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
    f.hint:SetPoint("TOPLEFT", 12, -54 - rowsH)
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
    f:SetHeight(54 + rowsH + 18 + 34)
    Bar(f, r)
end

function R:Layout()
    local list = {}
    for _, r in pairs(rolls) do if not r.closed then list[#list + 1] = r end end
    table.sort(list, function(a, b) return (a.seq or 0) < (b.seq or 0) end)
    if #list == 0 and not win then return end
    local w = Window()
    local y = -34
    for i = 1, math.max(#list, #pool) do
        local r = list[i]
        if r and i <= MAXCARDS then
            local f = Card(i)
            f:ClearAllPoints()
            f:SetPoint("TOP", w, "TOP", 0, y)
            R:Draw(f, r)
            f:Show()
            y = y - f:GetHeight() - 6
        elseif pool[i] then
            pool[i].r = false
            pool[i]:Hide()
        end
    end
    local extra = #list - MAXCARDS
    w.more:SetText(extra > 0 and ns.L.R_MORE:format(extra) or "")
    w.title:SetText(ns.L.R_TITLE:format(#list))
    w:SetHeight(-y + (extra > 0 and 18 or 2))
    w:SetShown(#list > 0)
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
    if not next(rolls) then R.enc = nil end   -- a new loot: the encounter of the last one is over
    rolls[rollID] = { id = rollID, link = link, name = Plain(name) and name or nil, texture = texture, quality = quality,
        canNeed = canNeed, canGreed = canGreed, choices = {}, members = R:Members(), start = now, seq = R:Seq(),
        ends = now + (tonumber(ms) or 60000) / 1000 }
    R.Log({ ev = "START_LOOT_ROLL", h = tostring(rollID) .. (link and "" or " no link") .. " members=" .. #rolls[rollID].members .. " " .. R.Names(rolls[rollID].members) })
    R:Layout()
end

-- a group member's choice for an item (link) in one roll. With several rolls
-- open, the game's drop id (the |HlootHistory:id| of the line, the lootListID
-- of the history) ties the line to its roll: the first line of a drop goes to
-- the oldest open roll of that item still without a drop id (and without this
-- player's choice), later lines of that drop to that roll only.
-- (the item link may have been missing when the roll started: then by name)
local function IsMe(player)
    local short = Short(player)
    if type(YOU) == "string" and Short(YOU) == short then return true end   -- "You" / "Você" lines
    local me = UnitName and UnitName("player")
    return Plain(me) and Short(me) == short
end

function R:Target(link, drop, player)
    local key = ItemKey(link)
    if drop then
        for _, r in pairs(rolls) do if r.drop == drop then return r end end
    end
    local best
    for _, r in pairs(rolls) do
        local same = r.link and ItemKey(r.link) == key
            or (not r.link and r.name and link:find("[" .. r.name .. "]", 1, true))
        if same and not (drop and r.drop) then
            local m = player and R:Member(r, player)
            local free = not (m and r.choices[m.name])
            local better = not best or (free and not best.free) or (free == best.free and (r.seq or 0) < (best.r.seq or 0))
            if better then best = { r = r, free = free } end
        end
    end
    return best and best.r
end

function R:Seen(player, link, kind, drop)
    if not (Plain(player) and Plain(link) and kind) then return end
    player = Clean(player)
    if not player or IsMe(player) then return end
    local r = R:Target(link, drop, player)
    if not r then return false end
    if not r.link then r.link = link end
    if drop and not r.drop then r.drop = drop end
    local m = R:Member(r, player)
    if m and not r.choices[m.name] then r.choices[m.name] = kind end
    R:Layout()
    return m ~= nil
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
            local drop = tonumber(text:match("|HlootHistory:(%d+)"))
            local hit = player and link and R:Seen(player, link, p.kind, drop)
            Log({ ev = "CHAT_MSG_LOOT", text = Esc(text):sub(1, 160), m = p.kind .. " " .. tostring(player) .. (hit and "" or " (no roll)") })
            return
        end
    end
    Log({ ev = "CHAT_MSG_LOOT", text = Esc(text):sub(1, 160), m = "no match" })
end

local STATE = { [0] = NEED, [1] = NEED, [2] = TRANSMOG, [3] = GREED, [5] = PASS }
function R:FromDrop(info)
    if type(info) ~= "table" or not Plain(info.itemHyperlink) or type(info.rollInfos) ~= "table" then return end
    local drop = Plain(info.lootListID) and tonumber(info.lootListID) or nil
    local known = false
    if drop then for _, r in pairs(rolls) do if r.drop == drop then known = true end end end
    -- a finished drop (won / all passed) of an earlier roll is not one of the open rolls
    if not known and (info.winner or info.allPassed) then return end
    for _, ri in ipairs(info.rollInfos) do
        if Plain(ri.playerName) and not ri.isSelf and STATE[ri.state] then R:Seen(ri.playerName, info.itemHyperlink, STATE[ri.state], drop) end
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
        if info then
            if info.lootListID == nil and Plain(d.lootListID) then info.lootListID = d.lootListID end
            R:FromDrop(info)
        end
    end
end

-- Your click on a button of the box (a real click: RollOnLoot is yours).
function R:Choose(r, kind)
    if not r or r.mine then return end
    if r.test then r.mine = kind; R:Layout(); return end   -- a test roll: nothing to send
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
        if f:IsShown() and f.r then Bar(f, f.r) end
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
                if ok2 and type(info) == "table" then
                    if info.lootListID == nil and Plain(b) then info.lootListID = b end
                    R:FromDrop(info)
                end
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

-- Several rolls at once, as in a group of 5 (you + 4): three items (two of them
-- the same item), each member's choice arriving at its own time, per item.
-- Names of the items come from the game by ID (client language).
local TEST_ITEMS = { { 6382, 132493 }, { 6382, 132493 }, { 15426, 132539 } }
function R:TestMany()
    local L = ns.L
    local now = GetTime and GetTime() or 0
    for id, r in pairs(rolls) do if r.test then rolls[id] = nil end end
    local who = { { name = L.TEST_P1, class = "ROGUE" }, { name = L.TEST_P2, class = "MAGE" },
        { name = L.TEST_P3, class = "PRIEST" }, { name = L.TEST_P4, class = "WARRIOR" } }
    -- per item: { member, choice, seconds after start }
    local plan = {
        { { 1, GREED, 1 }, { 2, GREED, 2 }, { 3, PASS, 4 }, { 4, GREED, 6 } },
        { { 2, NEED, 2 }, { 1, PASS, 3 }, { 4, GREED, 5 }, { 3, GREED, 8 } },
        { { 3, PASS, 1 }, { 4, PASS, 3 }, { 1, PASS, 5 } },   -- one never chooses: time runs out
    }
    for i, it in ipairs(TEST_ITEMS) do
        local item = it[1]
        local link = GetItemInfo and select(2, GetItemInfo(item))
        if not Plain(link) or not link then
            local nm = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
            link = "|cff1eff00|Hitem:" .. item .. "::::|h[" .. (Plain(nm) and nm or ("#" .. item)) .. "]|h|r"
        end
        local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)) or it[2]
        local members = {}
        for k, m in ipairs(who) do members[k] = { name = m.name, class = m.class } end
        local key = "test" .. i
        rolls[key] = { id = key, test = true, link = link, texture = icon, quality = 2, canNeed = true, canGreed = true,
            start = now, seq = R:Seq(), ends = now + 20 + i * 5, members = members, choices = {} }
        if C_Timer and C_Timer.After then
            for _, p in ipairs(plan[i]) do
                C_Timer.After(p[3], function()
                    local r = rolls[key]
                    if r then r.choices[who[p[1]].name] = p[2]; R:Layout() end
                end)
            end
        end
    end
    R:Layout()
end

function R:Test()
    local now = GetTime and GetTime() or 0
    rolls.test = { id = "test", test = true, link = "|cff1eff00|Hitem:6382::::|h[Forest Leather Belt]|h|r", texture = 132493,
        canNeed = true, canGreed = true, start = now, seq = R:Seq(), ends = now + 30,
        members = { { name = ns.L.TEST_P1, class = "ROGUE" }, { name = ns.L.TEST_P2, class = "MAGE" }, { name = ns.L.TEST_P3, class = "PRIEST" } },
        choices = { [ns.L.TEST_P1] = GREED } }
    local p2, p3 = ns.L.TEST_P2, ns.L.TEST_P3
    R:Layout()
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function() if rolls.test then rolls.test.choices[p2] = NEED; R:Layout() end end)
        C_Timer.After(6, function() if rolls.test then rolls.test.choices[p3] = PASS; R:Layout() end end)
    end
end
