-- Milkshakson - Ninjas
-- Your list of loot ninjas: warning when one is in your group, NINJA line on
-- their tooltip, and a suggestion to mark whoever wins by Need an item that is
-- not for their class.
local ADDON, ns = ...
local L = ns.L
local Store, Loot = ns.Store, ns.Loot

local PREFIX = "|cffff3030[Ninjas]|r "
local W, H = 520, 400
local ROWS, ROW_H = 11, 28
local issecret = issecretvalue or function() return false end

local settings
local frame, search, empty, countText
local rows, rowEntry, list, offset = {}, {}, {}, 0
local warned = {}            -- ninjas already warned about in this group

local function Say(msg)
    print(PREFIX .. msg)
    if type(MilkshaksonPhone_AddonMessage) == "function" then pcall(MilkshaksonPhone_AddonMessage, "Ninjas", msg) end
end
ns.Say = Say

local function Safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok or a == nil or issecret(a) then return nil end
    if b ~= nil and issecret(b) then b = nil end
    return a, b
end

local function ClassColor(class)
    local c = class and (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
    if c and c.r then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function Full(e) return (e.name or "?") .. (e.realm and ("-" .. e.realm) or "") end

local function Backdrop(f, a)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0, 0, 0, a or 0.9)
    end
end

---------------------------------------------------------------------------
-- Dialog (add / edit reason / delete) and warning box: own frames.
---------------------------------------------------------------------------
local dialog
local function Dialog(text, fields, onOK, okText)
    if not dialog then
        dialog = CreateFrame("Frame", "MilkshaksonNinjasDialog", UIParent, "BackdropTemplate")
        dialog:SetSize(360, 160)
        dialog:SetPoint("CENTER", 0, 140)
        dialog:SetFrameStrata("FULLSCREEN_DIALOG")
        dialog:EnableMouse(true)
        Backdrop(dialog, 0.95)
        dialog.text = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        dialog.text:SetPoint("TOPLEFT", 14, -14)
        dialog.text:SetPoint("TOPRIGHT", -14, -14)
        dialog.edits, dialog.labels = {}, {}
        for i = 1, 2 do
            local lb = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            lb:SetPoint("TOPLEFT", 16, -40 - (i - 1) * 30)
            local ed = CreateFrame("EditBox", "MilkshaksonNinjasDialogEdit" .. i, dialog, "InputBoxTemplate")
            ed:SetSize(230, 20)
            ed:SetPoint("TOPLEFT", 110, -36 - (i - 1) * 30)
            ed:SetAutoFocus(false)
            ed:SetScript("OnEscapePressed", function() dialog:Hide() end)
            ed:SetScript("OnEnterPressed", function() dialog.ok:Click() end)
            ed:SetScript("OnTabPressed", function() local o = dialog.edits[i % 2 + 1] if o:IsShown() then o:SetFocus() end end)
            dialog.labels[i], dialog.edits[i] = lb, ed
        end
        dialog.ok = CreateFrame("Button", "MilkshaksonNinjasDialogOK", dialog, "UIPanelButtonTemplate")
        dialog.ok:SetSize(120, 22)
        dialog.ok:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -6, 12)
        dialog.cancel = CreateFrame("Button", "MilkshaksonNinjasDialogCancel", dialog, "UIPanelButtonTemplate")
        dialog.cancel:SetSize(120, 22)
        dialog.cancel:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 6, 12)
        dialog.cancel:SetText(CANCEL or "Cancel")
        dialog.cancel:SetScript("OnClick", function() dialog:Hide() end)
        dialog.ok:SetScript("OnClick", function()
            local f = dialog.onOK
            local v1, v2 = dialog.edits[1]:GetText(), dialog.edits[2]:GetText()
            dialog:Hide()
            if f then f(v1, v2) end
        end)
        tinsert(UISpecialFrames, "MilkshaksonNinjasDialog")
    end
    dialog.text:SetText(text)
    fields = fields or {}
    for i = 1, 2 do
        local f = fields[i]
        dialog.labels[i]:SetShown(f ~= nil)
        dialog.edits[i]:SetShown(f ~= nil)
        dialog.labels[i]:SetText(f and f[1] or "")
        dialog.edits[i]:SetText(f and f[2] or "")
    end
    dialog.ok:SetText(okText or OKAY or "OK")
    dialog.onOK = onOK
    dialog:Show()
    if fields[1] then dialog.edits[(fields[1][2] or "") ~= "" and fields[2] and 2 or 1]:SetFocus() end
