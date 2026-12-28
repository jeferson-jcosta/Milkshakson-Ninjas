-- Good loot alert: when YOU receive an item worth a look (chosen rarity or
-- better, Bind on Equip, or an upgrade), it shows on screen for a while
-- (icon, name, why) and in Milkshakson-Phone's Loot rolls chat when Phone is
-- installed (optional).
-- Sources: the game's own "You receive loot" lines (CHAT_MSG_LOOT, read with
-- its format strings) and, for when the chat lines are hidden (secret) in
-- instances, the loot window - only once the item is really in your bags: a slot
-- is also cleared when the item goes to someone else (raid, user 2026-12-28).
local _, ns = ...
local G = {}
ns.Good = G

local issecret = function(v) local f = issecretvalue return f ~= nil and f(v) or false end
local function S() return ns.Store and ns.Store.Settings and ns.Store:DB() and ns.Store:Settings() end

---------------------------------------------------------------------------
-- What is "good"
---------------------------------------------------------------------------
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18, 16 },
    INVTYPE_RANGEDRIGHT = { 18, 16 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
G.SLOTS = SLOTS

local function Info(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local ok, name, _, quality, ilvl, _, _, _, _, equipLoc, texture, sell, classID, subID, bind = pcall(get, link)
    if not ok or not name then return nil end
    local d = C_Item and C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)
    return { name = name, quality = quality or 1, ilvl = d or ilvl or 0, equipLoc = equipLoc, texture = texture,
             sell = sell or 0, bind = bind, classID = classID }
end
G.Info = Info

-- Upgrade: Pawn's arrow if Pawn is installed (optional), else a higher item
-- level than the weakest piece worn in the item's slots (empty slot = upgrade).
function G:Upgrade(link, it)
    if type(PawnShouldItemLinkHaveUpgradeArrow) == "function" then
        local ok, up = pcall(PawnShouldItemLinkHaveUpgradeArrow, link, true)
        if ok and up ~= nil then return up and true or false, "Pawn" end
    end
    local slots = it and it.equipLoc and SLOTS[it.equipLoc]
    if not slots then return false end
    if C_PlayerInfo and C_PlayerInfo.CanUseItem then
        local id = tonumber(link:match("item:(%d+)"))
        local ok, can = pcall(C_PlayerInfo.CanUseItem, id)
        if ok and can == false then return false end
    end
    local worst
    for _, slot in ipairs(slots) do
        local eq = GetInventoryItemLink and GetInventoryItemLink("player", slot)
        if not eq then return true, "-" end
        local e = Info(eq)
        if not e then return false end
        if not worst or e.ilvl < worst then worst = e.ilvl end
    end
    if worst and it.ilvl > worst then return true, ("%d > %d"):format(it.ilvl, worst) end
    return false
end

-- Returns { link, it, count, why = { { text, r, g, b }, ... } } or nil.
function G:Check(link, count)
    local s = S()
    if not s or s.lootAlert == false or type(link) ~= "string" or issecret(link) then return nil end
    local it = Info(link)
    if not it then return nil end
    local L = ns.L
    local why = {}
    local minQ = tonumber(s.lootQuality) or 3
    if minQ > 0 and it.quality >= minQ then
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
        why[#why + 1] = { L["Q" .. it.quality], c and c.r or 1, c and c.g or 1, c and c.b or 1 }
    end
    if s.lootBoE ~= false and it.bind == 2 then why[#why + 1] = { L.GOOD_BOE, 0.4, 0.8, 1 } end
    if s.lootUpgrade ~= false then
        local up, detail = G:Upgrade(link, it)
        if up then why[#why + 1] = { L.GOOD_UPGRADE .. (detail and detail ~= "-" and detail ~= "Pawn" and (" " .. detail) or ""), 0.25, 1, 0.25 } end
    end
    if #why == 0 then return nil end
    return { link = link, it = it, count = count or 1, why = why }
end

---------------------------------------------------------------------------
-- On screen: loot-toast style cards at the top (newest first). Each card:
-- quality-colored accent bar and icon border, a small "GOOD LOOT" label, the
-- item name, the reasons as colored pills and a thin bar with the time left.
-- Slides in, fades out; hover = item tooltip (and keeps it), click = close.
---------------------------------------------------------------------------
local MAX, W, H, GAP, PILLS = 4, 320, 58, 6, 4
local box, cards = nil, {}

local function Hex(r, g, b)
    local f = function(x) return math.floor((tonumber(x) or 1) * 255 + 0.5) end
    return ("|cff%02x%02x%02x"):format(f(r), f(g), f(b))
end
local function WhyText(why)
    local t = {}
    for _, w in ipairs(why) do t[#t + 1] = Hex(w[2], w[3], w[4]) .. w[1] .. "|r" end
    return table.concat(t, ", ")
end
G.WhyText = WhyText

local function QColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c and c.r then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function Tip(card)
    local e = card.e
    if not e then return end
    GameTooltip:SetOwner(card, "ANCHOR_BOTTOM")
    local ok = e.link and pcall(GameTooltip.SetHyperlink, GameTooltip, e.link)
    if not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0) then
        local id = e.link and tonumber(e.link:match("item:(%d+)"))
        if not (id and GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, id)) then
            GameTooltip:SetText(e.it.name or "?", QColor(e.it.quality))
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(WhyText(e.why))
    GameTooltip:AddLine(ns.L.GOOD_HINT, 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Card(i)
    local c = CreateFrame("Button", "MilkshaksonNinjasLootAlert" .. i, box)
    c:SetSize(W, H)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- background: dark, a touch lighter at the top
    c.bg = c:CreateTexture(nil, "BACKGROUND")
    c.bg:SetAllPoints()
    c.bg:SetColorTexture(0.05, 0.05, 0.07, 0.92)
    c.shine = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    c.shine:SetPoint("TOPLEFT"); c.shine:SetPoint("TOPRIGHT"); c.shine:SetHeight(H / 2)
    c.shine:SetColorTexture(1, 1, 1, 0.04)
    -- thin border + quality accent bar on the left + soft quality glow
    c.edge = {}
    for k, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1 } }) do
        local t = c:CreateTexture(nil, "BORDER")
        t:SetPoint(pt[1]); t:SetPoint(pt[2]); t:SetHeight(1)
        t:SetColorTexture(1, 1, 1, 0.12)
        c.edge[k] = t
    end
    c.accent = c:CreateTexture(nil, "ARTWORK")
    c.accent:SetPoint("TOPLEFT"); c.accent:SetPoint("BOTTOMLEFT"); c.accent:SetWidth(3)
    c.glow = c:CreateTexture(nil, "BACKGROUND", nil, 2)
    c.glow:SetPoint("TOPLEFT", 3, 0); c.glow:SetPoint("BOTTOMLEFT", 3, 0); c.glow:SetWidth(90)
    c.glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    -- icon with a quality border
    c.iconBorder = c:CreateTexture(nil, "ARTWORK")
    c.iconBorder:SetSize(42, 42)
    c.iconBorder:SetPoint("LEFT", 11, 0)
    c.icon = c:CreateTexture(nil, "ARTWORK", nil, 1)
    c.icon:SetPoint("TOPLEFT", c.iconBorder, 2, -2)
    c.icon:SetPoint("BOTTOMRIGHT", c.iconBorder, -2, 2)
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.count = c:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    c.count:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", -1, 1)
    -- texts
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    c.label:SetPoint("TOPLEFT", c.iconBorder, "TOPRIGHT", 10, -1)
    c.label:SetTextColor(1, 0.82, 0)
    c.name = c:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    c.name:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -2)
    c.name:SetPoint("RIGHT", c, "RIGHT", -10, 0)
    c.name:SetJustifyH("LEFT")
    c.name:SetWordWrap(false)
    c.pills = {}
    for k = 1, PILLS do
        local p = CreateFrame("Frame", nil, c)
        p:SetHeight(14)
        p.bg = p:CreateTexture(nil, "ARTWORK")
        p.bg:SetAllPoints()
        p.text = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.text:SetPoint("CENTER", 0, 0)
        p:Hide()
        c.pills[k] = p
    end
    -- time left
    c.bar = c:CreateTexture(nil, "OVERLAY")
    c.bar:SetPoint("BOTTOMLEFT", 3, 0)
    c.bar:SetHeight(2)
    c.e, c.hold = false, false
    c:RegisterForDrag("LeftButton")
    c:SetScript("OnDragStart", function() box:StartMoving() end)
    c:SetScript("OnDragStop", function()
        box:StopMovingOrSizing()
        local p, _, rp, x, y = box:GetPoint(1)
        local st = S()
        if st and type(p) == "string" then st.lootPoint = { p, rp, x, y } end
    end)
    c:SetScript("OnEnter", function(self) self.hold = true; self:SetAlpha(1); Tip(self) end)
    c:SetScript("OnLeave", function(self) self.hold = false; GameTooltip:Hide() end)
    c:SetScript("OnClick", function(self)
        if IsModifiedClick and IsModifiedClick("CHATLINK") and self.e and self.e.link and ChatEdit_InsertLink then
            ChatEdit_InsertLink(self.e.link)
            return
        end
        GameTooltip:Hide()
        self.e = false
        G:Layout()
    end)
    c:Hide()
    return c
