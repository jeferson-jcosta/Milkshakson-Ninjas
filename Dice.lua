-- /roll tracker: the raid leader says "roll for [item]" and people type /roll.
-- A small window shows the item and everyone's roll, highest first. Only reads
-- the chat (never rolls, never writes): the item comes from the leader's line,
-- the results from the game's own line (RANDOM_ROLL_RESULT, CHAT_MSG_SYSTEM),
-- so nobody can fake one. Lines the game hides (secret, in combat) are skipped.
local _, ns = ...
local D = {}
ns.Dice = D

local issecret = function(v) local f = issecretvalue return f ~= nil and f(v) or false end
local function Plain(v) return v ~= nil and not issecret(v) end
local function S() return ns.Store and ns.Store.DB and ns.Store:DB() and ns.Store:Settings() end
local function Now() return GetTime and GetTime() or 0 end

local SAME = 120        -- the same item said again within this time: the same roll (reminder)
local QUIET = 60        -- no news for this long: a linked item may start a new roll
local WAIT = 180        -- a linked item waits this long for the first /roll
local IDLE = 120        -- the window hides after this long without news
local KEEP = 10         -- rolls kept for the arrows
local ROWS = 10

local list, at = {}, 0  -- sessions (oldest first), the one on screen
local pending           -- item linked by the leader without saying "roll"
local win

