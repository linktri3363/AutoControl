# AutoControl
A Windower addon for Puppetmaster: save and swap automaton attachment sets, track burden, and time
attachment abilities.

Based on AutoControl by Nitrous (Ricky Gall) and Nifim, from the official Windower addons. Maintained by Linktri.

**Abbreviations:** `//acon`, `//autocontrol`

## Commands
| Command | What it does |
|---|---|
| `help` | Show this list |
| `setlist` | List your saved automaton sets |
| `saveset <name>` | Save the current head, frame and attachments as `<name>` |
| `equipset <name>` (or `equip`, `e`) | Equip `<name>`. Deactivates the automaton first if it's out, then reactivates it |
| `attlist <name>` | Show the attachments in `<name>` |
| `list` | Show what's equipped right now |
| `add <slot> <attachment>` | Equip one attachment in slot 1-12 (deactivate first) |
| `maneuvertimers` (or `mt`) | Turn the attachment ability timers on or off |

When you equip a set with a known name, AutoControl also reminds you which maneuvers to use (from
BG-Wiki's String Theory guide).

### Burden tracker
| Command | What it does |
|---|---|
| `fonttype <name>`, `fontsize <size>`, `pos <x> <y>` | Font and position |
| `bgcolor <r> <g> <b>`, `txtcolor <r> <g> <b>` | Colors |
| `settings` | Show the current settings |
| `show` / `hide` | Show or hide the tracker |

## Fixed from the original
- Equipping no longer crashes when your automaton or the set has an empty slot or no head/frame.
- `add` works (it called a function that didn't exist, and attachment names never matched).
- `maneuvertimers` now really turns the attachment ability timers on and off, and is saved.
- `help`, `show`/`hide` and the burden settings work on any job.
- The ability timers and burden tracker no longer error while zoning or on other jobs.
- Set names are case-insensitive. `setlist` counts attachments correctly.
- The Deactivate cooldown message shows seconds.