end

local function Fill(c, e)
    local L = ns.L
    local r, g, b = QColor(e.it.quality)
    c.accent:SetColorTexture(r, g, b, 1)
    if c.glow.SetGradient and CreateColor then
        c.glow:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.22), CreateColor(r, g, b, 0))
    else
        c.glow:SetVertexColor(r, g, b, 0.12)
    end
    c.iconBorder:SetColorTexture(r, g, b, 0.9)
    c.icon:SetTexture(e.it.texture or 134400)
    c.count:SetText((e.count or 1) > 1 and e.count or "")
    c.label:SetText(L.GOOD_TITLE)
    c.name:SetText(Hex(r, g, b) .. (e.it.name or "?") .. "|r")
    local x = 0
    for k, p in ipairs(c.pills) do
        local w = e.why[k]
        if w then
            p.text:SetText(w[1])
            p.text:SetTextColor(w[2], w[3], w[4])
            p.bg:SetColorTexture(w[2], w[3], w[4], 0.18)
            local tw = (tonumber(p.text:GetStringWidth()) or 30) + 12
            p:SetWidth(tw)
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", x, -4)
            x = x + tw + 4
            p:Show()
        else
            p:Hide()
        end
    end
    c.bar:SetColorTexture(r, g, b, 0.8)
end

