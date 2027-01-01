# Architecture

Flutter owns all data and rules. Unity only draws, and reports touches.

```
plan JSON ─► ApartmentPlan ─► ApartmentScene (boxes) ─┐
catalog JSON ─► FurnitureType ─► ShapePart list ──────┼─► 2D canvas (Flutter)
Design (items, wall colours) ◄─ EditorController ─────┴─► UnityLink ─► FlatBridge (Unity)
                                      ▲                                    │
                                      └──────── tap / drag / drop ─────────┘
```

- `app/lib/src/core` has no widgets. `placement.dart` is the only place that decides
  what may stand where; a drag in 3D is checked by the same code as a drag in 2D.
- `ApartmentScene` turns any plan into plain boxes with the openings already cut out, so
  new plans, and later user-drawn ones, need no Unity change.
- Furniture is built from primitives listed in `shapes.dart`. The 2D symbol and the 3D
  model come from the same parts and cannot disagree. Real 3D models can replace them
  later per piece; size, footprint and rules stay in the catalogue.

## Look of the 3D

`PrimitiveMesh` makes the shapes (rounded boxes, cushions, turned legs, lampshades) and
`SurfacePattern` computes seamless wood, fabric and tile textures at start-up. A part's
`Finish` picks the texture and gloss in `Materials.cs`; `main`, `fabric` and `grain` take
the colour the user chose. No model or image files are shipped.

## Coordinates

Plan: cm, x right, y up the page, z height. Unity: `(x/100, z/100, y/100)`.
`quarterTurns` is counter-clockwise on the plan, which is `-90°` yaw per turn in Unity.
At rest a piece's back faces +y.

## Messages

JSON strings to `FlatBridge.Receive`:

| type | fields | meaning |
|---|---|---|
| `ping` | | ask for `ready`; Unity outlives the screen that shows it |
| `load` | `scene` | rebuild the empty flat, drop all items |
| `put` | `id x y z turns ok rug parts` | add or rebuild a piece |
| `move` | `id x y z turns ok` | `ok: false` tints it red |
| `remove`, `select` | `id` | |
| `paint` | `rooms: [{room, color}]` | |
| `floor` | `rooms: [{room, color, finish}]` | `finish` is a `FloorKind`; `threshold` is the floor under doors |
| `doors` | `doors: [{id, open, end, positive}]` | `end`: hinged at the higher end; `positive`: opens towards higher coordinates |
| `walls` | `h` | Height of the walls in cm in the view from above; walking always shows them whole |
| `camera` | `mode: orbit \| walk` | orbit cuts the walls at 120 cm |
| `walk` | `x y` | joystick, -1..1 |

From Unity: `ready`, `tap {id}`, `drag {id, x, y}`, `drop`, `door {id}` (a door was tapped),
`near {id}` (the door the walker stands at, empty when none),
`at {x, y, lookX, lookY}` (where the walker is and what they look at; new pieces go there).
A `tap` with no id carries `hit, x, y`, which picks the room.

The scene's `barriers` are invisible boxes in every opening that leads out of the flat.
A walk always starts at the entrance. During a drag Unity never
moves the piece itself (it only shows the door areas): it shows the snapped position Flutter sends back.

## Builds without Unity

`--dart-define=UNITY=true` turns the 3D view on. Without an export in
`app/android/unityLibrary`, Gradle compiles the stand-in classes in
`app/android/app/src/noUnity`, because the bridge loads Unity's classes at launch.

## Assumptions made where the plan has no data

- **Door swing:** unknown. Each door gets an assumed one (into the room, against the
  nearer side wall; `DoorSwing.assumed`) which the user can flip; the choice is saved with
  the design. A square of the door's width on both sides (60 cm at passages) turns red while
  a piece is dragged, but furniture is allowed there. New pieces are put elsewhere if possible.
