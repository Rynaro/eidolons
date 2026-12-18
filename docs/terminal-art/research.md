# Drawing at terminal size

**Research notes for the [Eidolons design manual](README.md)** · 18 December 2026

The smallest useful test is a card with its name covered. Can someone describe
what they see? A second test uncovers the name. Does the picture now make the
person's job easier to remember?

## What fits in 72 cells

| Technique | What it gives us | Where it breaks down |
| --- | --- | --- |
| ASCII line drawing, e.g. `/\`, `.-'` | Thin outlines leave room for a route, a page or a tool. A change from `_` to `-` moves a line within its cell. | Small gaps between strokes can open a contour. Check the joints in the target font. |
| Solid silhouettes, e.g. `#`, `M`, `█` | A strong outer shape is legible even when fine details disappear. | Uniform fill swallows the difference between a head, shoulders and base. Cut space back into the mass. |
| Half blocks, e.g. `▀▄`, `▌▐` | Two vertical samples per cell allow a low brow, a thin ledge or a bent tip. | Uneven line spacing can split connected shapes. One broken seam mustn't erase the subject. |
| Tone ramps, e.g. `░▒▓█` | A single step in tone can pick out a destination. | Multiple shading steps use up the contrast needed for recognition. A font can give them very different weights. |

Rowan Crawford's [*ASCII Graphical Techniques*](https://www.roysac.com/tutorial/rowanasciiarttutorial.html)
compares outlines, miniature drawings and filled shapes. The miniature examples
demonstrate how changing just the eyes changes the expression. Sean Gugler's
[drawing notes](https://the.sunnyspot.org/asciiart/docs/tips.html) suggest
placing the extrema and high-contrast boundaries first. For us that means
checking the silhouette before spending cells on hair, trim or sparks.

[Chafa's symbol renderer](https://hpjansson.org/chafa/) illustrates how far
one half block can go. Its [manual](https://hpjansson.org/chafa/man/) uses a
default cell width-to-height ratio of 1:2. At that ratio a 12-column, six-row
sigil looks roughly square. Sketching on a 12×12 grid and folding adjacent
rows into `▀`, `▄`, `█` or space gives a useful first pass. The font ultimately
determines the proportions.

## What the terminal changes

- **Width.** The [Unicode East Asian Width annex, §2](https://www.unicode.org/reports/tr11/#Scope)
  cautions that terminal emulators need their own width rules. Our
  [linter](../../cli/tests/art-lint.sh) counts wide and fullwidth characters as
  two cells and ambiguous ones as one. A passing file can still drift in a
  terminal configured for wide ambiguous symbols.
- **Color.** The [CLI Guidelines on output](https://clig.dev/#output) recommend
  restrained use of color and a way to turn it off. The
  [original theme](../../cli/src/ui/themes/default.sh) painted each sigil
  amber at 256 colors or cyan at eight. The new [card palette](../../cli/src/ui/theme.sh)
  assigns a distinct accent to each agent at 256 colors and retains the
  common fallback on eight-color terminals.
- **Reading order.** [W3C technique H86](https://www.w3.org/WAI/WCAG21/Techniques/html/H86)
  explains why a sequence of spoken characters loses the picture. Put a
  description beside each proof. The CLI already provides the member name and
  role independently and can omit all the art in
  [plain mode](../../cli/src/ui/theme.sh).

## What the existing set teaches us

The [roster](../../roster/index.yaml) contains eight agents plus CRYSTALIUM,
the memory service. In [the art directory](../../art/eidolons/), four new
names point at earlier files. The arrows below describe actual symlinks.

| Files or group | Before the redesign | Design consequence |
| --- | --- | --- |
| `locke → atlas`, `orran → idg` | Winged eyes and a ruled document | Give the scout and chronicler a personal detail that survives without a caption. |
| `ignis → forge`, `nashu → vigil` | Sparks and a watchful eye | Move away from illustrating the previous methodology names. Make comparison and investigation look different. |
| `ramza` | Three touching diamonds | The [original intent](../../CHANGELOG.md#L817) was a unit and a reachable tile. At card size the two can merge. Separate the actor or marker from the field. |
| `vivi`, `kupo`, `gilgamesh` | A wide hat, a high pom, a fan of arms | These give the eye three different outlines before it sees any faces. Preserve that distinction. |

The [earlier review](../../specs/ascii-art-redesign-refinement.md) recorded
drifting diagonals, a closed hood that looked like a coffin, and a figure
that looked like a tower. All three are errors a width check misses. Retain
the [original recognition and in-card checks](../../specs/ascii-art-redesign.md#t2--editorial-gates-reviewer-judgment-pr-checklist)
alongside mechanical validation.

### Why RAMZA is a useful pilot

[Square Enix's character guide](https://final-fantasy-tactics-the-ivalice-chronicles.square-enix-games.com/en-us)
introduces a knight apprentice. The [project's namesake note](https://github.com/Rynaro/Ramza/blob/616868641f0b758f0989b330fd2a995080559f2b/README.md#L5-L9)
emphasizes the survival of the record. The [planner persona](https://github.com/Rynaro/Ramza/blob/616868641f0b758f0989b330fd2a995080559f2b/PERSONA.md)
weighs alternatives, freezes criteria and hands the plan on. The interesting
moment to depict is the choice of the next move, before anyone executes it.
