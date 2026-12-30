# Changelog

## Unreleased
- **Fix: "Good loot" for an item someone else got** (raid): with the loot window open, an item leaving it counted as yours. Now it must really be in your bags (or the game must say you received it).
- **/roll tracker:** when the raid leader says "roll for [item]" or sends a raid warning with just the item, a window shows the item and everyone's `/roll`, highest first, with who is winning (or tied) and your place. Only each player's first roll counts (more are marked), other ranges than 1-100 come after, arrows show the last 10 items. It only reads the chat, it never rolls. Option in the roll tab (on), `/ninja dice`.

## 1.2.1
- **Roll choices marked again:** names written differently by the loot line and by the group (no-break space, first name only on one side) are matched; the game itself is asked which group member a name is. Before, those choices (Greed...) were not marked.

## 1.2.0
- **Several rolls at once:** all open rolls are in one window ("Rolls (n)"), a card per item: rarity stripe, icon, time bar (green → yellow → red), each member's choice, the suggestion and the Need / Greed / Pass buttons. Each loot line is tied to its own roll by the game's drop id, so two items (even two of the same item) no longer mix their choices.
- **Test several rolls:** Options button "Test several rolls (group of 5)" and `/ninja rolls`: three items at once (two of them the same), choices arriving per item, one running out of time. Nothing is sent to the game.
- **Right player count:** the box only counts the people in your group (5-player group → x/4). Lines from players who are not in the group, from an earlier loot or "You" (in Portuguese "Você") no longer add fake members (it showed 1/8 in a group of 5).

## 1.1.2
- **Options in tabs:** the settings page is grouped in tabs (one subject per tab) instead of one long page; the open tab is kept when you change the language (shared MilkshaksonUI v16).

## 1.1.1
- **Translation packs:** a separate addon (for example "Milkshakson-Translations") can add a new language without changing this one; the language picker in the options lists it (shared MilkshaksonUI v15, see README).

## 1.1.0

- **Every loot shows too:** besides the good loot cards, everything else you receive (skinning, boxes, corpses, fishing...) shows as a small loot toast under them (rarity bar and glow, icon in a rarity frame, name, item kind, count badge): slides in, fades out after a few seconds; the same item again adds to its count (it flashes gold). Option "Show every loot too" (on).

- **Windows fit your monitor:** on a smaller screen (or a bigger UI scale) a window bigger than the screen gets smaller / scaled down to fit and stays inside the screen; again when the resolution or UI scale changes (shared MilkshaksonUI v14).

- **Fix: roll box stuck on "waiting"** while the loot chat showed every choice: names written as player links / with colours or realm are read; a roll whose item link was missing at the start is matched by item name; someone not in the list when the roll started is added; the loot history of the encounter is read again every second while a roll is open. Diagnostics of the last roll events kept in SavedVariables (`rollLog`).

- **What's new window redesigned:** header in the addon's theme color with its icon, a card per version, headings, quotes and bullets (shared MilkshaksonUI v13). README with emoji headings.
- **Theme switch in the window header** (faction crest, left of the gear): click Alliance / Horde, right click back to your faction. Shared Theme.lua updated.
- **Fair play notice** at the top of the options page (and in About): the addon follows the game's rules, only shows what the game already tells you, every action needs your own click. MilkshaksonUI v12.

## 1.0.0
- **About** button in Options: what the addon does and its commands, in your language (same text as the GitHub and CurseForge pages). MilkshaksonUI v11.
- First public release (GitHub + CurseForge). **What's new** popup after updates (Options > "What's new").
- **Alliance / Horde theme** for the windows (Options > Appearance: my faction / Alliance blue / Horde red), like Trader and Phone.
- **Ninja list restyled**: dark window with a red title band, ninja icon, options gear and close; nick box + Add and a search box with a magnifier; rows with the class color bar and icon, name - realm, a red badge with how many items they took, the reason, and the last item with its date on the right; striped rows, hover highlight, thin scroll bar. Icon buttons per row: **copy the reason** (opens it selected, Ctrl+C), edit the reason, remove.
- Good loot alert restyled as a loot toast: quality accent bar and glow, icon with a quality border, "GOOD LOOT" label, name in the quality color, reasons as colored pills, a thin bar with the time left; slides in, fades out; stays while the mouse is over it. Hover shows the item tooltip (falls back to the item ID), Shift+click links it in chat. The test uses an item you wear.
- Texts follow the language chosen in the addon (test names, roll buttons, rarity names), not the game client's.
- **Good loot alert**: an item you receive of the chosen rarity or better (Rare by default), Bind on Equip, or an upgrade (Pawn, else item level) shows at the top of the screen for a while (12 s, drag to move, click to close, hover for the tooltip), with a sound; also in Milkshakson-Phone's Loot rolls chat when Phone is installed. Options section "Good loot".
- **Roll helper** (suggests, never rolls for you): on a group roll for a Bind on Equip item (option: every item) a box shows the item, each member's choice as it comes in and, once everyone else chose, the suggestion — someone Need -> Need, else Greed (all passed -> Greed or Pass, option); with few seconds left it suggests with what it has. Need / Greed / Pass buttons on the box roll with your click. Options section "Roll helper". `/ninja loot`, `/ninja roll` test them.
- Options: changing the language changes the options page right away (it used to need /reload) — MilkshaksonUI v9.

## 0.1.0
- First version: ninja list, group warning, tooltip line, suggestion after a Need win on an item for another class.