local function Build()
    box = CreateFrame("Frame", "MilkshaksonNinjasLootAlert", UIParent)
    box:SetSize(W, H)
    box:SetFrameStrata("HIGH")
    box:SetClampedToScreen(true)
    box:SetMovable(true)
    box:EnableMouse(false)
    for i = 1, MAX do cards[i] = Card(i) end
    box:SetScript("OnUpdate", function(_, el)
        el = el or 0
        local changed = false
        for _, c in ipairs(cards) do
            local e = c.e
            if e then
                -- slide in (0.25 s)
                if (e.age or 0) < 0.25 then
                    e.age = (e.age or 0) + el
                    local k = math.min(1, e.age / 0.25)
                    c:SetAlpha(k)
                    c:SetPoint("TOP", box, "TOP", (1 - k) * 24, c.y or 0)
                end
                if not c.hold then
                    e.left = e.left - el
                    if e.left <= 0 then c.e = false; changed = true
                    elseif e.left < 1 then c:SetAlpha(e.left) end
                end
                local frac = math.max(0, math.min(1, e.left / (e.total or 1)))
                c.bar:SetWidth(math.max(1, (W - 3) * frac))
            end
        end
        if changed then G:Layout() end
    end)
    G:Place()
end

function G:Place()
    if not box then return end
    box:ClearAllPoints()
    local p = S() and S().lootPoint
    if p then box:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else box:SetPoint("TOP", UIParent, "TOP", 0, -150) end
end

