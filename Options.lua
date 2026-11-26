-- Options panel: Options > AddOns > Milkshakson > Ninjas
local _, ns = ...
local L = ns.L

function ns:BuildOptions(db)
    local UI = MilkshaksonUI
    if not UI then return end
    local R = function() if ns.Refresh then ns.Refresh() end end
    local p = UI:NewPanel("Ninjas", L.CFG_DESC)

    UI:Section(p, L.CFG_WARN)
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

    UI:Section(p, L.CFG_LANGUAGE)
    UI:Language(p, ns, db, R)
    UI:Support(p)

    ns.optionsPanel = p
    ns.optionsCategory = UI:Register(p, "Ninjas")
end

function ns:OpenOptions()
    if MilkshaksonUI then MilkshaksonUI:Open(ns.optionsCategory) end
end