end
ns.Dialog = Dialog

-- Warning box (top of the screen): ninja in the group / suggestion to mark.
local box
local function Box(text, actionText, action)
    if not box then
        box = CreateFrame("Frame", "MilkshaksonNinjasBox", UIParent, "BackdropTemplate")
        box:SetSize(380, 96)
        box:SetFrameStrata("HIGH")
        box:SetClampedToScreen(true)
        Backdrop(box, 0.92)
        if box.SetBackdropBorderColor then box:SetBackdropBorderColor(1, 0.2, 0.2, 1) end
        box:SetMovable(true)
        box:EnableMouse(true)
        box:RegisterForDrag("LeftButton")
        box:SetScript("OnDragStart", box.StartMoving)
        box:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local l, t = self:GetLeft(), self:GetTop()
            if l and t then settings.point = { l, t } end
        end)
        box.icon = box:CreateTexture(nil, "ARTWORK")
        box.icon:SetSize(36, 36)
        box.icon:SetPoint("TOPLEFT", 12, -12)
        box.icon:SetTexture("Interface\\Icons\\Ability_Stealth")
        box.text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.text:SetPoint("TOPLEFT", box.icon, "TOPRIGHT", 10, 0)
        box.text:SetPoint("RIGHT", -14, 0)
        box.text:SetJustifyH("LEFT")
        box.act = CreateFrame("Button", "MilkshaksonNinjasBoxAction", box, "UIPanelButtonTemplate")
        box.act:SetSize(130, 22)
        box.act:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -4, 10)
        box.close = CreateFrame("Button", "MilkshaksonNinjasBoxClose", box, "UIPanelButtonTemplate")
        box.close:SetSize(130, 22)
        box.close:SetPoint("BOTTOMLEFT", box, "BOTTOM", 4, 10)
        box.close:SetScript("OnClick", function() box:Hide() end)
        box.act:SetScript("OnClick", function()
            local f = box.action
            box:Hide()
            if f then f() end
        end)
    end
    box:ClearAllPoints()
    if settings.point then box:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", settings.point[1], settings.point[2])
    else box:SetPoint("TOP", UIParent, "TOP", 0, -200) end
    box.text:SetText(text)
    box.action = action
    box.act:SetShown(action ~= nil)
    box.act:SetText(actionText or "")
    box.close:SetText(action and L.IGNORE or (OKAY or "OK"))
    box:Show()
    if settings.sound and PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
end
ns.Box = Box

