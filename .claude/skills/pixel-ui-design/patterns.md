# Pixel UI patterns (reference for `pixel-ui-design`)

What the #673 stack actually built, so the next screen reuses it instead of inventing a variant.
History and the owner's decisions behind each piece: `docs/castle-defender-vault/Przebudowa UI.md`.

## Kit: `PixelUi` (`scripts/gfx/pixel_ui.gd`)

Static, stateless, whole-pixel `Rect2`, age passed in (or `PixelUi.theme_age` for panels without
their own age field; `main.gd` sets it with `Hud.age`).

| Need | Call | Notes |
|---|---|---|
| Material of the age | `frame_ramp(age)` | `[dark, fill, light bevel, rivet]`; the only place that branches on age |
| Bare frame | `frame(ci, r, age, active, disabled)` | also an empty placeholder (portrait frame on the attack card) |
| Text button | `framed_button` | label centred, no shadow; `Hud.paint_button` is a wrapper |
| Main action (Atakuj) | `accent_button` | fill `Palette.FLAG_ACCENTS[age]`, `INK` label; one per screen |
| Rewarded ad button | `watch_button(ci, r, label, age, active)` | `accent_button` with the 7×7 gold play icon before the label; measure with `watch_button_width` |
| Action button (icon instead of label) | `action_button(ci, r, icon, label, age, active, disabled, accent)` | 48×16 with 12×12 `PixelIcons.ACTION` (Zwiad, Planuj, Wróć), tooltip while pressed, `accent` for the main action |
| Button with cost | `cost_button(ci, r, label, res, age, active, disabled, short)` | label + 7×7 resource icon (Losuj 5 + coin), `short` = number in `ACCENT` |
| Icon button + tooltip | `framed_icon_button`, `framed_tooltip_left` | HUD column, 20×20 with 12×12 icon |
| Arrow button | `framed_arrow_button` | build preview nudges |
| Tab on a panel | `tab` | active joins the panel by `TAB_JOIN`, inactive sits `TAB_DROP` lower |
| Panel / card body | `panel(ci, r, age, active)` | border `PANEL_BORDER` (3 px), text inset `PANEL_PAD`; `active` = chosen card (light fill, `INK` outline and text) |
| Close cross | `close_cross(ci, r, col)` | 7×7 X on a corner button (ruler, Settings); `ACCENT` = cancel an order (Kolejka) |
| Pixel mark | `mark(ci, at, rows, col)` | 3-row string marks (`ResearchPanel.CHECK_MARK`), e.g. tick on a beaten bot castle |
| Shelf with goods | `shelf(ci, r, age)` | dark stall with a `SHELF_H` plank; `ShopPanel.pile_positions` stacks 12×12 shop icons on it |
| Title | `ribbon(ci, owner, title, age, centered, icon)` | rises `RIBBON_RISE` above the panel; measure with `ribbon_rect` |
| Popup | `popup(ci, view, box, title, icon)` | backdrop + panel + ribbon |
| Progress bar | `frame(ci, bar, age, true)` + fill rect | sunken frame, fill `FLAG_ACCENTS[age]` (or `ACCENT` for a loss), centred text with shadow (`ResultPanel` destruction bar) |
| State tile | `frame(ci, r, age, false, not met)` + `mark` | met = light frame with a `CHECK_MARK` in the top-right corner, unmet = dark frame and icon at `ICON_DISABLED_ALPHA` (report goals) |
| Full-screen panel | `screen_backdrop`, `screen_bar` | bottom message bar stays visible |
| Counts and alerts | `count_badge` (`9+`), `alert_dot` | top-right of the owner |
| Separator | `divider`, `divider_line` | |
| Coat of arms | `crest(ci, r, age)`, `crest_half` | heater shield, age material, flag-colour field; ruler portrait sits on it |
| Dim | `dim(ci, r, DIM_*)` | one `DIM_*` token per role; a new alpha for an old role is a bug |

New primitive → add it here with a token, then use it from every panel that needs it.

## Icons: `PixelIcons` (`scripts/gfx/pixel_icons.gd`)

Icons are string patterns: one string per row, one char per pixel, `.` transparent, every other
char a key of `LEGEND` (→ a `Palette` colour). Each family is a constant array baked once into an
atlas `ImageTexture` (`make_atlas(icons, size)`, cached in a static var) and blitted by region.

| Family | Size | Draw |
|---|---|---|
| `RESOURCES` | 7×7 | `draw_resource` (resource bar, cost rows) |
| `CLASSES`, `UNITS` | 5×5 | `draw_class(_badge)`, `draw_unit(_badge)` |
| `GOODS` | 7×7 | `draw_good` |
| `MENU` | 7×7 | `draw_menu` (inline strength icons, `AttackPanel.ARMY_ICON`) |
| `HUD_MENU` | 12×12 | `draw_hud_menu` (right column) |
| `SETTINGS` | 12×12 | `draw_settings` (horn on/off, tutorial, bell, Google G and Discord pad in `INK`, reset, bug, reports) |
| `FLAGS` | 10×8 | `draw_flag` (PL, EN; own atlas because the cell is not square) |
| `ACTION` | 12×12 | `draw_action` (button icons: scout eye, plan shield+sword, back arrow) |
| `BATTLE`, `WAGON`, `SCROLL`, `HOURGLASS`, `LOCK` | 5–7 | one `draw_*` each |
| `TRAPS` | 6×6 | `draw_trap` (map, fits an 8 px cell with a 1 px frame) |