function G:Layout()
    local list = {}
    for _, c in ipairs(cards) do if c.e then list[#list + 1] = c.e end end
    table.sort(list, function(a, b) return a.n > b.n end)
    for i, c in ipairs(cards) do
        local e = list[i]
        c.e = e or false
        if e then
            c.y = -(i - 1) * (H + GAP)
            c:ClearAllPoints()
            c:SetPoint("TOP", box, "TOP", 0, c.y)
            Fill(c, e)
            if (e.age or 1) >= 0.25 then c:SetAlpha(1) end
            c:Show()
        else
            c:Hide()
        end
    end
    box:SetShown(#list > 0)
    G.goodShown = #list
    if G.FeedLayout then G:FeedLayout() end
end

---------------------------------------------------------------------------
-- Every other loot (skinning, boxes, corpses, fishing...): a small line per
-- item under the good loot cards (icon, name, count), fading out. The same
-- item again while its line shows adds to its count.
---------------------------------------------------------------------------
local FEED_MAX, FEED_H, FEED_W, FEED_SEC, FEED_GAP = 8, 32, 260, 6, 3
local feedN = 0
local feed, rows = nil, {}

local function Grad(t, r, g, b, a1, a2)
    t:SetTexture("Interface\\Buttons\\WHITE8X8")
    if t.SetGradient and CreateColor and pcall(t.SetGradient, t, "HORIZONTAL", CreateColor(r, g, b, a1), CreateColor(r, g, b, a2)) then return end
    t:SetVertexColor(r, g, b, (a1 + a2) / 2)
end

-- a mini loot toast: rarity bar + glow, icon in a rarity frame, name, item type, count badge
local function FeedRow(i)
    local r = CreateFrame("Button", "MilkshaksonNinjasLootLine" .. i, feed)
    r:SetSize(FEED_W, FEED_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    Grad(r.bg, 0.03, 0.03, 0.05, 0.9, 0.15)
    r.line = r:CreateTexture(nil, "BORDER")
    r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT"); r.line:SetHeight(1)
    r.glow = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.glow:SetPoint("TOPLEFT", 2, 0); r.glow:SetPoint("BOTTOMLEFT", 2, 0); r.glow:SetWidth(110)
    r.accent = r:CreateTexture(nil, "ARTWORK")
    r.accent:SetPoint("TOPLEFT"); r.accent:SetPoint("BOTTOMLEFT"); r.accent:SetWidth(2)
    r.frame = r:CreateTexture(nil, "ARTWORK")
    r.frame:SetSize(26, 26)
    r.frame:SetPoint("LEFT", 8, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1)
    r.icon:SetPoint("TOPLEFT", r.frame, 1, -1)
    r.icon:SetPoint("BOTTOMRIGHT", r.frame, -1, 1)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.count = r:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    r.count:SetPoint("RIGHT", -10, 0)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.text:SetPoint("TOPLEFT", r.frame, "TOPRIGHT", 8, -1)
    r.text:SetPoint("RIGHT", r.count, "LEFT", -6, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.sub:SetPoint("BOTTOMLEFT", r.frame, "BOTTOMRIGHT", 8, 1)
    r.sub:SetPoint("RIGHT", r.count, "LEFT", -6, 0)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetWordWrap(false)
    r.e, r.hold = false, false
    r:SetScript("OnEnter", function(self)
        self.hold = true; self:SetAlpha(1)
        if self.e and self.e.link then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(GameTooltip.SetHyperlink, GameTooltip, self.e.link)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function(self) self.hold = false; GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        if IsModifiedClick and IsModifiedClick("CHATLINK") and self.e and self.e.link and ChatEdit_InsertLink then
            ChatEdit_InsertLink(self.e.link)
        end
    end)
    r:Hide()
    return r
end

local function BuildFeed()
    if not box then Build() end
    feed = CreateFrame("Frame", "MilkshaksonNinjasLootFeed", UIParent)
    feed:SetSize(FEED_W, FEED_H)
    feed:SetFrameStrata("HIGH")
    for i = 1, FEED_MAX do rows[i] = FeedRow(i) end
    feed:SetScript("OnUpdate", function(_, el)
        el = el or 0
        local changed = false
        for _, r in ipairs(rows) do
            local e = r.e
            if e then
                -- slides in from the left (0.2 s)
                if (e.age or 0) < 0.2 then
                    e.age = (e.age or 0) + el
                    local k = math.min(1, e.age / 0.2)
                    r:SetAlpha(k)
                    r:SetPoint("TOP", feed, "TOP", (k - 1) * 30, r.y or 0)
                end
                -- the count flashes gold when it grows
                if (e.pop or 0) > 0 then
                    e.pop = math.max(0, e.pop - el)
                    local k = e.pop / 0.6
                    r.count:SetTextColor(1, 1 - 0.18 * k, 1 - k)
                end
                if not r.hold then
                    e.left = e.left - el
                    if e.left <= 0 then r.e = false; changed = true
                    elseif e.left < 1.5 then r:SetAlpha(e.left / 1.5) end
                end
            end
        end
        if changed then G:FeedLayout() end
    end)
end

function G:FeedLayout()
    if not feed then return end
    feed:ClearAllPoints()
    feed:SetPoint("TOP", box, "TOP", 0, -(G.goodShown or 0) * (H + GAP))
    local list = {}
    for _, r in ipairs(rows) do if r.e then list[#list + 1] = r.e end end
    table.sort(list, function(a, b) return a.n > b.n end)
    for i, r in ipairs(rows) do
        local e = list[i]
        r.e = e or false
        if e then
            r.y = -(i - 1) * (FEED_H + FEED_GAP)
            r:ClearAllPoints()
            r:SetPoint("TOP", feed, "TOP", 0, r.y)
            local cr, cg, cb = QColor(e.quality or 1)
            r.accent:SetColorTexture(cr, cg, cb, 1)
            Grad(r.glow, cr, cg, cb, 0.25, 0)
            r.line:SetColorTexture(cr, cg, cb, 0.25)
            r.frame:SetColorTexture(cr, cg, cb, 0.85)
            r.icon:SetTexture(e.texture or 134400)
            r.text:SetText(e.name or "?")
            r.text:SetTextColor(cr, cg, cb)
            r.sub:SetText(e.sub or "")
            r.count:SetText((e.count or 1) > 1 and ("x" .. e.count) or "")
            if (e.pop or 0) <= 0 then r.count:SetTextColor(1, 1, 1) end
            if (e.age or 1) >= 0.2 and e.left >= 1.5 then r:SetAlpha(1) end
            r:Show()
        else
            r:Hide()
        end
    end
    feed:SetShown(#list > 0)
end

function G:Feed(link, count)
    if not feed then BuildFeed() end
    local key = link:match("|H(item:%d+)") or link
    for _, r in ipairs(rows) do
        if r.e and r.e.key == key then
            r.e.count = (r.e.count or 1) + (count or 1)
            r.e.left, r.e.pop = FEED_SEC, 0.6
            feedN = feedN + 1; r.e.n = feedN
            G:FeedLayout()
            return r.e
        end
    end
    local it = Info(link)
    local id = tonumber(link:match("item:(%d+)"))
    local tex = it and it.texture or (id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
    local q = it and it.quality or tonumber(link:match("|cnIQ(%d):")) or nil
    -- the item's kind as the game names it ("Cooking", "Leather"...)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local sub = get and select(8, pcall(get, link))      -- (ok, then the item info: 7th = sub type)
    feedN = feedN + 1
    local e = { key = key, link = link, name = it and it.name or link:match("%[(.-)%]") or "?", texture = tex,
        quality = q, count = count or 1, left = FEED_SEC, n = feedN, age = 0,
        sub = type(sub) == "string" and not issecret(sub) and sub or nil }
    local free
    for _, r in ipairs(rows) do if not r.e then free = r; break end end
    if not free then
        free = rows[1]
        for _, r in ipairs(rows) do if r.e.n < free.e.n then free = r end end
    end
    free.e = e
    G:FeedLayout()
    return e
end

local n = 0
function G:Show(e)
    if not box then Build() end
    local s = S() or {}
    n = n + 1
    e.n, e.age = n, 0
    e.total = tonumber(s.lootSeconds) or 12
    e.left = e.total
    local free
    for _, c in ipairs(cards) do if not c.e then free = c; break end end
    if not free then
        free = cards[1]
        for _, c in ipairs(cards) do if c.e.n < free.e.n then free = c end end
    end
    free.e = e
    G:Layout()
    if s.sound ~= false and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST) or 31578, "Master") end
    -- Phone's Loot rolls chat (optional)
    local text = ns.L.GOOD_LINE:format((e.link or e.it.name or "?") .. ((e.count or 1) > 1 and (" x" .. e.count) or ""), WhyText(e.why))
    if type(MilkshaksonPhone_LootMessage) == "function" then pcall(MilkshaksonPhone_LootMessage, "Ninjas", text) end
end

---------------------------------------------------------------------------
-- Receiving: chat lines (own formats) + loot window slots
---------------------------------------------------------------------------
local recent = {}
function G:Received(link, count)
    if type(link) ~= "string" or issecret(link) then return end
    local now = GetTime and GetTime() or 0
    local key = link:match("|H(item:[^|]+)|h") or link
    if recent[key] and now - recent[key] < 3 then return end
    recent[key] = now
    local e = G:Check(link, count)
    if e then G:Show(e)
    elseif (S() or {}).lootAll ~= false then G:Feed(link, count) end
    return e
end

local SELF = { "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_CREATED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF" }
local selfPats
local function SelfPatterns()
    if selfPats and #selfPats > 0 then return selfPats end
    selfPats = {}
    for _, k in ipairs(SELF) do
        local f = _G[k]
        if type(f) == "string" and f ~= "" then
            local pat, order = ns.Loot.Compile(f)
            selfPats[#selfPats + 1] = { pat = pat, order = order, len = #f }
        end
    end
    table.sort(selfPats, function(a, b) return a.len > b.len end)
    return selfPats
end

function G:Parse(text)
    if type(text) ~= "string" or issecret(text) or not text:find("|Hitem:") then return nil end
    for _, p in ipairs(SelfPatterns()) do
        local caps = { text:match(p.pat) }
        if #caps > 0 then
            local link, count
            for i, v in ipairs(caps) do
                if v:find("|Hitem:") then link = v elseif tonumber(v) then count = tonumber(v) end
            end
            if link then return link, count or 1 end
        end
    end
end

local slots, base = {}, {}     -- base[itemID] = how many you had
local function Have(id)
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not (id and get) then return nil end
    local ok, n = pcall(get, id)
    if ok and not issecret(n) and type(n) == "number" then return n end
end

-- A slot was emptied: yours only if you now have more of the item than before.
local function Cleared(link)
    local id = tonumber(link:match("item:(%d+)"))
    if not (id and base[id] and C_Timer and C_Timer.After) then return end
    local done = false
    for _, sec in ipairs({ 0.3, 1, 2.5 }) do
        C_Timer.After(sec, function()
            if done then return end
            local n = Have(id)
            if n and n > (base[id] or n) then
                local got = n - base[id]
                done, base[id] = true, n
                G:Received(link, got)
            end
        end)
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_LOOT", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a)
    local ok, err = pcall(function()
        if event == "CHAT_MSG_LOOT" then
            local link, count = G:Parse(a)
            if link then G:Received(link, count) end
        elseif event == "LOOT_OPENED" then
            wipe(slots)
            for i = 1, (GetNumLootItems and GetNumLootItems()) or 0 do
                local link = GetLootSlotLink and GetLootSlotLink(i)
                if link and not issecret(link) then
                    slots[i] = link
                    local id = tonumber(link:match("item:(%d+)"))
                    if id then base[id] = Have(id) end
                end
            end
        elseif event == "LOOT_SLOT_CLEARED" then
            local s = slots[a]
            if s then slots[a] = nil; Cleared(s) end
        elseif event == "LOOT_CLOSED" then
            wipe(slots)
        end
    end)
    if not ok then geterrorhandler()(err) end
end)

function G:Test()
    -- a real item you wear (its tooltip loads), else a well-known one
    local link
    for _, slot in ipairs({ 7, 5, 16, 1, 3, 10 }) do
        link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
        if link then break end
    end
    link = link or "|cffa335ee|Hitem:16912::::|h[Netherwind Pants]|h|r"
    local it = Info(link) or { name = link:match("%[(.-)%]") or "?", texture = 134400, quality = 4 }
    local L = ns.L
    local r, g, b = QColor(4)
    G:Show({ link = link, count = 1, it = it,
        why = { { L.Q4, r, g, b }, { L.GOOD_BOE, 0.4, 0.8, 1 }, { L.GOOD_UPGRADE, 0.25, 1, 0.25 } } })
end
