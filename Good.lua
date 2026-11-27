-- Good loot alert: when YOU receive an item worth a look (chosen rarity or
-- better, Bind on Equip, or an upgrade), it shows on screen for a while
-- (icon, name, why) and in Milkshakson-Phone's Loot rolls chat when Phone is
-- installed (optional).
-- Sources: the game's own "You receive loot" lines (CHAT_MSG_LOOT, read with
-- its format strings) and the loot window (LOOT_OPENED slots, given when the
-- slot is cleared) for when the chat lines are hidden (secret) in instances.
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

-- Returns { link, it, count, why = { "Epic", "BoE", "Upgrade" } } or nil.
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
        local qn = _G["ITEM_QUALITY" .. it.quality .. "_DESC"] or L.QUALITY
        why[#why + 1] = (c and c.hex or "") .. qn .. (c and "|r" or "")
    end
    if s.lootBoE ~= false and it.bind == 2 then why[#why + 1] = "|cff66ccff" .. L.GOOD_BOE .. "|r" end
    if s.lootUpgrade ~= false then
        local up, detail = G:Upgrade(link, it)
        if up then why[#why + 1] = "|cff40ff40" .. L.GOOD_UPGRADE .. (detail and detail ~= "-" and (" (" .. detail .. ")") or "") .. "|r" end
    end
    if #why == 0 then return nil end
    return { link = link, it = it, count = count or 1, why = why }
end

---------------------------------------------------------------------------
-- On screen: a small stack at the top (newest first), each line for N seconds
---------------------------------------------------------------------------
local MAX, LINE_H = 4, 40
local box, lines = nil, {}

local function Build()
    box = CreateFrame("Frame", "MilkshaksonNinjasLootAlert", UIParent)
    box:SetSize(340, LINE_H)
    box:SetFrameStrata("HIGH")
    box:SetClampedToScreen(true)
    box:SetMovable(true)
    box:EnableMouse(false)
    for i = 1, MAX do
        local l = CreateFrame("Button", "MilkshaksonNinjasLootAlert" .. i, box, "BackdropTemplate")
        l:SetSize(340, LINE_H - 4)
        l:SetPoint("TOP", box, "TOP", 0, -(i - 1) * LINE_H)
        if l.SetBackdrop then
            l:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            l:SetBackdropColor(0, 0, 0, 0.85)
        end
        l.icon = l:CreateTexture(nil, "ARTWORK")
        l.icon:SetSize(28, 28)
        l.icon:SetPoint("LEFT", 5, 0)
        l.name = l:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        l.name:SetPoint("TOPLEFT", l.icon, "TOPRIGHT", 8, -1)
        l.name:SetPoint("RIGHT", -8, 0)
        l.name:SetJustifyH("LEFT")
        l.why = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l.why:SetPoint("BOTTOMLEFT", l.icon, "BOTTOMRIGHT", 8, 1)
        l.why:SetPoint("RIGHT", -8, 0)
        l.why:SetJustifyH("LEFT")
        l:RegisterForDrag("LeftButton")
        l:SetScript("OnDragStart", function() box:StartMoving() end)
        l:SetScript("OnDragStop", function()
            box:StopMovingOrSizing()
            local p, _, rp, x, y = box:GetPoint(1)
            local s = S()
            if s and type(p) == "string" then s.lootPoint = { p, rp, x, y } end
        end)
        l:SetScript("OnEnter", function(self)
            self.hold = true
            if self.e and self.e.link then
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                pcall(GameTooltip.SetHyperlink, GameTooltip, self.e.link)
                GameTooltip:Show()
            end
        end)
        l:SetScript("OnLeave", function(self) self.hold = false; GameTooltip:Hide() end)
        l:SetScript("OnClick", function(self) self.e = false; G:Layout() end)
        l.e, l.hold = false, false
        l:Hide()
        lines[i] = l
    end
    box:SetScript("OnUpdate", function(_, el)
        local changed = false
        for _, l in ipairs(lines) do
            local e = l.e
            if e and not l.hold then
                e.left = e.left - (el or 0)
                if e.left <= 0 then l.e = false; changed = true
                elseif e.left < 1 then l:SetAlpha(e.left) end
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
    for _, l in ipairs(lines) do if l.e then list[#list + 1] = l.e end end
    table.sort(list, function(a, b) return a.n > b.n end)
    for i, l in ipairs(lines) do
        local e = list[i]
        l.e = e or false
        if e then
            l.icon:SetTexture(e.it.texture or 134400)
            l.name:SetText((e.link or e.it.name) .. ((e.count or 1) > 1 and (" x" .. e.count) or ""))
            l.why:SetText(table.concat(e.why, "  -  "))
            l:SetAlpha(1)
            l:Show()
        else
            l:Hide()
        end
    end
    box:SetShown(#list > 0)
end

local n = 0
function G:Show(e)
    if not box then Build() end
    local s = S() or {}
    n = n + 1
    e.n, e.left = n, tonumber(s.lootSeconds) or 12
    -- replace the oldest when full
    local free
    for _, l in ipairs(lines) do if not l.e then free = l; break end end
    if not free then
        free = lines[1]
        for _, l in ipairs(lines) do if l.e.n < free.e.n then free = l end end
    end
    free.e = e
    G:Layout()
    if s.sound ~= false and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST) or 31578, "Master") end
    -- Phone's Loot rolls chat (optional)
    local text = ns.L.GOOD_LINE:format(e.link .. ((e.count or 1) > 1 and (" x" .. e.count) or ""), table.concat(e.why, ", "))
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
    if e then G:Show(e) end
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

local slots = {}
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
                    local _, _, qty = GetLootSlotInfo(i)
                    slots[i] = { link, (not issecret(qty) and qty) or 1 }
                end
            end
        elseif event == "LOOT_SLOT_CLEARED" then
            local s = slots[a]
            if s then slots[a] = nil; G:Received(s[1], s[2]) end
        elseif event == "LOOT_CLOSED" then
            wipe(slots)
        end
    end)
    if not ok then geterrorhandler()(err) end
end)

function G:Test()
    local link = "|cffa335ee|Hitem:16912::::|h[Netherwind Pants]|h|r"
    G:Show({ link = link, count = 1, it = { name = "Netherwind Pants", texture = 132691, quality = 4 },
        why = { "|cffa335ee" .. (ITEM_QUALITY4_DESC or "Epic") .. "|r", "|cff66ccff" .. ns.L.GOOD_BOE .. "|r", "|cff40ff40" .. ns.L.GOOD_UPGRADE .. "|r" } })
end
