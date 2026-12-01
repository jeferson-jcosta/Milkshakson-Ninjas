-- Release notes shown once after an update (MilkshaksonUI:WhatsNew) and by the
-- "What's new" button in Options. Newest first; en = English, pt = Portuguese.
-- At each release: add the new version on top (from CHANGELOG.md).
local ADDON, ns = ...

ns.NOTES = {
    { v = "1.0.0",
      en = {
        "**Welcome to Ninjas!** Your own list of loot ninjas, plus help with every drop.",
        "**Ninja in your group:** a warning as soon as someone from your list joins, and a **NINJA** line with the reason on their tooltip.",
        "**Caught in the act:** when someone wins by Need an item that is not for their class, one click marks them (player, item and reason).",
        "**Good loot alert:** what you receive of the rarity you choose, Bind on Equip or an upgrade pops up as a card for a few seconds.",
        "**Roll helper:** on a BoE roll, see what each member chose and get a suggestion once everyone has rolled (someone Need -> Need, else Greed). It never rolls for you.",
        "**Your list:** search, items taken, edit or **copy the reason**, Alliance / Horde colors.",
        "Try it: `/ninja loot`, `/ninja roll`, `/ninja test`. Everything is also in Options > Milkshakson > Ninjas.",
      },
      pt = {
        "**Bem-vindo ao Ninjas!** Sua própria lista de ninjas de loot, e uma ajuda em cada drop.",
        "**Ninja no grupo:** aviso assim que alguém da sua lista entra, e uma linha **NINJA** com o motivo no tooltip dele.",
        "**Pego no flagra:** quando alguém ganha por Need um item que não é da classe dele, um clique marca (jogador, item e motivo).",
        "**Alerta de loot bom:** o que você recebe da raridade escolhida, BoE ou upgrade aparece num card por alguns segundos.",
        "**Ajudante de rolagem:** numa rolagem de BoE, veja o que cada membro escolheu e receba uma sugestão quando todos rolarem (alguém deu Need -> Need, senão Greed). Nunca rola por você.",
        "**Sua lista:** busca, itens levados, editar ou **copiar o motivo**, cores da Aliança / Horda.",
        "Teste: `/ninja loot`, `/ninja roll`, `/ninja test`. Tudo também em Opções > Milkshakson > Ninjas.",
      } },
}

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or "?"
end

function ns:ShowWhatsNew(force)
    local UI = MilkshaksonUI
    if not (UI and UI.WhatsNew) then return end
    UI:WhatsNew({ title = "Ninjas", addon = ADDON, accent = ns.Theme and ns.Theme:Get().accent, version = Version(), notes = ns.NOTES,
        db = MilkshaksonNinjasDB and MilkshaksonNinjasDB.settings, lang = ns.localeCode, force = force })
end

-- Options > About: the addon's description (About.lua, same text as the README / CurseForge page)
function ns:ShowAbout()
    local UI = MilkshaksonUI
    if not (UI and UI.About and ns.ABOUT) then return end
    UI:About({ title = "Ninjas", addon = ADDON, accent = ns.Theme and ns.Theme:Get().accent, version = Version(), about = ns.ABOUT, lang = ns.localeCode })
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    f:UnregisterAllEvents()
    ns:ShowWhatsNew(false)
end)