Adding an icon or family:

1. Draw the silhouette first, then outline in the material's darkest tone, 3–4 tones, light from
   the top-left (rules in `SKILL.md`). Order of entries follows the game enum (`TrapConfig`,
   `UnitTypes.Unit`), so the index is the enum value.
2. A colour that is not in `LEGEND` goes into `Palette` first (`Palette.UI` + a named const, ADR
   0065 allows at most 2 new UI colours; `TRAP` used one), then gets a free `LEGEND` char.
3. Add `_x_atlas` + `draw_x` next to the existing ones; never `set_pixel` in `_draw`.
4. Test: count equals the enum count, every row has the size, every char is in `LEGEND`
   (`test_plan_marks.test_trap_icons_and_color` is the template).

## Small marks drawn as strings

Corner state marks on tiles (`ResearchPanel.CHECK_MARK`, `BUSY_MARK`, `LOCK_MARK`, 3 rows, `X` =
ink) sit in tile corners: tick and hourglass top-left, lock bottom-right, star top-right. Test them
against the *ink* box of the text (`PixelFont.CAP_TOP`, `CAP_H`, width − 1), not the 8 px line box.

## Map markers: `PlanMarks` (`scripts/gfx/plan_marks.gd`)

Used by the attack planner and the defence overlay; pure pixel geometry, so it is testable and
deterministic.

- Strokes are 1 px with a 1 px `OUTLINE` (`Palette.SHADOW`). The owner rejected 2 px arrows as too
  thick; keep `HEAD` 4, `CHEVRON` 3.
- `route`: stroke, `diamond` at waypoints, `head` at the target (8 directions, `direction8`),
  squad number in a `badge` at the start.
- `patrol`: dashed (`DASH`) closed loop, chevrons at segment midpoints for direction, diamonds at
  points. No numbers on patrol points: they clashed with squad numbers.
- `post`: squad post with unit glyph and number; `trap`: 6×6 icon in `Palette.TRAP` frame (orange,
  never `ACCENT` red, which means blocked); `zone`: `dashed_frame` + light fill.
- `defence(...)`: the whole defence overlay in one call from `main.gd`.

## Screen patterns

- **Bottom panel** (Attack, Defence): one `panel` above the message bar and below the right
  column; description line on top (`AttackPanel.info_rect`), tiles below. Taps on the panel outside
  tiles return `Target.PANEL` and do nothing, so they never reach the map. Shared geometry lives
  in `AttackPanel` (`panel_rect`, `TILE_IN`, `draw_squad_tile`); `DefensePanel` delegates to it.
- **Squad tile**: unit glyph, `"n×count"`, an optional state mark on the right (`mark_col`):
  `VALID` ready, `ACCENT` problem, none when there is nothing to say. Pair colour with position,
  never colour alone for a different meaning.
- **Description line**: `"1. Topornik: Szturm frontalny"` left in `INK`, start and retreat right in
  `THATCH[2]`. When both do not fit, shorten the right side (`AttackPanel.info_right`), not the
  name.
- **Picker list** (manoeuvres): `picker_box` panel with a ribbon title, rows in frames with two text
  lines (`PICK_H` 19, text at y + 2 so it never touches the frame), lock for unavailable, tick for
  chosen, "Więcej" row instead of a page counter.
- **Cost row "masz/trzeba"**: `RecruitPanel.draw_requirements(ci, at, right, items, suffix)` with
  items from `resource_items` / `trap_items`; missing amounts in `ACCENT`; when the row does not
  fit, goods drop their names (`requirement_row_width(items, named)`). Used by Army, Research,
  Defence traps.
- **Card in a corner** (attack general card): `panel` with an empty `frame` placeholder for a
  portrait 24×32, lines at `PixelFont.LINE` steps beside it, each after a 7 px icon
  (`CARD_ICON_W` = icon + gap); the whole card is one tap target.
- **Main action**: `accent_button`, separated from the order buttons by `ATTACK_GAP` (3 px).

## Gotchas found on screenshots

- Dark text on an active (light) fill disappears: active tiles and rows draw `INK`.
- Text rows touching their frame: give rows 1–2 px of air and test `inner.encloses(row)`.
- A whole-plan validation run per tile paints every tile red (e.g. "Wóz bez trasy"): validate one
  order with only its own unit (`AttackPanel.order_state`).
- Long Polish labels: measure every variant in a test (all units × all manoeuvres × squad 9),
  then shorten the text, never the font.
- Godot 4.7: a type alias like `const V := Vector2i` does not work as a constructor; write
  `Vector2i(...)`.

## Screenshot check

Every visible change is shown to the owner as a real render before tests and PR:

1. A capture script (`extends SceneTree`, kept in the scratchpad, never committed) builds the
   screen with fixed data, awaits 3 × `process_frame` and `RenderingServer.frame_post_draw`, then
   saves `root.get_texture().get_image()` to `OS.get_environment("CAP_OUT").path_join("name.png")`
   (`CAP_OUT` is a directory, not a file).
2. Copy it into the project only for the run:
   `cp <scratchpad>/cap.gd ./_cap.gd && CAP_OUT=<dir> xvfb-run -a godot --rendering-driver opengl3 --path . --script res://_cap.gd; rm -f _cap.gd`
3. Upscale ×3 with nearest neighbour (PIL) and send it; set fixed data (e.g. `scout_note`) the
   way `main.gd` would, or the shot shows text the game never draws.
