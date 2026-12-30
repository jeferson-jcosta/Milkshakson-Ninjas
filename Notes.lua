-- Release notes shown once after an update (MilkshaksonUI:WhatsNew) and by the
-- "What's new" button in Options. Newest first; en = English, pt = Portuguese.
-- At each release: add the new version on top (from CHANGELOG.md).
local ADDON, ns = ...

ns.NOTES = {
    { v = "1.3.0",
      en = {
        "**/roll for an item:** when the raid leader or an assistant says \"roll for [item]\", or sends a raid warning with just the item, a window shows the item and everyone's `/roll`, highest first, with who is winning (or tied) and your place.",
        "**Fair count:** only each player's first roll counts (rolling again is marked), and other ranges than 1-100 come after. The arrows show the last 10 items. It only reads the chat: it never rolls for you.",
        "Try it with `/ninja dice test`. Turn it off in Options, on the roll tab.",
        "**\"Good loot\" for an item someone else got:** in a raid, an item leaving the loot window counted as yours. Now it must really be in your bags.",
      },
      pt = {
        "**/roll por um item:** quando o líder da raide ou um assistente diz \"roll for [item]\", ou manda um aviso de raide só com o item, uma janela mostra o item e o `/roll` de cada um, do maior para o menor, com quem está ganhando (ou empatado) e a sua posição.",
        "**Contagem justa:** só vale a primeira rolagem de cada jogador (rolar de novo fica marcado), e faixas diferentes de 1-100 ficam depois. As setas mostram os últimos 10 itens. Só lê o chat: nunca rola por você.",
        "Teste com `/ninja dice test`. Para desligar: Opções, na aba de rolagem.",
        "Correção: **\"Loot bom\" de item que outra pessoa pegou:** em raide, um item que saía da janela de saque contava como seu. Agora ele precisa estar mesmo nas suas bolsas.",
      } },
    { v = "1.2.1",
      en = {
        "**Roll choices not marked:** when the loot line wrote a player's name differently from the group list (invisible space, first name only), the choice (Greed...) was not shown. Names are now matched loosely, and the game itself is asked which group member a name is.",
      },
      pt = {
        "Correção: **escolhas não marcadas na rolagem:** quando a linha de loot escrevia o nome do jogador diferente da lista do grupo (espaço invisível, só o primeiro nome), a escolha (Greed...) não aparecia. Agora os nomes são comparados com tolerância, e o próprio jogo diz qual membro do grupo é aquele nome.",
      } },
    { v = "1.2.0",
      en = {
        "**Several rolls at once:** all open rolls in one window (\"Rolls (n)\"), a card per item: rarity stripe, icon, a time bar (green → yellow → red), each member's choice, the suggestion and the Need / Greed / Pass buttons. Each choice goes to its own item, even with two of the same item.",
        "**Test several rolls:** Options button \"Test several rolls (group of 5)\" or `/ninja rolls`: three items at once, choices arriving per item. Nothing is sent to the game.",
        "**Right player count:** only the people in your group are counted (group of 5 → x/4); players from outside the group, from an earlier loot or \"You\" no longer add fake members (it showed 3/8 in a group of 5).",
      },
      pt = {
        "**Várias rolagens ao mesmo tempo:** todas as rolagens abertas numa janela (\"Rolagens (n)\"), um cartão por item: faixa de raridade, ícone, barra de tempo (verde → amarelo → vermelho), a escolha de cada membro, a sugestão e os botões Need / Greed / Passar. Cada escolha vai para o seu item, mesmo com dois itens iguais.",
        "**Testar várias rolagens:** botão nas Opções \"Testar várias rolagens (grupo de 5)\" ou `/ninja rolls`: três itens ao mesmo tempo, escolhas chegando por item. Nada é enviado ao jogo.",
        "Correção: **contagem certa de jogadores:** só quem está no grupo conta (grupo de 5 → x/4); jogadores de fora, de um loot anterior ou \"Você\" não viram membros falsos (aparecia 3/8 num grupo de 5).",
      } },
    { v = "1.1.2",
      en = {
        "**Options in tabs:** the settings page is grouped by subject instead of one long page; the open tab is kept when you change the language.",
      },
      pt = {
        "**Opções em abas:** a página de configurações fica agrupada por assunto, em vez de uma página longa; a aba aberta continua ao trocar o idioma.",
      } },
    { v = "1.1.1",
      en = {
        "**Translation packs:** a separate addon can add a new language; the language picker lists it.",
      },
      pt = {
        "**Pacotes de tradução:** um addon separado pode adicionar um idioma novo; o seletor de idioma mostra ele.",
      } },
    { v = "1.1.0",
      en = {
        "**Every loot shows too:** besides the good loot cards, everything else you receive (skinning, boxes, corpses, fishing...) shows as a small loot toast under them: rarity bar and glow, item kind, count badge; the same item again adds to its count. Option \"Show every loot too\" (on).",
        "**Theme switch** in the window header: Alliance / Horde, right click back to your faction.",
        "**Fair play notice** in Options and About.",
        "**Windows fit your monitor** on smaller screens.",
        "**What's new** window redesigned.",
        "**Roll box stuck on \"waiting\"** while the loot chat showed every choice: player names with links, colours or realm are read, rolls are matched by item name when the link is missing, late members are added, and the loot history is read again every second while a roll is open.",
      },
      pt = {
        "**Todo loot aparece também:** além dos cards de loot bom, tudo o que você recebe (skinning, caixas, corpos, pesca...) aparece como um pequeno toast de loot embaixo deles: barra e brilho da raridade, tipo do item, contador; o mesmo item de novo soma no contador. Opção \"Mostrar todo loot também\" (ligada).",
        "**Troca de tema** no cabeçalho da janela: Aliança / Horda, botão direito volta à sua facção.",
        "**Aviso de fair play** nas Opções e no Sobre.",
        "**Janelas cabem no monitor** em telas menores.",
        "Janela de **novidades** redesenhada.",
        "Correção: **caixa de roll presa em \"aguardando\"** enquanto o chat de loot mostrava as escolhas: nomes com link, cor ou reino são lidos, o roll é achado pelo nome do item quando falta o link, membros que chegam depois entram, e o histórico de loot é relido a cada segundo enquanto há roll aberto.",
      } },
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
