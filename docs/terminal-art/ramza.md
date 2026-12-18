# RAMZA · The move before battle

**A selected** · [All eight portraits](gallery/README.md) · [Design manual](README.md) · [Research notes](research.md)

Two scenes explore what a single Eidolon could look like with a full
terminal to itself. Both keep the tied hair, blue cloak and gold trim.
The [compact card proofs](#compact-card-proofs) remain available below.

## A · The Northern Sky

RAMZA looks across the water toward a castle at sunset. The line of stars
continues his gaze. Follow it to the light over the keep.

![RAMZA in profile, with a gold-lit ponytail and blue cloak against the sunset. A constellation leads to a distant castle.](gallery/ramza-block.png)

[Plain ASCII](../../art/portraits/ramza.txt) · [Color line art](../../art/portraits/ramza-line.ans) · [Color blocks](../../art/portraits/ramza-block.ans)

<details>
<summary>See the hand-drawn ASCII lines in color</summary>

![The same view drawn with slashes, punctuation and thin lines of gold and blue.](gallery/ramza-line.png)

</details>

**Selected pattern.** Keep the face large and let the setting change with
the member. Locke looks toward a hidden pass. Orran records the stars.

## B · The Next Move

RAMZA stands on a floating field. A bright route winds across the
tiles before it reaches a red standard. He has yet to take the first step.

![A small cloaked tactician faces a red flag across a moonlit field of floating tiles. A cyan route links them.](ramza/standard-block.png)

[Plain ASCII](ramza/standard.txt) · [Color line art](ramza/standard-line.ans) · [Color blocks](ramza/standard-block.ans)

<details>
<summary>See the hand-drawn ASCII lines in color</summary>

![A field drawn with punctuation, asterisks and diamonds. The tactician stands at the beginning of the route.](ramza/standard-line.png)

</details>

**Family pattern.** Give every member a small stage and show the moment
they make a decision. The action is easy to follow. The face has fewer
cells to convey character.

## View the expanded artwork in a terminal

Use an 80-column or wider terminal with at least 32 visible rows. Each
command displays one still. The color editions use 24-bit ANSI color.
Block art also needs a monospace font that joins adjacent half blocks.
The PNGs above are renderings of the terminal text.

```sh
cat art/portraits/ramza.txt
cat art/portraits/ramza-line.ans
cat art/portraits/ramza-block.ans
cat docs/terminal-art/ramza/standard.txt
cat docs/terminal-art/ramza/standard-line.ans
cat docs/terminal-art/ramza/standard-block.ans
```

## Compact card proofs

The first 12 × 6 studies fit the current CLI. They show how the identity
can survive in a small roster card when there is no room for a landscape.

```text
    A   The tactician       B   The standard

          ▄███▄                    ┏━━━┓
        ▄██▀▜██▙                   ┃ ◆ ┗━┓
       ▟▀▌●  ●▐█                   ┣━━━┓ ┃
      ▝▘╭──╮╭──╮                ▄▄▀┃▀▄▄┗━┛
       ▟▌○┄┄┄┄◆▐▙             ▐█▄▄ ○ ▄▄█▌
       ▝╰──╯╰──╯▘              ▀▀▀███▀▀▀
```

Both drawings use a hollow circle and a solid diamond. With the name
covered, which tells you more about the planner?

### A · The tactician

A young tactician with tied-back hair holds a folded map. The dashed line
runs from the starting circle to the chosen diamond. The route is still
on paper, ready for someone else to carry out.

- **Across the roster**, draw a portrait with a recognizable silhouette and
  one gesture. Locke leans forward to follow a trail. Ignis peers through
  level lenses. Vary the head shape, posture and prop with the person.
- **The map can read as a book.** Keep the dotted route legible and reserve
  the quill for Orran.

```text
╔════════════════════════════════════════════════════════════════╗
║ RAMZA  ·  planner  ·  v1.2.0  ·  shipped                       ║
╠══════════════╦═════════════════════════════════════════════════╣
║     ▄███▄    ║ Methodology  RAMZA v1.0                         ║
║   ▄██▀▜██▙   ║ Cycle        RS→S→P→E→C→T→R→A                   ║
║  ▟▀▌●  ●▐█   ║ Tokens       900 / 3500                         ║
║ ▝▘╭──╮╭──╮   ║                                                 ║
║  ▟▌○┄┄┄┄◆▐▙  ║ Handoffs                                        ║
║  ▝╰──╯╰──╯▘  ║   ↑  upstream    locke                          ║
║              ║   ↓  downstream  vivi, orran                    ║
║              ║   →  lateral     ignis, nashu                   ║
╚══════════════╩═════════════════════════════════════════════════╝
```

### B · The standard

A folded flag bearing a diamond marks one position on a raised tactical
tile. The pole and circle share column six. The step in the cloth balances
the weight of the tile and keeps the flag distinct from the card frame.

- **Across the roster**, give each member a personal object on a common
  terrain tile. The object changes, the base stays. Think of Orran's quill
  and Nashu's magnifier side by side.
- **The flag can mean a checkpoint reached.** The emblem communicates
  a chosen location more clearly than the person who chose it.

```text
╔════════════════════════════════════════════════════════════════╗
║ RAMZA  ·  planner  ·  v1.2.0  ·  shipped                       ║
╠══════════════╦═════════════════════════════════════════════════╣
║      ┏━━━┓   ║ Methodology  RAMZA v1.0                         ║
║      ┃ ◆ ┗━┓ ║ Cycle        RS→S→P→E→C→T→R→A                   ║
║      ┣━━━┓ ┃ ║ Tokens       900 / 3500                         ║
║   ▄▄▀┃▀▄▄┗━┛ ║                                                 ║
║ ▐█▄▄ ○ ▄▄█▌  ║ Handoffs                                        ║
║  ▀▀▀███▀▀▀   ║   ↑  upstream    locke                          ║
║              ║   ↓  downstream  vivi, orran                    ║
║              ║   →  lateral     ignis, nashu                   ║
╚══════════════╩═════════════════════════════════════════════════╝
```

### Inspect the compact cards at terminal size

Run this from the nexus root to compare the two captured cards in your
terminal font. A appears first. The word `shipped` describes RAMZA's roster
status. Both drawings are review copies.

```sh
sed -n '/^╔/,/^╚/p' docs/terminal-art/ramza.md
```

The compact cards above are the CLI's output with formatting escapes removed.
Each candidate was loaded as `ramza.txt` in a temporary copy of the art
directory. Both passed the art tests and rendered all six 12-cell rows
in the 66-column roster and acquisition cards. The monochrome roster
retained the art. Plain output showed the name, role and stats without the
art. Font checks used Menlo and JetBrains Mono Nerd Font.

The compact card uses A, the tactician. The separate recognition exercise
in the manual remains available for testing the set with readers.
