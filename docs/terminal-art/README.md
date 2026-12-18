# Eidolons terminal art design manual

[Portrait gallery](gallery/README.md) · [Research](research.md) · [RAMZA proofs](ramza.md)

The approved pattern is [A · The Northern Sky](ramza.md#a--the-northern-sky).
In the full portrait, give the person the foreground and let the landscape
show what caught their attention. On the roster card, keep one recognizable
outline and one detail that suggests the same action.

## 1. Start with the person

Each row is a drawing brief. The roles come from the [current team](../../README.md#meet-the-team).
The visual cues are suggestions for the artist. Choose one strong cue per
member and spend the remaining cells on the action.

| Member | Action to show | Distinctive cue | Keep separate from |
| --- | --- | --- | --- |
| **Locke** · scout | Trace a path to a find | Headband tails streaming back from a forward lean | Nashu stops to inspect one point. |
| **RAMZA** · planner | Choose the next move and leave a record | Tied hair or a field standard above a map | Orran records what happened. |
| **Vivi** · coder | Cast, check, repeat | Crooked hat with a broad brim over two lit eyes | Kupo has open space above the head. |
| **Orran** · scriber | Preserve a decision and its source | A quill rising from an open chronicle | RAMZA owns the tactical field. |
| **Ignis** · reasoner | Weigh two competing explanations | Paired spectacles joined at the bridge | Nashu uses a single lens. |
| **Nashu** · debugger | Isolate the clue that explains a failure | Pointed ears and one offset magnifier | Locke looks outward across the terrain. |
| **Kupo** · executor | Deliver one small, checked patch | A high pom above a compact winged shape | Gilgamesh fills the width. |
| **Gilgamesh** · generalist | Choose one tool from many | A fan of arms with one blade raised | Vivi's wide brim stays horizontal. |

Use the [roster display names](../../roster/index.yaml) exactly. CRYSTALIUM
is shared memory. Keep its geometric mark, the nexus banner and historical
SPECTRA and APIVR assets outside this eight-member pass.

## 2. Choose the scale

In a color terminal, `eidolons roster NAME` gives one member the full
terminal. Use the compact drawing for `eidolons roster`, individual
`--compact` cards and acquisition cards.

| Surface | Width × height | What the artist should preserve |
| --- | --- | --- |
| Roster sigil | 12 × 6 | One outline and one identifying detail |
| Full portrait | 78 × 30 including caption | The same identity, a visible action and a setting |

For the larger drawing, lead the eye from the character to a destination.
Reserve one area of calm sky or floor between them. Keep the brightest
accents on the face and the point of interest. Reuse a personal color or
costume detail across scales, even when the pose changes.

Draw the line version in printable ASCII. Color the same marks to check
whether the accents help. For a richer alternative, assign the upper half
of each cell to the foreground and the lower half to the background with
`▀`. At 78 × 27 the scene can hold 78 × 54 color samples. Redraw curves,
expressions and diagonals for each medium. Check the result at actual size.

Use a shared navy caption strip below the scene. Leave one blank row,
center the spaced uppercase name and class between two matching ornaments,
then leave one blank row. Shorten the ornaments to fit longer names.
Keep a separate palette for each setting. In [the gallery](gallery/README.md)
each scene lists four of its colors. In the default 256-color theme,
[one accent](../../cli/src/ui/theme.sh) carries through to the small card.

Keep the three terminal files in [art/portraits](../../art/portraits/),
using the canonical roster ID. Run the art linter before previewing edits.

| File | Contents |
| --- | --- |
| `NAME.txt` | Printable ASCII, 27 art rows, blank row and caption. Omit right padding and the last blank row. |
| `NAME-line.ans` | The same drawing padded to 78 columns, with color and the final blank row restored. |
| `NAME-block.ans` | A full-color scene drawn with spaces and `▀`, with the same caption as the line drawing. |

Allow only 24-bit foreground and background SGR sequences and a reset
at the end of each color row. Use UTF-8 with LF endings. For gallery
previews, render the ANSI files at 12 × 24 pixels per cell. Keep the
PNG previews in `docs/terminal-art/gallery/` and include a description.

## 3. Compose on the card grid

The [loader](../../cli/src/ui/art_loader.sh) gives each sigil **12 columns by
6 rows**. The [66-column card](../../cli/src/ui/card.sh) adds a space on both
sides and supplies the frame. The six rows start at the top of the body.
Extra stat rows extend below the drawing, so the bottom edge must work with
or without white space below it.

```text
    123456789012
 1  .....||.....   Set the highest point.
 2  .....||.....   Establish the outer contour.
 3  .....||.....   Place the focal detail.
 4  .....||.....   Leave air between the subject and its support.
 5  .....||.....   Show the gesture, tool or ground.
 6  .....||.....   Give the shape a deliberate ending.
```

The dots and bars are guides. Erase them before drawing. The axis runs
between columns 6 and 7. Mirror column `c` at `13 - c`. A single upright can
sit on either side of the axis. Keep it in that column until it ends.

1. **Block in the silhouette.** Mark the top, widest span and base. Give the
   subject a recognizable shape even if the interior is filled. A leaning
   figure can use a trailing tie or tool to balance the opposite edge.
2. **Cut back into the shape.** Preserve at least one readable gap, such as
   the space under a brim or between a standard and the field. Break up
   tall slabs with a change in width or weight.
3. **Add the one detail.** A pair of eyes can count as one feature. If two
   marks compete for attention, remove one and view the card again.
4. **Check the joins.** A continuous `╱` moves one column left per row
   going down. A `╲` moves right. For a shallower edge, step through
   half blocks or punctuation. Check where the eye actually joins the marks.

## 4. Keep the drawing portable

The project's “ASCII art” includes UTF-8 text graphics. Printable ASCII is
a useful subset. The existing fancy renderer also supports single-cell
Unicode strokes and blocks. Keep each proof readable in a single ink.

| Use | Start with | Example |
| --- | --- | --- |
| Contour | `/ \ _ - . '` or `╱ ╲ ─ │ ╭ ╮ ╰ ╯` | Pick one stroke family for a continuous edge. |
| Mass | `█ ▀ ▄ ▌ ▐` | Two half rows can define a fringe or lip. |
| Focus | `o * +` or `● ◉ ◆ ◇` | A single contrasting mark can fix a location. |
| Air | Ordinary spaces | Keep a visible cut between adjacent dark shapes. |

For compact sigils use the [lint palette](../../cli/tests/art-lint.sh) as the outer limit.
Exclude double-line borders, lettering, emoji, combining marks, tabs, ANSI
sequences and wide glyphs. Keep terminal colors in the theme. Never rely on
color to distinguish agents or signal a state.

**Asset format.** Save six UTF-8 lines with exactly 12 display cells each,
including ordinary spaces on the right. End the last line with one LF.
Preserve leading spaces and disable trimming for asset files. Padded spaces
are deliberate in the [current tests](../../cli/tests/art-lint.bats).
Markdown proofs can show the same right edge with a visible guide.

## 5. Review before replacing artwork

1. **Blind read.** Cover the labels and show the drawing to three people for
   two seconds each. Ask what they saw first. Aim for two independent matches
   on the subject. Record misleading readings. Then reveal the name and ask
   what action it suggests.
2. **Family check.** Compare outlines beside Vivi, Kupo and Gilgamesh at
   normal text size. Look again in monochrome, on light and dark backgrounds,
   and in two terminal fonts. Watch for closed gaps and drifting dividers.
3. **Card check.** Review an 80-column terminal with the full roster and the
   shorter acquisition card. Confirm that plain output keeps the member and
   role readable when the drawing disappears.
4. **Portrait check.** Compare the three editions at terminal size. Follow
   the sightline or gesture. Can you find the same point of interest in
   plain ASCII? Compare the scale and nameplate with RAMZA.

Run these from the nexus root.

```sh
bash cli/tests/art-lint.sh
bats cli/tests/art-lint.bats cli/tests/ui.bats cli/tests/roster.bats
EIDOLONS_NEXUS="$PWD" ./cli/eidolons roster orran
EIDOLONS_NEXUS="$PWD" ./cli/eidolons roster orran --compact
EIDOLONS_NEXUS="$PWD" ./cli/eidolons roster orran --portrait=line
EIDOLONS_NEXUS="$PWD" ./cli/eidolons roster orran --portrait=ascii
EIDOLONS_NEXUS="$PWD" FORCE_COLOR=1 bash cli/src/roster.sh
EIDOLONS_NEXUS="$PWD" FORCE_COLOR=1 EIDOLONS_THEME=plain bash cli/src/roster.sh ramza
EIDOLONS_NEXUS="$PWD" EIDOLONS_PLAIN=1 bash cli/src/roster.sh ramza
```

The [loader test](../../cli/tests/art-lint.bats) covers all eight agents,
the memory service and historical names. Four [compact assets are symlinks](research.md#what-the-existing-set-teaches-us).
Writing through one also changes the old file. The portrait command resolves
the current member name before loading a file, so it needs no extra copies.
