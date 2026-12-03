---
name: pixel-ui-design
description: >
  Pixel-art UI design for Castle Defender's HUD, cards, panels, buttons and icons drawn in code at
  320×180. Use when designing or redrawing any HUD element, panel, button, badge, tooltip or UI
  icon, when the owner says the UI looks flat, ugly or "not in the mood", or when reviewing a diff
  in `scripts/ui/` or `scripts/gfx/pixel_icons.gd`.
---

# Pixel UI design

The goal is a HUD that reads at a glance on a phone and feels like the castle it sits on: carved
wood, stone and parchment, not flat rectangles over the map. Rules of the project (graphics only in
code, colours only from `Palette`, whole pixels, 8 px font, touch targets) are in `CLAUDE.md`; this
skill is how to make the result look good inside them. Generic HUD rules (anchors, safe areas,
event-driven HUDs) live in `game-ui-ux`; Control-node API in `godot-ui-control`.

## Steps

1. **Read the decisions.** `docs/castle-defender-vault/Interfejs.md` and the UI ADRs it links
   (`ADR/0063-pixel-ui-kit-i-ramki-epok.md` and later). Done when you know where the element
   lives (top bar, right column, corner, card, full-screen panel) and which thumb reaches it.
2. **Find the kit.** Draw with `PixelUi` (`scripts/gfx/pixel_ui.gd`): `framed_button`,
   `framed_icon_button`, `panel`, `ribbon`, `popup`, `screen_backdrop`, `divider`, `count_badge`,
   `alert_dot`, and the `DIM_*` tokens. Panels without their own age field take the material from
   `PixelUi.theme_age`; `Hud.paint_button` is the panels' shortcut to `framed_button`. Add a new
   primitive to the kit instead of drawing a one-off frame in a panel. Done when your element calls
   the kit for every frame, button, badge and backdrop.
3. **Mock it up before code** for any visible change. Render a 320×180 mock-up at 4× with
   nearest-neighbour from `Palette` colours (a short Python/PIL script in the scratchpad, never
   committed) and show it to the owner over the real castle screenshot or terrain colours. Done
   when the owner accepted the mock-up; the mock-up is not an asset and never enters `assets/`.
4. **Build it** following the reference below. Done when every rule in "Review checklist" holds.
5. **Prove the layout in tests.** Layout is static functions returning `Rect2` (see
   `Hud.column_rect`, `Hud.card_rects`); test that rects fit in 320×180, stay inside the safe
   content bounds, keep ≥12×12 px targets and do not overlap. Done when `test_<ui class>.gd`
   covers the new rects.

## Reference

### Style targets (from the owner's reference)

The owner's reference is chunky, warmly lit pixel-art icons on a muted taupe/brown ground. Copy
the *technique*, never the pixels:

- **Outline**: 1 px darkest colour of the object's own ramp (`WOOD[0]`, `SHADOW` for stone),
  never pure black, never missing. Selective outline is allowed on the lit side (one step lighter).
- **Ramp**: 3–4 tones per material (dark, base, light, highlight). Two tones read as flat.
- **Light** from top-left: lit edges top and left, shadow bottom and right, one or two highlight
  pixels (`INK` or the lightest ramp tone) on glossy parts (metal, glass, coin, apple).
- **Readable silhouette first**: the icon must be recognisable as a solid shadow shape before any
  shading. Test by filling it with one colour.
- **No pillow shading** (light from the centre outwards) and no 1-pixel noise; clusters of ≥2 px.
- **Warm UI ground**: panels sit on dark wood/parchment tones, not on neutral grey.

### Sizes

| Use | Size | Notes |
|---|---|---|
| Inline in text, resource bar | 7×7 | fits the 8 px line; outline + 3 tones max |
| Unit, class, good badges | 5×5 | silhouette + 2 tones; never the only cue |
| Menu and card buttons | per ADR 0063 | bigger icons get the full 4-tone ramp |

Draw icon patterns as strings in `PixelIcons` (legend → palette colour), bake once into an atlas
`ImageTexture` and blit regions. Never `set_pixel` per frame.

### Tokens

Use named constants, never inline numbers, for: backdrop alpha (one value for full-screen panels,
one for floating cards, one for bars), spacing (multiples of 2 px; 4 px outer padding, 2 px
between icon and label, 3 px between buttons), and frame colours. A token used twice belongs in the
kit; a second value for the same role is a bug.

### Frames by age

Frames, buttons and card borders take their material from the player's age (ADR 0063): age I
wood and thatch, age II wood with shingle, age III limestone with red tile, age IV grey stone
with slate. Pick the ramp through one function of the age (like `Palette.FLAG_ACCENTS`), never by
`if age == …` scattered over panels. Text colour (`INK`) and status colours (`VALID`, `ACCENT`)
stay the same in every age so meaning never changes.

### Anatomy

- **Frame (9-slice drawn in code)**: outer 1 px dark outline, 1 px lit bevel on top/left, 1 px
  shadow bevel on bottom/right, flat fill inside, optional 2×2 corner rivets/studs. Build it from
  `draw_rect` strips so it scales to any whole-pixel size without stretching.
- **Button**: frame + centred label or icon. States: normal; pressed (bevels swapped, content
  moved 1 px down); disabled (fill one step darker, label `WOOD[0]`, no bevel); highlighted for the
  tutorial (`TutorialHints.draw_frame`). Every state differs in shape or value, not only hue.
- **Icon button**: icon on a dark well, label always reachable (tooltip on press or a label
  beside the column), never icon-only for an action the player meets for the first time.
- **Card** (building tapped): title row with the building's name and level, body lines, action
  row of buttons. The card anchors to the bottom centre and leaves the tapped building visible.
- **Badge**: count or alert dot in `ACCENT` with a 1 px dark outline, at the top-right of the
  owner element, capped at `9+`.
- **Backdrop**: `Color(Palette.SHADOW, <token>)` over the map; the bottom message bar stays visible.

### Readability

- Text is always `INK` (or a status colour) on a dark fill, never on the map directly; shadowed text
  (`PixelFont.draw_text(..., shadow = true)`) when it must sit on art.
- Hierarchy through position and value, not size: there is one font size. Title in `INK`, status
  in `THATCH[2]`, body in `WOOD[3]`, missing cost in `ACCENT`.
- Check every label with `PixelFont.text_width` against its box; long Polish words wrap or get a
  shorter label, never overflow.
- Status never by colour alone: pair green/red with a word, icon or shape.

### Review checklist

- [ ] Colours only from `Palette`, alpha only via `Color(Palette.X, token)`.
- [ ] Positions, sizes and offsets are whole pixels; no rotation, no scaling of sprites.
- [ ] Frames, buttons, badges and backdrops come from the kit; no copy of `paint_button` in a panel.
- [ ] Icons: outline, 3–4 tone ramp, top-left light, clean silhouette.
- [ ] Frame material follows the age; text and status colours do not.
- [ ] Every target ≥12×12 px, inside content bounds, away from the screen edge.
- [ ] Every button has distinct normal, pressed and disabled looks.
- [ ] Textures baked once and cached; `_draw` only blits and draws rects.
- [ ] Layout rects tested; mock-up accepted by the owner for visible changes.