- **Balcony door:** sliding, as confirmed by the project owner, so it has no such area.
- **Corridor:** at least 60 cm must stay free beside anything placed in it.
- **Furniture sizes:** typical market sizes, not specific products.
- **Not shown:** bathroom window, plumbing and electrical points, beam drops.

## Limits

- Walls and rooms must be parallel to x or y; other plans are refused when loading.
- Furniture turns in 90° steps.
- Designs are kept on the device only.

## Sharing

`app/lib/src/share` takes a design out of the app and back in. `SharedDesign` wraps
`Design.toJson()` untouched, with the design's name and the flat's number.

- **File:** `<name>.odasala`, JSON `{"schema": "oda-w-sala-file/1", "app", "name", "unit", "design"}`.
- **Link:** `https://<SHARE_BASE>/#/d/<payload>` (the web build, 2D only; set with
  `--dart-define=SHARE_BASE=`) or `odawsala://d/<payload>` for the installed app. The payload is a
  version character, then base64url of the zlib-packed JSON. Format `1` packs with a preset
  dictionary in `share_doc.dart` that must never change, and rounds numbers to 0.01 cm.
  A dozen pieces make a link of about 430 characters, sixty recoloured ones about 2900.
- **Picture:** the plan drawn off-screen by `share_image.dart` with the same floor and furniture
  painters as the editor, under the design's name and over the app's.
- **Coming in:** `design_import.dart` has the file picker and `IncomingLinks` (on `app_links`).

## Third-party

`unity/Assets/Settings`, the two URP assets beside it and `unity/ProjectSettings` started
from the example project of flutter_embed_unity (MIT, © 2023 James Allen). Cairo is under
the OFL, see `app/assets/fonts/OFL.txt`.

## Pieces and designs

A catalogue entry names a shape; `core/designs.dart` lists the designs of each shape, the
first being the default. A design is a function of width, depth and height, so resizing
rebuilds the piece rather than stretching it; `buildParts` stretches only at sizes the
design was not drawn for. A saved item keeps just what differs from the catalogue: size,
design, material and colours. Pieces marked `on_top` stand on any surface under them and
move with it.

A shape may also have options (`shapeOptions`), such as the side, backrest and seat depth of
the L-shaped sofa. They reach the design's builder and the footprint, and are saved like
the size.

Only metals and mirrors reflect their surroundings in 3D; everything else is matte.

## Mirrored flats

The flats of a floor are mirror images of one plan. `PlanFlip` (`x`: left-right, `y`:
front-back) names an orientation, and `ApartmentPlan.flipped(flip)` gives the plan in it:
rooms, walls, columns and openings mirrored within the plan's bounds, ids kept. A flip is
always counted from the plan file, so `flipped` does not add up. Scene, placement rules,
door swings and the messages to Unity read the plan object and need to know nothing more.

`assets/plans/index.json` says which flat gets which orientation: `units_per_floor`
(default 4) and `unit_flips`, one `[x, y]` pair per flat in the order they are numbered
(default none, x, y, both). `PlanSummary.flipForUnit(n)` and `floorOfUnit(n)` read them;
flats count from 1. `generation` (`new` or `old`) and `bedrooms` describe the model.

A `Design` records its `flip`, and its coordinates are those of the flipped plan. Old
saves have no `flip` and mean the plan as drawn. `Design.flippedTo` moves a design to
another orientation: positions are mirrored, turns reversed (x: `t → -t`, y: `t → 2 - t`),
a piece with a `side` option gets the other side, and doors the user set keep opening
towards the same room and wall. Where `DoorSwing.assumed` has no reason to prefer one way,
it picks the mirror image of what it picks in the plan as drawn.

## Saved designs

A `Project` (`lib/src/projects`) is a named design with the flat number it was made for.
`ProjectStore` keeps each under `project.<id>` and the ids under `projects.index`, so the
save at every change writes one entry. Entries that cannot be read are skipped and left
in storage. The first listing turns a `design.<planId>` key, from when there was one
design per plan, into a project and leaves the old key alone.
