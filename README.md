# 🥷 Milkshakson - Ninjas

> **Loot ninja list and loot helper for WoW: Forever** — know who ninja-looted you, get warned when they join your group, never miss a good drop, and roll Need / Greed with the group's choices in front of you.

![WoW: Forever](https://img.shields.io/badge/WoW-Forever%201.60.1-orange) ![License: MIT](https://img.shields.io/badge/license-MIT-blue) ![Languages](https://img.shields.io/badge/lang-English%20%7C%20Portugu%C3%AAs-green)

## 🥷 Ninja list
- **Warning when a ninja joins your group** (party or raid), with the reason.
- **NINJA: reason** on the player's tooltip.
- **Catches Need ninjas:** someone wins by Need an item not for their class (set pieces, class gear) — mark them in one click.
- List with search, class colors, items each one took, edit or **copy the reason**.

## 💎 Good loot alert
- What you receive of the **rarity you choose**, **Bind on Equip** or an **upgrade** pops up as a card for a few seconds (hover for the tooltip, Shift+click to link).

## 🎲 Roll helper
- On a BoE roll, see **what each member chose** (several items at once: one card each); once everyone rolled it suggests: someone Need → **Need**, else **Greed**.
- **It never rolls for you** — you click.
- **/roll for an item:** the raid leader says "roll for [item]", or sends a raid warning with just the item, and a window ranks everyone's `/roll` (first roll only), with who is winning and your place.

## 🎨 Your way
- **Alliance / Horde** colors, **What's new** after each update, English and Português.

## 🤝 Fair play
This addon follows the game's rules: it only shows what the game already tells you, and every action needs your own click. No automation, no unfair advantage: play fair and respect the other players.

## ⌨️ Commands
| Command | |
| --- | --- |
| `/ninja` (`/mninja`, `/ninjas`) | show / hide the list |
| `/ninja add [name] [reason]` | add (no name = your target) |
| `/ninja loot` · `/ninja roll` · `/ninja rolls` · `/ninja test` | test the alert, the roll box, the suggestion |
| `/ninja dice` | the /roll window |
| `/ninja config` | options |

Every command is also a button in the addon's window or options page (Options > AddOns > Milkshakson).

## 🔌 Optional integrations
Pawn (upgrades), Milkshakson-Phone (Loot chat). Everything works with the game alone.

## 📦 Install
CurseForge app, or download the zip from [Releases](../../releases) and extract it into `World of Warcraft\_forever_\Interface\AddOns`.

---

## 🇧🇷 Português (Brasil)

**Lista de ninjas de loot e ajudante de loot para o WoW: Forever** — saiba quem te ninjou, seja avisado quando ele entrar no grupo, não perca um drop bom e role Need / Greed vendo o que o grupo escolheu.

### 🥷 Lista de ninjas
- **Aviso quando um ninja entra no seu grupo** (grupo ou raide), com o motivo.
- **NINJA: motivo** no tooltip do jogador.
- **Pega ninja de Need:** alguém ganha por Need um item que não é da classe dele (peças de set, itens de classe) — marque com um clique.
- Lista com busca, cores de classe, itens que cada um levou, editar ou **copiar o motivo**.

### 💎 Alerta de loot bom
- O que você recebe da **raridade escolhida**, **BoE** ou **upgrade** aparece num card por alguns segundos (passe o mouse para o tooltip, Shift+clique para linkar).

### 🎲 Ajudante de rolagem
- Numa rolagem de BoE, veja **o que cada membro escolheu**; quando todos rolarem, sugere: alguém deu Need → **Need**, senão **Greed**.
- **Nunca rola por você** — quem clica é você.
- **/roll por um item:** o líder diz "roll for [item]", ou manda um aviso de raide só com o item, e uma janela ordena o `/roll` de cada um (só o primeiro vale), com quem está ganhando e a sua posição.

### 🎨 Do seu jeito
- Cores da **Aliança / Horda**, **Novidades** a cada atualização, inglês e português.

### 🤝 Jogo limpo
Este addon segue as regras do jogo: só mostra o que o próprio jogo já informa, e toda ação precisa do seu clique. Sem automação, sem vantagem injusta: jogue limpo e respeite os outros jogadores.

**Comandos:** `/ninja` (`/mninja`, `/ninjas`) mostrar / esconder a lista · `/ninja add [name] [reason]` adicionar (sem nome = seu alvo) · `/ninja loot` · `/ninja roll` · `/ninja rolls` · `/ninja test` testar o alerta, a caixa de rolagem, a sugestão · `/ninja dice` janela do /roll · `/ninja config` opções

---

**More Milkshakson addons for WoW: Forever / Mais addons Milkshakson:** Ready Quests, Run Away Little Girl, Phone, Rivals, Trader.

MIT License · by JJC

## 🌐 Translation packs

English and Portuguese come with the addon (Options > Language; Auto follows your game client). Another language can come from a separate addon, without changing this one: it fills

```lua
MilkshaksonLocalePacks = MilkshaksonLocalePacks or {}
MilkshaksonLocalePacks["Milkshakson-Ninjas"] = MilkshaksonLocalePacks["Milkshakson-Ninjas"] or {}
MilkshaksonLocalePacks["Milkshakson-Ninjas"].deDE = { _name = "Deutsch", --[[ keys of Locales/enUS.lua ]] }
```

Missing keys stay in English. Named `Milkshakson-Translations`, it loads before the addon. Names of the game's things (zones, dungeons, items) always come from the game, in your client's language.
