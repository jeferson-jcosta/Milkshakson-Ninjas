-- Options panel: Options > AddOns > Milkshakson > Ninjas
local _, ns = ...
local L = ns.L

function ns:BuildOptions(db)
    local UI = MilkshaksonUI
    if not UI then return end
    local R = function() if ns.Refresh then ns.Refresh() end end
    local root = UI:NewPanel("Ninjas", L.CFG_DESC)
    if UI.FairPlay then UI:FairPlay(root, ns.localeCode) end -- fair play notice (all Milkshakson addons)
    -- settings grouped in tabs (lib v16; older lib: one long page with sections)
    local function Tab(name, section)
        if UI.Tab then return UI:Tab(root, name) end
        UI:Section(root, section or name)
        return root
    end

    local p = Tab(L.CFG_WARN)
    UI:Check(p, L.CFG_GROUP, nil, function() return db.warnGroup end, function(v) db.warnGroup = v end)
    UI:Check(p, L.CFG_TOOLTIP, nil, function() return db.tooltip end, function(v) db.tooltip = v end)
    UI:Check(p, L.CFG_SUGGEST, L.CFG_SUGGEST_TIP, function() return db.suggest end, function(v) db.suggest = v end)
    UI:Check(p, L.CFG_SOUND, nil, function() return db.sound end, function(v) db.sound = v end)
    UI:Buttons(p, {
        { L.CFG_OPEN, function() ns:Toggle(true) end },
        { L.ADD_BUTTON, function() ns:AskAdd() end },
        { L.CFG_TEST, function() ns:Test() end },
        { L.CFG_RESET, function() ns:ResetPositions() end },
    })

    p = Tab(L.CFG_LOOT)
    UI:Check(p, L.CFG_LOOT_ON, L.CFG_LOOT_TIP, function() return db.lootAlert end, function(v) db.lootAlert = v end)
    UI:Note(p, L.CFG_LOOT_Q)
    UI:Radio(p, { { 0, L.Q_OFF }, { 2, L.Q2 }, { 3, L.Q3 }, { 4, L.Q4 } },
        function() return db.lootQuality end, function(v) db.lootQuality = v end)
    UI:Check(p, L.CFG_LOOT_BOE, nil, function() return db.lootBoE end, function(v) db.lootBoE = v end)
    UI:Check(p, L.CFG_LOOT_UP, L.CFG_LOOT_UP_TIP, function() return db.lootUpgrade end, function(v) db.lootUpgrade = v end)
    UI:Slider(p, L.CFG_LOOT_SEC, 3, 60, 1, "%d s", function() return db.lootSeconds end, function(v) db.lootSeconds = v end)
    UI:Check(p, L.CFG_LOOT_ALL, L.CFG_LOOT_ALL_TIP, function() return db.lootAll end, function(v) db.lootAll = v end)
    UI:Buttons(p, { { L.CFG_LOOT_TEST, function() ns.Good:Test() end } })

    p = Tab(L.CFG_ROLL)
    UI:Check(p, L.CFG_ROLL_ON, L.CFG_ROLL_TIP, function() return db.rollHelper end, function(v) db.rollHelper = v end)
    UI:Check(p, L.CFG_ROLL_BOE, nil, function() return db.rollBoEOnly end, function(v) db.rollBoEOnly = v end)
    UI:Note(p, L.CFG_ROLL_ALLPASS)
    UI:Radio(p, { { "greed", L.R_GREED }, { "pass", L.R_PASS } }, function() return db.rollAllPass end, function(v) db.rollAllPass = v end)
    UI:Slider(p, L.CFG_ROLL_LAST, 0, 30, 1, "%d s", function() return db.rollLastSec end, function(v) db.rollLastSec = v end, L.CFG_ROLL_LAST_TIP)
    UI:Buttons(p, { { L.CFG_ROLL_TEST, function() ns.Roll:Test() end }, { L.CFG_ROLLS_TEST, function() ns.Roll:TestMany() end } })
    UI:Check(p, L.CFG_DICE, L.CFG_DICE_TIP, function() return db.diceOn end, function(v) db.diceOn = v end)
    UI:Buttons(p, { { L.CFG_DICE_OPEN, function() ns.Dice:Open() end }, { L.CFG_DICE_TEST, function() ns.Dice:Test() end } })

    p = Tab(L.TAB_GENERAL, L.CFG_LOOK)
    UI:Buttons(p, { { L.ABOUT, function() if ns.ShowAbout then ns:ShowAbout() end end }, { L.WHATS_NEW, function() if ns.ShowWhatsNew then ns:ShowWhatsNew(true) end end } })
    if UI.Tab then UI:Section(p, L.CFG_LOOK) end
    UI:Note(p, L.CFG_THEME)
    UI:Radio(p, { { "auto", L.CFG_THEME_AUTO }, { "alliance", L.CFG_THEME_ALLIANCE }, { "horde", L.CFG_THEME_HORDE } },
        function() return db.theme or "auto" end, function(v) db.theme = v; ns.Theme:Apply() end)

    UI:Section(p, L.CFG_LANGUAGE)
    UI:Language(p, ns, db, R)
    UI:Support(p)

    ns.optionsPanel = root
    ns.optionsCategory = UI:Register(root, "Ninjas")
end

function ns:OpenOptions()
    if MilkshaksonUI then MilkshaksonUI:Open(ns.optionsCategory) end
end
