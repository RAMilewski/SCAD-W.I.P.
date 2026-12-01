# Recovery: demo overlay scaling work (session of 2026-11-26)

All code changes from this session were **reverted** after this folder was made.
This folder holds everything needed to pick the work back up.

## The problem

`@super` overlays in `RtC_Auto.demo` are 1920x1080 PNGs authored for
`@mainwin size 1920 1080`. At any other 16:9 size they drift, because
`_Superimpose.paintEvent` in `BelfrySCAD/src/belfryscad/window/demo_player.py`
stretches the image uniformly over `window.rect()`, while parts of the window
keep a fixed height.

## Measured facts (macOS, Retina, your real settings)

| Window    | Top band | Middle (panes) | Bottom band |
|-----------|---------:|---------------:|------------:|
| 1920x1080 | 64       | 989            | 27          |
| 1600x900  | 64       | 809            | 27          |
| 1280x720  | 64       | 629            | 27          |

- Top band = toolbar row (40) + TabBarToolBar row (24). Bottom band = status bar (27).
  Both are fixed at every size. (The earlier guess of 71/20 had the right total, 91, but the wrong split.)
- These are in points; on Retina, 1 pt = 2 screen pixels, which a 1280-wide video brings back to 1 pixel per point.
- The offscreen test platform gives a 99 px top band, so band heights must be measured live, never hardcoded.
- Horizontal: no code needed. At every size you follow `RtC/Alignment.png`: you drag the viewport's
  left edge to the red line (x = 900 * W/1920) and use Cmd+/Cmd- until the editor's
  wrap line sits just left of the red line.

## What was implemented (now reverted): three-band drawing

`code/three_band_overlay.patch` (apply from the `BelfrySCAD/` repo root with
`git apply "../Demo Sandbox/recovery/code/three_band_overlay.patch"`):

- `paintEvent` draws the image in three horizontal slices: the top `T` rows
  at height `T`, the bottom `B` rows at height `B`, the rows between stretched to
  `H - T - B`; the whole image scales across by W/1920. Falls back to a plain stretch
  if the image or window is too small to have bands.
- `_window_bands(window)` measures T and B from the live widgets: an in-window
  menu bar, visible docked top/bottom toolbars, and the status bar.
- A new test, `test_super_keeps_the_toolbar_and_status_bar_rows_at_their_height`, was
  confirmed to fail against the old plain stretch. All 37 demo player tests passed with the change.
- All three stripes are drawn on purpose: `Blue.png` (title backdrop) and `Layout.png`
  have content in every band row, and must keep covering the toolbars and status bar.

Full files: `code/demo_player.py.MODIFIED`, `code/test_demo_player.py.MODIFIED`.
`code/demo_player.py.ORIGINAL` is the file the patch applies to.

**The patch applies to commit `5ccc05e`** (`@editfontsize` and `@viewport` committed,
upstream merged). It was rebuilt on 2026-11-28, each time a new directive was committed, because
every one of those changes added tests to the end of `tests/test_demo_player.py`. With
it applied, all 55 demo player tests pass. If `main` moves again, check with `git apply --check`
first. Expect a conflict in the test file, or in the `demo_player.py` import lines
(the patch adds `QRect`, `QMainWindow` and `QToolBar`). Keep both sides.

## Results (screenshots/)

- `shot_1920_new.png`: 1080p, the origin arrow lands on the cube's corner.
- `shot_1280_new.png`: 720p with the change: the arrow is about 1-2 pt high and about 11 pt left.
- `shot_1280_old.png`: 720p with the old stretch: about 3-4 pt high and about 11 pt left.
- `frame40.png`: a frame from `RtC/RtC.mp4`, used for the first estimate.

The old and new stretches agree near image y = 760 (old draws above that too high, by up to
about 21 pt just under the toolbars; below it too low, by up to about 9 pt near the status bar).
The origin arrow is at about y = 830, so it barely changes; overlays near the top of the panes
gain the most.

## The open question you were thinking about: the @view all mismatch

At 1280x720, width scales by 0.667 but the panes' height by 0.636 (the fixed 91 pt
don't shrink). `@view all` fits the model by height, so the model shrinks by 0.636
while overlay x positions scale by 0.667. Features in the 3D view land about 5% closer
to the viewport centre than the overlay expects: about 11 pt for the origin arrow
(about 11 pixels in a 1280x720 video, about 22 Retina pixels on screen).

Options:
1. **Taller window (recommended, no code):** H = 91 + 989 * W/1920, so both
   factors match: 1280x750, 1600x915. Crop or letterbox the recording to 16:9.
2. Zoom the viewport about 1.048x after `@view all`: fixes horizontal positions, but the model ends up about 5% too tall.
3. Accept it: about 11 pt at 720p, 0 at 1080p.

A follow-up question: could resizing the viewport fix it, independently of the red line? Only
partly. `@view all` sizes the model by the viewport's **height** (the field of view is
vertical; `Camera._frame_bounds_projected` in `engine/renderer.py`), so width only moves the
model's centre, not its scale. Moving the viewport's left edge about 20 pt left of the red line
would make one chosen point (e.g. the origin) exact, but every other point stays off by about 3%
of its distance from it. Scaling the overlay's middle band uniformly (0.636) instead needs the
overlay pushed against the right edge, with the red line at about 631 (not 600) and a 59 pt
uncovered strip on the editor side: that is the same as a 1221x720 window.

Other known limits: the "Editor" dock title strip doesn't scale, so code lines sit about
6-8 pt lower at 720p. Editor text size is now handled by `@editfontsize` (below).

