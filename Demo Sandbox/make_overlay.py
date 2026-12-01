#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["PySide6-Essentials"]
# ///
"""Turn a macOS window snapshot of BelfrySCAD, or an overlay drawn on one,
into a @super overlay.

A window snapshot (Cmd+Shift+4, then Space, then click) holds more than
@super draws over: a drop shadow on a transparent margin (unless Option
was held) and the 32 pt title bar. @super stretches its image over the
window's contents area only -- the area @mainwin size sets -- so an
overlay drawn on the raw snapshot lands stretched and shifted.

This script cuts the snapshot down to that contents area and scales it to
the overlay size (1920 x 1080 by default):

  1. drops the shadow: keeps only the fully opaque window;
  2. drops the title bar: keeps the bottom of the window whose height
     matches the aspect of --size (16:9 by default), which is what a
     window set with `@mainwin size 1920 1080` has below its title bar;
  3. scales the result to --size.

A screenshot of the contents area alone (no shadow, no title bar) is
taken as it is and only rescaled.

It also takes an overlay that is already drawn -- an arrow or a label on a
transparent background, like Origin_Arrow.png -- which has no window in it
to find. Its shape then says how it was made, and the same strips are cut
from it, keeping its transparency:

  * 16:9 (any size): already the contents area; only rescaled to --size;
  * a snapshot with its shadow (1.698 for a 1920 x 1080 window, e.g. an
    overlay drawn on one and then scaled to 1080 high, like 1834 x 1080):
    the shadow margins and the title bar are cut off;
  * a snapshot without its shadow (1.727 for 1920 x 1080): the title bar
    is cut off.

The shadow and title bar are a fixed number of points (shadow 23 left,
23 right, 16 top, 30 bottom; title bar 32), so their share of the picture
depends on the window's size: --window gives the @mainwin size the
picture was taken at (default 1920x1080).

--vp_only makes everything but the 3D viewport transparent: the toolbars,
the tab row, the docked panes on the left and the status bar. The
viewport runs from below the toolbar and tab rows (64 pt) to above the
status bar (27 pt), and from its left edge to the window's right edge.
The left edge is found from the picture (where the viewport's background
starts), or given in @mainwin points, as `@viewport left` gives it:
`--vp_only 900`. Give it for an overlay with a transparent background,
where there is no viewport background to find.

usage (from anywhere; uv supplies PySide6 on first run):
    ./make_overlay.py SNAPSHOT.png [-o OUT.png] [--size 1920x1080] [--window 1920x1080] [--vp_only [LEFT]]
    ./make_overlay.py Origin_Arrow.png -o Origin_Arrow_720.png --size 1280x720
    ./make_overlay.py ScreenShot.png -o Face_Labels.png --vp_only
or with any Python that has PySide6:
    python make_overlay.py SNAPSHOT.png [-o OUT.png] ...
    python make_overlay.py A.png B.png ...

Each output defaults to SNAPSHOT_overlay.png beside its input.
"""
import argparse
import os
import statistics
import sys
from collections import Counter

from PySide6.QtCore import Qt
from PySide6.QtGui import QColor, QGuiApplication, QImage, QPainter

# A macOS title bar is 28-32 pt; allow some slack either side before
# deciding the snapshot was not taken at the aspect asked for.
TITLE_PT_RANGE = (20, 44)

# macOS window snapshot geometry, in points (Retina doubles them).
SHADOW_PT = (23, 23, 16, 30)      # left, right, top, bottom
TITLE_PT = 32

# BelfrySCAD's rows above and below the viewport, in points, the same at
# every @mainwin size: the toolbar (40) and tab (24) rows, and the status bar.
TOP_BAND_PT = 64
BOTTOM_BAND_PT = 27

# How close an image's aspect must be to a layout's to be taken for it:
# an overlay scaled to 1080 high rounds its width, e.g. 1867 vs 1864.7.
ASPECT_TOLERANCE = 0.005

# A snapshot's window fills at least this much of it across and down (its
# shadow takes about 2.3% across and 4% down at 1920 x 1080).
WINDOW_FILL = 0.9


def opaque_bounds(img):
    """(left, top, right, bottom) of the fully opaque window, found along
    the middle row and column (the corners are rounded, the edges are not)."""
    w, h = img.width(), img.height()
    a = lambda x, y: img.pixelColor(x, y).alpha()
    row, col = h // 2, w // 2
    xs = [x for x in range(w) if a(x, row) == 255]
    ys = [y for y in range(h) if a(col, y) == 255]
    if not xs or not ys:
        raise ValueError("no opaque window found in the image")
    return xs[0], ys[0], xs[-1], ys[-1]


def has_window(img):
    """A window snapshot is a solid window filling all of the picture but a
    thin shadow margin; an overlay's solid parts (an arrow, a viewport
    picture) leave much more of it see-through."""
    try:
        left, top, right, bottom = opaque_bounds(img)
    except ValueError:
        return False
    return (right - left + 1) >= WINDOW_FILL * img.width() and \
        (bottom - top + 1) >= WINDOW_FILL * img.height()