---------------------------------------------------------------------------
-- Who
---------------------------------------------------------------------------
-- { name, class } of a group member; nil + true when some names are hidden
local function Units()
    local t = { "player" }
    if IsInRaid and IsInRaid() then for i = 1, 40 do t[#t + 1] = "raid" .. i end
    else for i = 1, 4 do t[#t + 1] = "party" .. i end end
    return t
end

-- On Forever a name has two words. UnitName may give them in two values (the
-- second where other clients give the realm) or only the first one, while the
-- chat always writes both: "Granny" in the group is "Granny Spanks" in the line.
local function Group()
    local t, hidden = {}, false
    for _, u in ipairs(Units()) do
        local ok, n, second = pcall(UnitName, u)
        local again = false     -- you are also one of the raid units
        if u ~= "player" and UnitIsUnit then
            local ok3, same = pcall(UnitIsUnit, u, "player")
            again = ok3 and Plain(same) and same == true
        end
        if ok and n ~= nil and not again then
            if issecret(n) then hidden = true
            elseif type(n) == "string" and n ~= "" then
                local ok2, _, class = pcall(UnitClass, u)
                local full = Plain(second) and type(second) == "string" and second ~= "" and (n .. " " .. second) or nil
                t[#t + 1] = { name = n, full = full, class = ok2 and Plain(class) and class or nil, unit = u }
            end
        end
    end
    return t, hidden
end

-- The group member with this name; nil + true when some names are hidden
local function Member(name)
    local Short = ns.Roll.Short
    name = name:gsub("\194\160", " ")
    local short = Short(name)
    local group, hidden = Group()
    if short == "" then return nil, hidden end
    for _, m in ipairs(group) do
        if Short(m.name) == short or (m.full and Short(m.full) == short) then return m end
    end
    if UnitIsUnit then
        for _, m in ipairs(group) do
            local ok, same = pcall(UnitIsUnit, name, m.unit)
            if ok and Plain(same) and same == true then return m end
        end
    end
    -- only the first name on one side: whole words, so "Ana" is not "Anabel Lee"
    local first, hit, many = Short(name:match("^(%S+)") or name), nil, false
    for _, m in ipairs(group) do
        if not (m.full and name:find("%s")) and Short(m.name:match("^(%S+)") or m.name) == first
            and not (m.name:find("%s") and name:find("%s")) then
            if hit then many = true end
            hit = hit or m
        end
    end
    -- two people with that first name: in the group, but which one is not known
    if many then return { name = name } end
    return hit, hidden
end

local function IsBoss(unit)
    if not unit then return false end
    for _, f in ipairs({ UnitIsGroupLeader, UnitIsGroupAssistant }) do
        if type(f) == "function" then
            local ok, v = pcall(f, unit)
            if ok and Plain(v) and v then return true end
        end
    end
    return false
end

---------------------------------------------------------------------------
-- "Name rolls 73 (1-100)" -> name, 73, 1, 100
---------------------------------------------------------------------------
local fmt, pat, order
local function Result(text)
    if fmt ~= RANDOM_ROLL_RESULT then
        fmt, pat = RANDOM_ROLL_RESULT, nil
        if type(fmt) == "string" and fmt ~= "" then
            pat, order = ns.Loot.Compile((fmt:gsub("|3%-%d+%((.-)%)", "%1")))   -- (grammar mark around the name)
        end
    end
    if pat then
        local caps = { text:match(pat) }
        if #caps == 4 then
            local r = {}
            for i, v in ipairs(caps) do r[order[i]] = v end
            if tonumber(r[2]) and tonumber(r[3]) and tonumber(r[4]) then
                return r[1], tonumber(r[2]), tonumber(r[3]), tonumber(r[4])
            end
        end
    end
    -- the sentence has grammar marks on some clients: the numbers, and the group member it starts with
    local v, lo, hi = text:match("(%d+)%D*%((%d+)%s*%-%s*(%d+)%)%D*$")
    if not v then return nil end
    for _, m in ipairs((Group())) do
        for _, n in ipairs({ m.full or m.name, m.name }) do
            if text:sub(1, #n + 1) == n .. " " then return n, tonumber(v), tonumber(lo), tonumber(hi) end
        end
    end
end
D.Result = Result

---------------------------------------------------------------------------
-- The leader's line
---------------------------------------------------------------------------
local WON = { won = true, win = true, wins = true, winner = true, grats = true, gratz = true, gz = true, congrats = true,
    ganhou = true, venceu = true, vencedor = true, levou = true, leva = true, ["parabéns"] = true, parabens = true }
local AGAIN = { reroll = true, tie = true, empate = true, desempate = true }

-- "start" (says roll), "again" (tie / reroll), "won", "bare" (only links), "link" (anything else)
local function Kind(text)
    local rest = text:gsub("|c[^|]*|H.-|h.-|h|r", " "):gsub("|H.-|h.-|h", " "):gsub("|T.-|t", " ")
    local low = rest:lower():gsub("re%-roll", "reroll")
    local say, again, bare = false, false, true
    for w in low:gmatch("[^%s%p%d]+") do
        bare = false
        if WON[w] then return "won" end
        if AGAIN[w] then again = true end
        if w:find("^rol[lae]") or w == "dado" or w == "dados" or w == "random" or w == "rnd" then say = true end
    end
    -- "[item] MS > OS" (upper case only: "os" is a Portuguese word)
    if rest:find("%f[%a]MS%f[%A]") or rest:find("%f[%a]OS%f[%A]") then say = true end
    return again and "again" or say and "start" or bare and "bare" or "link"
end
D.Kind = Kind

local function Links(text)
    local t = {}
    for l in text:gmatch("|Hitem:[^|]*|h%[.-%]|h") do t[#t + 1] = l end
    return t
end

local function Key(links)
    local t = {}
    for i, l in ipairs(links) do t[i] = l:match("item:(%d+)") or l end
    return table.concat(t, ",")
end

-- What was read and why it was not used (settings.diceLog, last 40, from SavedVariables)
local function Log(what, text)
    local s = S()
    if not s then return end
    s.diceLog = type(s.diceLog) == "table" and s.diceLog or {}
    table.insert(s.diceLog, { t = time and time() or 0, what = what, text = Plain(text) and tostring(text):gsub("|", "||"):sub(1, 160) or "(hidden)" })
    while #s.diceLog > 40 do table.remove(s.diceLog, 1) end
end

-- A potion or food in a warning with other words ("use [potion]") is not loot
local function Consumable(link)
    local get = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not get then return false end
    local ok, _, _, _, _, _, class = pcall(get, link)
    return ok and class == 0
end

local function Start(e)
    pending = nil
    list[#list + 1] = { links = e.links, key = e.key, by = e.by, start = Now(), last = Now(), rolls = {} }
    while #list > KEEP do table.remove(list, 1) end
    at = #list
    D.closed = false
    D:Draw(true)
end

function D:OnSay(event, text, sender)
    local s = S()
    if not s or s.diceOn == false then return end
    if issecret(text) then
        if event == "CHAT_MSG_RAID_WARNING" then Log("warning hidden") end
        return
    end
    if type(text) ~= "string" or not text:find("|Hitem:", 1, true) then return end
    sender = Plain(sender) and type(sender) == "string" and ns.Roll.Clean(sender) or nil
    local lead = event == "CHAT_MSG_RAID_WARNING" or event:find("LEADER$") ~= nil
    if not lead then
        local m = sender and Member(sender)
        lead = m and IsBoss(m.unit) or false
        -- small group: anyone may call the roll; a raid: the leader / assistants only
        if not lead and IsInRaid and IsInRaid() then return end
    end
    local links = Links(text)
    if #links == 0 then return end
    local kind, cur = Kind(text), list[#list]
    local e = { links = links, key = Key(links), by = sender, t = Now() }
    if kind == "won" then
        if cur and not cur.done and cur.key == e.key then cur.done = true; D:Draw() end
        return
    end
    if kind == "again" then Start(e); return end
    if cur and not cur.done and cur.key == e.key and Now() - cur.last < SAME then return end
    if kind == "start" then Start(e); return end
    -- a raid warning with one item is a roll, also without the word
    if event == "CHAT_MSG_RAID_WARNING" and #links == 1 and (kind == "bare" or not Consumable(links[1])) then Start(e); return end
    -- other lines with an item and no "roll": it opens only if someone rolls after it
    if lead then e.sure = kind == "bare" and #links == 1; pending = e end
end

function D:OnRoll(text)
    local s = S()
    if not s or s.diceOn == false then return end
    if issecret(text) then
        local e = list[#list]
        if e and not e.done and Now() - e.last < SAME then Log("system line hidden") end
        return
    end
    if type(text) ~= "string" or not text:find("%(%d+%s*%-%s*%d+%)") then return end
    local name, value, lo, hi = Result(text)
    name = name and ns.Roll.Clean(name)
    if not name then Log("roll not read", text); return end
    local m, hidden = Member(name)
    if not m and not hidden then Log("not in the group", text); return end      -- someone nearby
    local cur = list[#list]
    if pending and Now() - pending.t > WAIT then pending = nil end
    if pending and (pending.sure or not cur or cur.done or Now() - cur.last > QUIET) then
        Start(pending)
        cur = list[#list]
    end
    if not cur or cur.done or Now() - cur.last > WAIT then return end   -- a /roll about no item
    local short = ns.Roll.Short(name)
    cur.last = Now()
    for _, r in ipairs(cur.rolls) do
        if r.short == short then r.extra = (r.extra or 0) + 1; D:Draw(); return end   -- only the first counts
    end
    local mine = m and m.unit == "player"      -- ("player" is the first of the group list)
    cur.rolls[#cur.rolls + 1] = { name = name:match("^([^%-]+)") or name, short = short, class = m and m.class, value = value, lo = lo, hi = hi,
        n = #cur.rolls + 1, me = mine or false }
    -- 1-100 first, then the other ranges (1-99 = off spec in many raids), highest first
    table.sort(cur.rolls, function(a, b)
        local fa, fb = a.lo == 1 and a.hi == 100, b.lo == 1 and b.hi == 100
        if fa ~= fb then return fa end
        if a.hi ~= b.hi then return a.hi > b.hi end
        if a.lo ~= b.lo then return a.lo < b.lo end
        if a.value ~= b.value then return a.value > b.value end
        return a.n < b.n
    end)
    D:Draw()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
function D.Place()
    if not win then return end
    win:ClearAllPoints()
    local p = S() and S().dicePoint
    if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else win:SetPoint("LEFT", UIParent, "LEFT", 260, 60) end
end

local function Arrow(f, dir, name)
    local b = CreateFrame("Button", "MilkshaksonNinjasDice" .. name, f)
    b:SetSize(20, 20)
    b:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. name .. "Page-Up")
    b:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. name .. "Page-Disabled")
    b:SetScript("OnClick", function() at = math.max(1, math.min(#list, at + dir)); D:Draw() end)
    return b
end

local function Window()
    if win then return win end
    local f = CreateFrame("Frame", "MilkshaksonNinjasDice", UIParent, "BackdropTemplate")
    f:SetSize(270, 120)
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
        if s and type(p) == "string" then s.dicePoint = { p, rp, x, y } end
    end)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.05, 0.05, 0.07, 0.94)
    end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    local x = CreateFrame("Button", "MilkshaksonNinjasDiceClose", f, "UIPanelCloseButton")
    x:SetSize(24, 24)
    x:SetPoint("TOPRIGHT", -3, -3)
    x:SetScript("OnClick", function() D.closed = true; f:Hide() end)   -- (until the next item)
    local gear = CreateFrame("Button", nil, f)
    gear:SetSize(16, 16)
    gear:SetPoint("RIGHT", x, "LEFT", -2, 0)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    gear:SetScript("OnClick", function() ns:OpenOptions() end)
    if ns.Theme and ns.Theme.Switch then
        f.switch = ns.Theme:Switch(f)
        f.switch:SetSize(18, 18)
        f.switch:SetPoint("RIGHT", gear, "LEFT", -6, 0)
    end
    f.line = f:CreateTexture(nil, "ARTWORK")
    f.line:SetPoint("TOPLEFT", 8, -28)
    f.line:SetPoint("TOPRIGHT", -8, -28)
    f.line:SetHeight(1)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(30, 30)
    f.icon:SetPoint("TOPLEFT", 12, -36)
    local hit = CreateFrame("Frame", nil, f)
    hit:SetPoint("TOPLEFT", f.icon, "TOPLEFT")
    hit:SetSize(240, 30)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function()
        local e = list[at]
        if e then
            GameTooltip:SetOwner(hit, "ANCHOR_LEFT")
            pcall(GameTooltip.SetHyperlink, GameTooltip, e.links[1]:match("|H(item:[^|]*)|h") or e.links[1])
            GameTooltip:Show()
        end
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -1)
    f.name:SetPoint("RIGHT", -10, 0)
    f.name:SetJustifyH("LEFT")
    if f.name.SetWordWrap then f.name:SetWordWrap(false) end
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
    f.sub:SetWidth(208)
    f.sub:SetJustifyH("LEFT")
    if f.sub.SetWordWrap then f.sub:SetWordWrap(false) end
    f.rows = {}
    for i = 1, ROWS do
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", 14, -74 - (i - 1) * 15)
        l:SetWidth(180)
        l:SetJustifyH("LEFT")
        l.val = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l.val:SetPoint("TOPRIGHT", -14, -74 - (i - 1) * 15)
        f.rows[i] = l
    end
    f.foot = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.foot:SetPoint("BOTTOMLEFT", 14, 12)
    f.next = Arrow(f, 1, "Next")
    f.next:SetPoint("BOTTOMRIGHT", -8, 7)
    f.prev = Arrow(f, -1, "Prev")
    f.prev:SetPoint("RIGHT", f.next, "LEFT", -2, 0)
    if ns.Theme then ns.Theme:Skin(f, "window", 0); ns.Theme:Skin(f.title, "title"); ns.Theme:Skin(f.line, "accent", 0.6) end
    -- hides by itself when nothing happens (only runs while shown, once a second)
    local acc = 0
    f:SetScript("OnUpdate", function(self, el)
        acc = acc + (el or 0)
        if acc < 1 then return end
        acc = 0
        local over = self.IsMouseOver and self:IsMouseOver()
        if over == true then D.touch = Now() end
        local e = list[#list]
        if Now() - math.max(e and e.last or 0, D.touch or 0) > IDLE then self:Hide() end
    end)
    f:Hide()
    win = f
    D.Place()
    if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(f) end
    return f
end

-- show = open the window (a new item / your click); else only if it is not closed
function D:Draw(show)
    local e = list[at]
    if show then D.touch = Now() end
    local f = Window()
    local L = ns.L
    f.title:SetText(L.D_TITLE)
    if not e then
        f.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Dice-Up")
        f.name:SetText(L.D_NONE)
        f.sub:SetText("")
    else
        local it = ns.Good.Info(e.links[1])
        local c = it and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
        local id = tonumber(e.links[1]:match("item:(%d+)"))
        local icon = it and it.texture or (id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
        f.icon:SetTexture(icon or 134400)
        f.name:SetText((it and it.name or e.links[1]:match("%[(.-)%]") or "?") .. (#e.links > 1 and (" +" .. (#e.links - 1)) or ""))
        f.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
        f.sub:SetText(e.by and L.D_BY:format(e.by) or "")
    end
    local rolls = e and e.rolls or {}
    local mine
    for i, r in ipairs(rolls) do if r.me then mine = i end end
    -- who is winning (everyone with the same top roll: a tie)
    local top = rolls[1]
    if top then
        local names = {}
        for _, r in ipairs(rolls) do
            if r.value == top.value and r.lo == top.lo and r.hi == top.hi then names[#names + 1] = r.me and L.D_ME or r.name end
        end
        local text = #names > 1 and L.D_TIE or e.done and L.D_TOP or L.D_WINNING
        f.sub:SetText("|cffffd100" .. text:format(table.concat(names, ", "), top.value) .. "|r")
    end
    for i, l in ipairs(f.rows) do
        local k = i
        if i == ROWS and #rolls > ROWS and mine and mine > ROWS then k = mine end   -- your own roll is always in the list
        local r = rolls[k]
        if r then
            local cc = r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
            local nm = cc and ("|c" .. (cc.colorStr or "ffffffff") .. r.name .. "|r") or r.name
            if r.me then nm = nm .. " |cff40ff40" .. L.D_YOU .. "|r" end
            if r.extra then nm = nm .. " |cffff6060" .. L.D_AGAIN:format(r.extra + 1) .. "|r" end
            l:SetText(k .. ". " .. nm)
            local range = (r.lo ~= 1 or r.hi ~= 100) and (" |cffff9040(" .. r.lo .. "-" .. r.hi .. ")|r") or ""
            l.val:SetText((k == 1 and "|cffffd100" .. r.value .. "|r" or tostring(r.value)) .. range)
            l:Show(); l.val:Show()
        else
            l:Hide(); l.val:Hide()
        end
    end
    local foot
    if not e then foot = ""
    elseif #rolls == 0 then foot = L.D_WAIT
    elseif mine then foot = L.D_MINE:format(mine, #rolls)
    else foot = L.D_COUNT:format(#rolls) end
    if e and e.done then foot = foot .. " - " .. L.D_DONE end
    f.foot:SetText(foot)
    f.prev:SetEnabled(at > 1)
    f.next:SetEnabled(at < #list)
    f:SetHeight(74 + math.max(1, math.min(#rolls, ROWS)) * 15 + 32)
    if show or not D.closed then f:Show() end
end

function D:Open()
    at = #list
    D.closed = false
    D:Draw(true)
end

-- A made-up roll, to see the window (nothing is sent or read)
function D:Test()
    local L = ns.L
    local n = Now()
    local ok, me = pcall(UnitName, "player")
    list[#list + 1] = { links = { "|Hitem:16915::::|h[Netherwind Pants]|h" }, key = "test", by = L.TEST_P4, start = n, last = n, done = true, rolls = {
        { name = L.TEST_P2, class = "MAGE", value = 87, lo = 1, hi = 100 },
        { name = ok and Plain(me) and me or "?", value = 64, lo = 1, hi = 100, me = true },
        { name = L.TEST_P3, class = "PRIEST", value = 12, lo = 1, hi = 100, extra = 1 },
        { name = L.TEST_P1, class = "ROGUE", value = 95, lo = 1, hi = 99 } } }
    while #list > KEEP do table.remove(list, 1) end
    D:Open()
end

local ev = CreateFrame("Frame")
local SAY = {}
for _, e in ipairs({ "CHAT_MSG_RAID_WARNING", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }) do SAY[e] = true; pcall(ev.RegisterEvent, ev, e) end
pcall(ev.RegisterEvent, ev, "CHAT_MSG_SYSTEM")
ev:SetScript("OnEvent", function(_, event, text, sender)
    local ok, err = pcall(function()
        if event == "CHAT_MSG_SYSTEM" then D:OnRoll(text)
        elseif SAY[event] then D:OnSay(event, text, sender) end
    end)
    if not ok then geterrorhandler()(err) end
end)
