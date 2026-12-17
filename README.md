# AutoControl
A Windower addon for Puppetmaster: save and swap automaton attachment sets, track burden, and time
attachment abilities.

Based on AutoControl by Nitrous (Ricky Gall) and Nifim, from the official Windower addons. Maintained by Linktri.

**Abbreviations:** `//acon`, `//autocontrol`

## The window (`//acon ui`)
Open it with `//acon ui` or the gold **Auto** One-Touch Button (bottom-left, in the row with the Hub, EB2, SB, Trust and DI buttons). Drag the button anywhere; drop it near another of those buttons and it snaps flush beside, above or below it. **[Btn]** in the window's title bar turns it on or off.

- **Left: the editor.** Head, frame, the 12 slots and elemental capacity. It starts as what your automaton
  has on. Click a slot to clear it.
  - **Equip on automaton** puts the editor's setup on (deactivating first if your automaton is out, then
    reactivating).
  - **Save** overwrites the set it came from. To save a new set, equip it, then `//acon saveset <name>`.
  - **Revert** resets the editor to what your automaton has on.
- **Right:**
  - **Sets:** your saved sets. Open one to **Equip** it or load it into the editor. Hover for its maneuvers.
    "on" marks the one your automaton is wearing.
  - **Attachments:** heads, frames and attachments by element, with their elemental cost. Click to add or
    remove. Green = in the editor, red = no room, grey = you don't own it.
  - **Burden:** live burden per element, seconds until it cools down, and overload risk.
- **[Owned]** hides parts you don't own. **[?]** hides the help. Drag the title bar to move it.
  Right-click a header to open or close every group.

**Elemental capacity** is your head's plus your frame's, plus up to +4 per element from Puppetmaster job
point gifts (`//acon ui capacity <0-4>` sets that bonus; it defaults to 4). Going over is shown in red and
warned about, but not blocked, since the game has the final say.

## Commands
| Command | What it does |
|---|---|
| `help` | Show this list |
| `button [on\|off\|reset]` | The gold Auto One-Touch Button: turn it on/off, or put it back at its starting spot |
| `setlist` | List your saved automaton sets |
| `saveset <name>` | Save the current head, frame and attachments as `<name>` |
| `equipset <name>` (or `equip`, `e`) | Equip `<name>`. Deactivates the automaton first if it's out, then reactivates it |
| `attlist <name>` | Show the attachments in `<name>` |
| `list` | Show what's equipped right now |
| `add <slot> <attachment>` | Equip one attachment in slot 1-12 (deactivate first) |
| `maneuvertimers` (or `mt`) | Turn the attachment ability timers on or off |
| `ui` | Open or close the window (`ui reset` moves it back; `ui capacity <0-4>` sets the gift bonus) |

When you equip a set with a known name, AutoControl also reminds you which maneuvers to use (from
BG-Wiki's String Theory guide).

### Burden tracker
Shown on screen while you're on Puppetmaster, in the same style as EnemyBar2: small bold text, no background.
Each element shows its burden, seconds until it has cooled off, and your overload chance. Numbers turn gold
when you can overload and red above 33%. Drag it by its **Burden** title.

| Command | What it does |
|---|---|
| `fonttype <name>`, `fontsize <size>`, `pos <x> <y>` | Font (default Grammara), size (default 8) and position |
| `txtcolor <r> <g> <b>` | Color for numbers with no overload risk |
| `settings` | Show the current settings |
| `show` / `hide` | Show or hide the tracker (it stays hidden until you show it) |

## Fixed from the original
- Equipping no longer crashes when your automaton or the set has an empty slot or no head/frame.
- `add` works (it called a function that didn't exist, and attachment names never matched).
- `maneuvertimers` now really turns the attachment ability timers on and off, and is saved.
- `help`, `show`/`hide` and the burden settings work on any job.
- The ability timers and burden tracker no longer error while zoning or on other jobs.
- Set names are case-insensitive. `setlist` counts attachments correctly.
- The Deactivate cooldown message shows seconds.

## Tests
`linkui.lua` is a copy of the shared LinkUI window toolkit (also used by MacroBuilder, bluGuide and Forge).
Its version is at the top of the file.

`pip install lupa`, then from this folder: `python tests/run.py tests/ui_smoke.lua`