def overlay_layouts(win_w, win_h):
    """(name, full width, full height, contents x, y) in points for each way
    an overlay can have been drawn, for a window of win_w x win_h points."""
    l, r, t, b = SHADOW_PT
    return [
        ("contents area", win_w, win_h, 0, 0),
        ("snapshot with shadow", l + win_w + r, t + TITLE_PT + win_h + b, l, t + TITLE_PT),
        ("snapshot without shadow", win_w, TITLE_PT + win_h, 0, TITLE_PT),
    ]


def find_viewport_left(img, ppp):
    """The x (pixels) where the viewport starts in a contents-area image of
    `ppp` pixels per point: where, along most rows of the middle band, the
    viewport's background colour first appears from the left."""
    w, h = img.width(), img.height()
    top, bottom = round(TOP_BAND_PT * ppp), h - round(BOTTOM_BAND_PT * ppp)
    # The background colour: the commonest colour down the viewport's right edge.
    samples = [img.pixelColor(w - 1 - round(8 * ppp), y)
               for y in range(top + round(20 * ppp), bottom - round(20 * ppp), max(1, round(4 * ppp)))]
    samples = [c for c in samples if c.alpha() == 255]
    if len(samples) < 10:
        return None
    bg = Counter(c.rgb() for c in samples).most_common(1)[0][0]
    bg = QColor.fromRgb(bg)
    near = lambda c: c.alpha() == 255 and abs(c.red() - bg.red()) + \
        abs(c.green() - bg.green()) + abs(c.blue() - bg.blue()) <= 24
    run = max(2, round(3 * ppp))
    starts = []
    for y in range(top + round(30 * ppp), bottom - round(30 * ppp), max(1, round(4 * ppp))):
        row = [near(img.pixelColor(x, y)) for x in range(w)]
        for x in range(w - run):
            if all(row[x:x + run]):
                starts.append(x)
                break
    if len(starts) < 10:
        return None
    return statistics.median_low(starts)


def viewport_only(contents, win_pt_w, left_pt):
    """`contents` (the contents area of a window win_pt_w points across) with
    all but the viewport made transparent. Returns it and the left edge in
    points used."""
    ppp = contents.width() / win_pt_w
    if left_pt is None:
        x = find_viewport_left(contents, ppp)
        if x is None:
            raise ValueError("can't find the viewport's left edge in the picture "
                             "(no viewport background to find); give it, e.g. --vp_only 900")
        left_pt = round(x / ppp)
    if not 0 <= left_pt < win_pt_w:
        raise ValueError(f"--vp_only {left_pt} is outside a {win_pt_w:g} pt wide window")
    x = round(left_pt * ppp)
    y = round(TOP_BAND_PT * ppp)
    h = contents.height() - round(BOTTOM_BAND_PT * ppp) - y
    out = QImage(contents.size(), QImage.Format.Format_ARGB32)
    out.fill(0)
    p = QPainter(out)
    p.drawImage(x, y, contents, x, y, contents.width() - x, h)
    p.end()
    return out, left_pt


def save(out, dst):
    out.setDotsPerMeterX(round(72 / 0.0254))
    out.setDotsPerMeterY(round(72 / 0.0254))
    if not out.save(dst):
        raise ValueError(f"can't write {dst!r}")


def finish(contents, win_pt_w, out_w, out_h, vp_only, dst):
    """Mask (for --vp_only), scale and save; the note to print about the mask."""
    note = ""
    if vp_only:
        contents, left = viewport_only(contents, win_pt_w, None if vp_only == "auto" else int(vp_only))
        note = f"; viewport only, left edge {left} pt" + (" (found)" if vp_only == "auto" else "")
    out = contents.scaled(out_w, out_h, Qt.AspectRatioMode.IgnoreAspectRatio,
                          Qt.TransformationMode.SmoothTransformation)
    save(out, dst)
    return note


def convert_overlay(src, img, dst, out_w, out_h, win_w, win_h, vp_only):
    """An already drawn overlay: cut it by its shape, keep its transparency."""
    w, h = img.width(), img.height()
    aspect = w / h
    tried = []
    for name, full_w, full_h, cx, cy in overlay_layouts(win_w, win_h):
        tried.append(f"{name} {full_w / full_h:.3f}")
        if abs(aspect / (full_w / full_h) - 1) > ASPECT_TOLERANCE:
            continue
        kx, ky = w / full_w, h / full_h
        x, y = round(cx * kx), round(cy * ky)
        cw, ch = round(win_w * kx), round(win_h * ky)
        contents = img.copy(x, y, cw, ch)
        note = finish(contents, win_w, out_w, out_h, vp_only, dst)
        cut = "nothing cut" if (x, y, cw, ch) == (0, 0, w, h) else \
            f"kept {cw} x {ch} at ({x}, {y})"
        print(f"{os.path.basename(src)}: overlay, {w} x {h} ({aspect:.3f}) read as a {name} "
              f"of a {win_w} x {win_h} window; {cut}{note} -> {out_w} x {out_h}  -> {dst}")
        return
    raise ValueError(
        f"no window in the image, and its shape ({w} x {h}, {aspect:.3f}) matches no "
        f"overlay layout for a {win_w} x {win_h} window ({', '.join(tried)}). "
        f"Is --window the @mainwin size it was made at?")