---------------------------------------------------------------------------
-- List window
---------------------------------------------------------------------------
local function Tooltip(owner, e)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local r, g, b = ClassColor(e.class)
    GameTooltip:SetText(Full(e), r, g, b)
    if e.reason then GameTooltip:AddLine(e.reason, 1, 0.5, 0.5, true) end
    GameTooltip:AddLine(L.ADDED:format(date("%d/%m/%Y", e.added or 0), e.by or "-"), 0.8, 0.8, 0.8)
    for i = #(e.items or {}), 1, -1 do
        local it = e.items[i]
        GameTooltip:AddDoubleLine(it.link or "?", date("%d/%m", it.t or 0) .. (it.zone and (" - " .. it.zone) or ""), 1, 1, 1, 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    list = Store:List(search:GetText())
    offset = math.max(0, math.min(offset, #list - ROWS))
    empty:SetShown(#list == 0)
    countText:SetText(L.COUNT:format(#list))
    for i = 1, ROWS do
        local row, e = rows[i], list[i + offset]
        rowEntry[i] = e
        if not e then row:Hide() else
            row:Show()
            local coords = e.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[e.class]
            if coords then
                row.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
                row.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            else
                row.icon:SetTexture("Interface\\Icons\\Ability_Stealth")
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
            local r, g, b = ClassColor(e.class)
            row.name:SetText(Full(e))
            row.name:SetTextColor(r, g, b)
            local last = e.items and e.items[#e.items]
            row.info:SetText((e.reason or L.NO_REASON) .. (last and ("  " .. last.link) or ""))
        end
    end
end
ns.Refresh = Refresh

local function TargetInfo()
    if not Safe(UnitIsPlayer, "target") then return nil end
    local name, realm = Safe(UnitName, "target")
    if not name then return nil end
    local _, file = Safe(UnitClass, "target")
    return { name = name, realm = (realm and realm ~= "") and realm or nil, class = file, guid = Safe(UnitGUID, "target") }
end

-- Add a ninja by hand (target or typed name).
function ns:AskAdd(prefill)
    local t = prefill or TargetInfo()
    local name = t and (t.realm and (t.name .. "-" .. t.realm) or t.name) or ""
    Dialog(L.ASK_ADD, { { L.FIELD_NAME, name }, { L.FIELD_REASON, t and t.reason or "" } }, function(n, reason)
        local nm, realm = Store.Split(n)
        if nm == "" then return end
        local same = t and t.name and t.name:lower() == nm:lower()
        local class = same and t.class or select(3, Loot:Member(nm))
        local e = Store:Add({ name = nm, realm = realm, class = class, guid = same and t.guid or nil, reason = reason, item = t and t.item,
            zone = Safe(GetRealZoneText), by = Safe(UnitName, "player") })
        Say(L.MSG_ADDED:format(Full(e), e.reason or L.NO_REASON))
        Refresh()
    end, L.ADD)
end

local function Build()
    frame = CreateFrame("Frame", "MilkshaksonNinjasFrame", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetClampedToScreen(true)
    Backdrop(frame, 0.88)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local l, t = self:GetLeft(), self:GetTop()
        if l and t then settings.winPoint = { l, t } end
    end)
    frame:SetScript("OnShow", Refresh)
    tinsert(UISpecialFrames, "MilkshaksonNinjasFrame")
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText(L.TITLE)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    -- Paste a nick (Ctrl+V) and press Enter / Add. Empty = your target.
    local nick = CreateFrame("EditBox", "MilkshaksonNinjasNick", frame, "InputBoxTemplate")
    nick:SetSize(140, 20)
    nick:SetPoint("TOPLEFT", 16, -33)
    nick:SetAutoFocus(false)
    local hint = nick:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("LEFT", 2, 0)
    hint:SetText(L.NICK_HINT)
    nick.hint = hint
    local add = CreateFrame("Button", "MilkshaksonNinjasAdd", frame, "UIPanelButtonTemplate")
    add:SetSize(80, 22)
    add:SetPoint("LEFT", nick, "RIGHT", 6, 0)
    add:SetText(L.ADD)
    local function AddClick()
        local txt = nick:GetText() or ""
        nick:SetText("")
        nick:ClearFocus()
        local n, r = Store.Split(txt)
        if n == "" then return ns:AskAdd() end
        local t = TargetInfo()
        if not (t and t.name:lower() == n:lower()) then t = { name = n, realm = r } end
        ns:AskAdd(t)
    end
    add:SetScript("OnClick", AddClick)
    add:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.ADD_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    add:SetScript("OnLeave", function() GameTooltip:Hide() end)
    nick:SetScript("OnEnterPressed", AddClick)
    nick:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    nick:SetScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
    local opt = CreateFrame("Button", "MilkshaksonNinjasOptions", frame, "UIPanelButtonTemplate")
    opt:SetSize(80, 22)
    opt:SetPoint("LEFT", add, "RIGHT", 6, 0)
    opt:SetText(L.OPTIONS)
    opt:SetScript("OnClick", function() ns:OpenOptions() end)
    search = CreateFrame("EditBox", "MilkshaksonNinjasSearch", frame, "InputBoxTemplate")
    search:SetSize(130, 20)
    search:SetPoint("TOPRIGHT", -16, -33)
    search:SetAutoFocus(false)
    search:SetScript("OnTextChanged", function() offset = 0; Refresh() end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", 14, -68)
    empty:SetPoint("RIGHT", -14, 0)
    empty:SetJustifyH("LEFT")
    empty:SetText(L.EMPTY)
    countText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    countText:SetPoint("BOTTOMLEFT", 12, 10)
    for i = 1, ROWS do
        local row = CreateFrame("Frame", nil, frame)
        row:SetSize(W - 20, ROW_H)
        row:SetPoint("TOPLEFT", 10, -62 - (i - 1) * ROW_H)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self) if rowEntry[i] then Tooltip(self, rowEntry[i]) end end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT", 0, 0)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 1)
        row.name:SetPoint("RIGHT", -120, 0)
        row.name:SetJustifyH("LEFT")
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
        row.info:SetPoint("RIGHT", -120, 0)
        row.info:SetJustifyH("LEFT")
        row.del = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.del:SetSize(24, 20)
        row.del:SetPoint("RIGHT", 0, 0)
        row.del:SetText("x")
        row.del:SetScript("OnClick", function()
            local e = rowEntry[i]
            if e then Dialog(L.ASK_DELETE:format(Full(e)), nil, function() Store:Delete(e.key); Refresh() end) end
        end)
        row.edit = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.edit:SetSize(84, 20)
        row.edit:SetPoint("RIGHT", row.del, "LEFT", -4, 0)
        row.edit:SetText(L.REASON)
        row.edit:SetScript("OnClick", function()
            local e = rowEntry[i]
            if e then
                Dialog(L.ASK_REASON:format(Full(e)), { { L.FIELD_REASON, e.reason or "" } },
                    function(v) Store:SetReason(e, v); Refresh() end)
            end
        end)
        rows[i] = row
    end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; Refresh() end)
    frame:ClearAllPoints()
    if settings.winPoint then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", settings.winPoint[1], settings.winPoint[2])
    else frame:SetPoint("CENTER") end
    frame:Hide()
end

function ns:Toggle(show)
    if not frame then return end
    if show == nil then show = not frame:IsShown() end
    -- Above the Settings window when opened from Options (it is HIGH strata).
    local onTop = SettingsPanel and SettingsPanel:IsShown()
    frame:SetFrameStrata(onTop and "DIALOG" or "MEDIUM")
    if show then frame:Raise() end
    frame:SetShown(show)
end

function ns:ResetPositions()
    settings.point, settings.winPoint, settings.lootPoint, settings.rollPoint = nil, nil, nil, nil
    if frame then frame:ClearAllPoints(); frame:SetPoint("CENTER") end
    if ns.Good then ns.Good:Place() end
    if ns.Roll then ns.Roll.Place() end
    Say(L.RESET)
end

---------------------------------------------------------------------------
-- Group check, tooltip, loot
---------------------------------------------------------------------------
function ns:CheckGroup()
    if not (IsInGroup and IsInGroup()) then wipe(warned) return end
    if not settings.warnGroup then return end
    local units = {}
    if IsInRaid and IsInRaid() then for i = 1, 40 do units[#units + 1] = "raid" .. i end
    else for i = 1, 4 do units[#units + 1] = "party" .. i end end
    for _, u in ipairs(units) do
        local name, realm = Safe(UnitName, u)
        local e = name and Store:Find(name, (realm and realm ~= "") and realm or nil)
        if e and not warned[e.key] then
            warned[e.key] = true
            local _, file = Safe(UnitClass, u)
            e.class = e.class or file
            local last = e.items and e.items[#e.items]
            Box(L.WARN_GROUP:format(Full(e), e.reason or L.NO_REASON, last and last.link or ""), nil, nil)
            Say(L.WARN_GROUP:format(Full(e), e.reason or L.NO_REASON, last and last.link or ""))
        end
    end
end

local function HookTooltip()
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType) then return end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
        if not settings.tooltip or not tt or not tt.GetUnit then return end
        local _, unit = tt:GetUnit()
        if not unit or not Safe(UnitIsPlayer, unit) then return end
        local name, realm = Safe(UnitName, unit)
        local e = name and Store:Find(name, (realm and realm ~= "") and realm or nil)
        if e then tt:AddLine("|cffff2020" .. L.TOOLTIP:format(e.reason or L.NO_REASON) .. "|r", 1, 0.2, 0.2, true) end
    end)
end

function ns:OnLoot(text, drop, id)
    if not settings.suggest then return end
    local s
    if drop then s = Loot:FromDrop(drop, id) else s = Loot:OnLoot(text) end
    if not s or not Loot:Once(s) then return end
    local who = s.player
    local nm, realm = Store.Split(who)
    if Store:Find(nm, realm) then
        local e = Store:Add({ name = nm, realm = realm, class = s.class, item = s.item, zone = Safe(GetRealZoneText) })
        Say(L.MSG_AGAIN:format(Full(e), s.item))
        return
    end
    local reason = L.AUTO_REASON:format(s.lclass or "?", s.item:match("%[(.-)%]") or "", s.classes)
    Box(L.SUGGEST:format(who, s.lclass or "?", s.item, s.classes), L.MARK, function()
        local e = Store:Add({ name = nm, realm = realm, class = s.class, reason = reason, item = s.item,
            zone = Safe(GetRealZoneText), by = Safe(UnitName, "player") })
        Say(L.MSG_ADDED:format(Full(e), e.reason))
        Refresh()
    end)
end

function ns:Test()
    Box(L.SUGGEST:format(L.TEST_NAME, L.TEST_CLASS1, "|cffa335ee|Hitem:16912::::|h[Netherwind Pants]|h|r", L.TEST_CLASS2), L.MARK, function()
        Say(L.TEST_DONE)
    end)
end

---------------------------------------------------------------------------
-- Events / slash
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        Store:Init()
        settings = Store:Settings()
        ns:ApplyLocale(settings.locale)
        Build()
        HookTooltip()
        for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "CHAT_MSG_LOOT", "LOOT_HISTORY_UPDATE_DROP" }) do pcall(self.RegisterEvent, self, e) end
        ns:BuildOptions(settings)
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        ns:CheckGroup()
    elseif event == "LOOT_HISTORY_UPDATE_DROP" then
        local enc, list = ...
        local H = C_LootHistory
        if H and H.GetSortedInfoForDrop then
            local ok, info = pcall(H.GetSortedInfoForDrop, enc, list)
            if ok and info then
                local ok2, err = pcall(ns.OnLoot, ns, nil, info, tostring(enc) .. ":" .. tostring(list))
                if not ok2 then geterrorhandler()(err) end
            end
        end
    elseif event == "CHAT_MSG_LOOT" then
        local ok, err = pcall(ns.OnLoot, ns, (...))
        if not ok then geterrorhandler()(err) end
    end
end)

SLASH_MILKSHAKSONNINJAS1 = "/ninja"
SLASH_MILKSHAKSONNINJAS2 = "/mninja"
SLASH_MILKSHAKSONNINJAS3 = "/ninjas"
SLASH_MILKSHAKSONNINJAS4 = "/mninjas"
SlashCmdList.MILKSHAKSONNINJAS = function(msg)
    msg = strtrim(msg or "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "show" then
        ns:Toggle()
    elseif cmd == "add" then
        if rest ~= "" then
            local who, reason = rest:match("^(%S+)%s*(.-)$")
            local nm, realm = Store.Split(who)
            local e = Store:Add({ name = nm, realm = realm, reason = reason, zone = Safe(GetRealZoneText), by = Safe(UnitName, "player") })
            Say(L.MSG_ADDED:format(Full(e), e.reason or L.NO_REASON))
            Refresh()
        else
            ns:AskAdd()
        end
    elseif cmd == "config" or cmd == "options" then
        ns:OpenOptions()
    elseif cmd == "test" then
        ns:Test()
    elseif cmd == "loot" then
        ns.Good:Test()
    elseif cmd == "roll" then
        ns.Roll:Test()
    elseif cmd == "reset" then
        ns:ResetPositions()
    elseif cmd == "lang" then
        local arg = rest:lower()
        if arg == "" or arg == "auto" then settings.locale = nil else
            for c in pairs(ns.Locales) do if c:lower() == arg then settings.locale = c end end
        end
        local code = ns:ApplyLocale(settings.locale)
        Say(L.LANG_SET:format(ns.Locales[code]._name, code))
        Refresh()
    else
        Say(L.HELP1)
        Say(L.HELP2)
    end
end

function MilkshaksonNinjas_OnAddonCompartmentClick(_, button)
    if button == "RightButton" then ns:OpenOptions() else ns:Toggle() end
end