## @editfontsize (implemented and committed: `82028b6 Add @editfontsize`)

`@editfontsize n` sets the editor text of the tab in front to `n` points, so a demo can
scale its text to its `@mainwin size` instead of using Cmd+/Cmd- during the Alignment pause.

- Fractions work (`@editfontsize 8.7`), via `setPointSizeF`; Cmd+/Cmd- only step whole points.
- The minimum is 6, the same as Cmd-. A missing, non-numeric, extra, `over`, or too-small
  argument is rejected when the script loads, with its line number.
- Per tab and not saved, like Cmd+/Cmd-. The `editor/fontSize` preference (default
  **13 pt Menlo**; you haven't changed it) is untouched, Reset Font Size returns to it, and
  Cmd+ steps up from a demo size (20 -> 21).
- Works the same on every platform: it sets the font directly, not by sending keystrokes.
- Not recorded: Record Demo Script doesn't write `@editfontsize`; add it by hand.
- Code: `CodeEditor.set_font_size()` in `window/editor.py`; the parser rule and
  `_do_editfontsize` in `window/demo_player.py`; a row in `docs/editor.md`; tests in
  `tests/test_demo_player.py` (parse, 5 rejected forms, and a live 13 -> 8.7 -> 20 check).

Sizes to start from (13 pt at 1080p), then fine-tune by eye so the column guide
(Preferences > Editor > Column guide, default column 80) sits just left of the red line:

| Window    | 13 x scale        | Start with             |
|-----------|-------------------|------------------------|
| 1600x900  | 13 x 0.833 = 10.8 | `@editfontsize 10.8`   |
| 1280x720  | 13 x 0.667 = 8.7  | `@editfontsize 8.7`    |

## @viewport (committed: `5ccc05e`, replacing `dab9287 Add @viewportleft`)

`@viewport EDGE n` moves one edge of the 3D view, with EDGE `left`, `right`, `top` or
`bottom`. `n` is **always measured from the main window's top-left corner**, as an overlay
is drawn: x for left and right, y for top and bottom, in the units of `@mainwin size`. So
`@viewport right 1800` means x = 1800, not 1800 from the right. Every value can be read off the
1080p overlay and scaled the same way: x * W/1920 or y * H/1080. A right or bottom edge flush
with the window equals the window's width or height.

- It resizes the panes docked on that side of the viewport with `QMainWindow.resizeDocks`.
  A resize only takes effect once Qt lays the window out, so it measures and corrects up to four
  times, 50 ms apart.
- If it can't reach `n`, the console says where the edge stopped and why ("the panes'
  minimum sizes stop it", or "no pane is docked on its <edge>"), and the demo continues.
- Accepts a whole number, 0 or more; `over` is rejected. It isn't recorded by Record Demo Script.
- **`@viewportleft` is gone**: it's rejected with the line number like any unknown directive,
  so change old scripts to `@viewport left`. (`dab9287` had been pushed; `5ccc05e` replaces it.)
- Tried on your real layout: `left` lands exactly (1920x1080 -> 900, 1280x720 -> 600,
  1600x900 -> 750). Your layout has panes only on the left, so `right` and `bottom` report
  "no pane is docked" and leave the edge alone. At 1280x720 the left edge's reachable range is
  about 387-960 (Editor minimum width 387, viewport minimum width 320).
- One-pixel note: with `@viewport left 900`, the edge lands exactly on the red line's x. When you
  lined it up by hand, the edge was at 901; use `@viewport left 901` for that.
- Code: the parser rule, the `_VIEWPORT_EDGES` table, `_do_viewport` and the help lines in
  `window/demo_player.py`; a row in `docs/editor.md`; tests in `tests/test_demo_player.py`
  (parse, 9 rejected forms including the old spelling, and a live test moving the left, right
  and bottom edges, with "stopped" messages for the top, too-far-left and no-pane cases).

With `@editfontsize`, the Alignment setup can go in the script instead of a `@pause key`:

```
@mainwin size 1280 720
@viewport left 600       // red line: 900 * W/1920
@editfontsize 8.7        // 13 * W/1920, then fine-tune by eye
```

| Window    | `@viewport left` (900 x W/1920) | `@editfontsize` (13 x W/1920) |
|-----------|---------------------------------|-------------------------------|
| 1920x1080 | 900                             | 13                            |
| 1600x900  | 750                             | 10.8                          |
| 1280x720  | 600                             | 8.7                           |

The grey line is the column guide, not where text wraps: x = text left edge + N widths of
"0" in the current font. Only the font size and N move it; the pane width doesn't. Real
wrapping (Edit > Word Wrap, off by default) happens at the pane's right edge.

## scripts/ (throwaway; run from `BelfrySCAD/src` with `../.venv/bin/python`)

All three use a temporary copy of your settings and never save the layout.
- `measure_bands.py`: prints the toolbar, dock, viewport and status bar geometry at three sizes.
- `shoot.py W H new|old OUT.png`: plays a mini demo with three overlays and saves a screenshot
  of the window (`old` patches back the plain stretch). It has `SANDBOX` hardcoded.
- `play_720.py`: plays `RtC_Auto.demo` interactively at 1280x720 (the size line is changed in memory only).

## Transcript

- `session_transcript.md`: readable (long tool outputs truncated).
- `session_transcript_raw.jsonl`: the complete raw session log.

To resume in a new session: "Read `Demo Sandbox/recovery/README.md` and pick up where we left off."