def convert(src, dst, out_w, out_h, win_w=1920, win_h=1080, vp_only=None):
    img = QImage(src)
    if img.isNull():
        raise ValueError(f"can't read {src!r} as an image")
    img = img.convertToFormat(QImage.Format.Format_ARGB32)

    if not has_window(img):
        convert_overlay(src, img, dst, out_w, out_h, win_w, win_h, vp_only)
        return

    left, top, right, bottom = opaque_bounds(img)
    shot_w, shot_h = right - left + 1, bottom - top + 1
    shadow = (left, img.width() - 1 - right, top, img.height() - 1 - bottom)

    contents_h = round(shot_w * out_h / out_w)
    title = shot_h - contents_h
    # Retina snapshots are 2 pixels per point; 144 dpi says so.
    dpr = max(1, round(img.dotsPerMeterX() * 0.0254 / 72)) if img.dotsPerMeterX() else 1
    title_pt = title / dpr
    contents_only = abs(title) <= 1      # a screenshot of the contents area alone
    if contents_only:
        title, contents_h = 0, shot_h
    elif not TITLE_PT_RANGE[0] <= title_pt <= TITLE_PT_RANGE[1]:
        raise ValueError(
            f"the window is {shot_w} x {shot_h} px; at {out_w}:{out_h} its title bar would be "
            f"{title_pt:g} pt, which is not a title bar. Was the window set to a "
            f"{out_w}:{out_h} @mainwin size, and is it a window snapshot?")

    contents = img.copy(left, top + title, shot_w, contents_h)
    # The window's bottom corners are rounded, so a few pixels there are
    # see-through; fill them in so the base is fully opaque.
    base = QImage(contents.size(), QImage.Format.Format_ARGB32)
    base.fill(contents.pixelColor(contents.width() // 2, contents.height() - 2))
    p = QPainter(base)
    p.drawImage(0, 0, contents)
    p.end()

    # Its width in points: what @mainwin size set. A Retina snapshot's dpi
    # (144) gives pixels per point; one that says 72 dpi, or none, may have
    # been rescaled, so it is taken to be --window wide.
    win_pt_w = shot_w / dpr if dpr > 1 else win_w
    note = finish(base, win_pt_w, out_w, out_h, vp_only, dst)
    what = "contents area only" if contents_only else \
        (f"shadow L/R/T/B {shadow[0]}/{shadow[1]}/{shadow[2]}/{shadow[3]} px, "
         f"title bar {title} px = {title_pt:g} pt")
    print(f"{os.path.basename(src)}: {img.width()} x {img.height()} -> {out_w} x {out_h}  "
          f"({what}, contents {shot_w} x {contents_h} px{note})  -> {dst}")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("snapshots", nargs="*", help="window snapshot or overlay PNG(s)")
    ap.add_argument("-o", "--out", help="output file (one snapshot only); "
                    "default SNAPSHOT_overlay.png beside each input")
    ap.add_argument("--size", default="1920x1080", help="overlay size, WxH (default 1920x1080)")
    ap.add_argument("--window", default="1920x1080",
                    help="@mainwin size an overlay was made at, WxH (default 1920x1080)")
    ap.add_argument("--vp_only", nargs="?", const="auto", metavar="LEFT",
                    help="make everything but the 3D viewport transparent; LEFT is its left "
                         "edge in @mainwin points, as @viewport left gives it (found if left out)")
    args = ap.parse_args()
    out_w, out_h = (int(v) for v in args.size.lower().split("x"))
    win_w, win_h = (int(v) for v in args.window.lower().split("x"))
    if args.vp_only not in (None, "auto") and not args.vp_only.isdigit() \
            and os.path.isfile(args.vp_only):
        # `--vp_only shot.png`: the file is a snapshot, not the left edge
        args.snapshots.insert(0, args.vp_only)
        args.vp_only = "auto"
    if not args.snapshots:
        ap.error("give at least one snapshot or overlay")
    if args.vp_only not in (None, "auto") and not args.vp_only.isdigit():
        ap.error(f"--vp_only takes a whole number of points, not {args.vp_only!r}")
    if args.out and len(args.snapshots) > 1:
        ap.error("-o takes one snapshot")
    pairs = [(f, args.out or os.path.splitext(f)[0] + "_overlay.png") for f in args.snapshots]

    QGuiApplication(sys.argv[:1] + ["-platform", "offscreen"])
    failed = False
    for src, dst in pairs:
        if os.path.abspath(src) == os.path.abspath(dst):
            print(f"{src}: refusing to overwrite the snapshot itself", file=sys.stderr)
            failed = True
            continue
        try:
            convert(src, dst, out_w, out_h, win_w, win_h, args.vp_only)
        except ValueError as e:
            print(f"{src}: {e}", file=sys.stderr)
            failed = True
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
