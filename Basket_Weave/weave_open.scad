//////////////////////////////////////////////////////////////////////////////
// weave_open.scad -- OPEN woven textures, as VNF tiles with real holes.
//
// The companion weave_textures.scad makes heightfield textures.  Those can
// only ever be RELIEF: a heightfield gives every sample exactly one height,
// so there is no way to say "nothing here" and no way to get a hole.  For
// open weave -- gaps you can see through, like diag_weave_vnf -- the texture
// has to be a VNF tile.  That is what this file builds.
//
// ---------------------------------------------------------------------------
// REQUIRES BOSL2, and does NOT include it itself.  Include BOSL2 first:
//
//     include <BOSL2/std.scad>
//     include <weave_open.scad>
//
//     tex = weave_open_vnf(wo_twill_draft(2,2), w=0.65);
//     rotate_sweep(path, texture=tex, tex_size=[12,12], tex_depth=4,
//                  caps=true, convexity=12);
//
// Leaving the include out keeps this file from pulling a second copy of
// BOSL2 into a script that already has one.  The cost is that it needs BOSL2
// in scope by the time anything here is CALLED -- so this file defines
// functions and plain data only, and runs nothing at include time.  Opening
// it on its own therefore renders nothing and says nothing.  Do not add a
// top-level `foo = weave_open_vnf(...)` here; put it in the script that
// includes this one.
//
// ---------------------------------------------------------------------------
// HOW THE TILE IS BUILT  (the same idea diag_weave_vnf uses)
//
// Each strand is a slab of thickness `thick` in Z.  Over a crossing it lies
// either in the lower half (z 0..0.5) or the upper half (z 0.5..1); between
// crossings it RAMPS from one to the other.  Warp and weft are always on
// opposite halves at a crossing, so the two never interpenetrate -- they
// meet exactly on the z=0.5 plane.
//
// THAT CONTACT IS NOT A WELD, and the distinction is why this file is fussy.
// vnf_join() only concatenates, so the strands stay SEPARATE SHELLS that
// touch while sharing no vertices.  Measure it: a swept twill tube reports
// genus -31, which is 32 warp tubes of genus 0 plus 4 weft tori of genus 1
// over 36 components, 4 - 35.  diag_weave_vnf by contrast shares vertices
// between strands and genuinely is one surface.  What makes this mesh come
// out sound anyway is MANIFOLD merging the coincident vertices where that
// contact is exactly coplanar and full width -- the CSG kernel's doing, not
// this application's, which is why it survives the trip to OpenSCAD.  Two
// rules follow:
//
//   * keep `thick` at exactly 0.5 -- overlapping tears the mesh (96 boundary
//     edges on an 8-tile tube at 0.56), less never touches at all;
//   * keep the cross-section a sharp, full-width rectangle.  Rounding was an
//     option here and was REMOVED: it narrows and perturbs the contact, the
//     weld half-takes, and the mesh tears -- 0 boundary edges sharp against
//     64 at rnd 0.3 and 96 at 0.05.  Not monotonic, so there was no safe
//     small value; it is simply incompatible with joining by contact.
//
// PORTABILITY, measured in OpenSCAD rather than reasoned about.  Every draft
// here comes out manifold under OpenSCAD's MANIFOLD backend, and every one
// FAILS under CGAL.  diag_weave_vnf passes CGAL -- which is the distinction
// above seen from the outside, since one welded surface IS a valid 2-manifold
// and a bundle of shells joined by contact is not.  Manifold merges the
// coincident vertices and does not care; CGAL's Nef conversion does.  So
// these tiles travel fine to OpenSCAD, but only with Manifold selected, and
// nothing in this file or its callers needs a BelfrySCAD extension.
//
// A strand is flat (a plateau) across the full width of whatever it is
// crossing, and ramps only in the gap between crossings.  That matters: a
// strand that began ramping while still over a crossing would push into the
// other strand and make the mesh self-intersect.
//
// Strands are left OPEN where they meet the tile boundary -- no end caps --
// so they run straight into the neighbouring tile.  Everything they do not
// cover is a hole.  With `w` the strand width as a fraction of the strand
// pitch, each opening is (1-w) by (1-w) of a cell, so w is the knob for how
// open the weave is.  Lower w = more open.
//
// EXPECTED WARNING: a bare tile is an open surface, so drawing one directly
// with vnf_polyhedron() warns "mesh is not closed".  That is the design.
// The count should be exactly
//     strands x 2 ends x 4
// -- every cross-section is a 4-point rectangle.  Used as a texture= on a
// sweep, BOSL2 stitches tile to tile and it closes.
//
// Tile aspect for tex_size is the draft's shape in strands,
// len(draft[0])/len(draft) -- derive it, do not restate it.
//////////////////////////////////////////////////////////////////////////////


// ------------------------------------------------------------------ helpers

function _wo_mod(a, m) = a - m * floor(a / m);

// Which half a strand sits in at position v along its own length, as a value
// in [-1,1]: -1 fully under, +1 fully over, 0 mid-ramp.  `levels` is one +-1
// per crossing, `hw` the plateau half-width.
function _wo_level(levels, v, hw) =
    let(
        nv = len(levels),
        r  = floor(v),
        d  = v - r - 0.5,            // offset from this crossing's centre
        L0 = levels[_wo_mod(r, nv)]
    )
    abs(d) <= hw
      ? L0                           // plateau: flat across the crossing
      : let(
            // In the gap.  Each side contributes half the ramp, so f runs
            // 0..0.5 here and meets the neighbour's 0.5 in the middle.
            nxt = d > 0 ? levels[_wo_mod(r + 1, nv)] : levels[_wo_mod(r - 1, nv)],
            f   = (abs(d) - hw) / (0.5 - hw) / 2
        )
        L0 + (nxt - L0) * (1 - cos(180 * f)) / 2;

// Stations along a strand: the ends of each plateau and the samples across
// each ramp, wrapped into [0,nn] and bracketed by the tile edges so the
// strand starts and ends exactly on the boundary.
//
// ONLY WHERE THE LEVEL ACTUALLY CHANGES.  A draft with a run of two --
// twill, herringbone and basket all have levels like [+1,+1,-1,-1] -- keeps
// a strand on the same level across two crossings in a row.  Emitting a
// plateau end, a "ramp" and a plateau start across that gap adds stations
// the geometry does not need, and the quads between them are coplanar with
// zero change in level, so they are wasted faces.
//
// Skipping them is free: across a constant-level run the strand is a
// straight prism, so the intermediate stations describe nothing.  It also
// takes a twill strand from 10 stations to 6.
//
// This mattered more than face count when the cross-section could be
// rounded: those degenerate stations then produced PINCHED VERTICES and an
// unclosed mesh (measured on a 6x2 twill tube: 360 boundary edges and 192
// pinched with rounding on, clean with it off), which is why plain weave --
// the one draft alternating every crossing, so it never generates them --
// was long the only one that worked.  Rounding is gone and every draft is
// sound either way now, so this is an optimisation; keep it regardless.
//
// The deduplicate() is also load-bearing.  A ramp sample sits at
// r + 0.5 + hw + (1-2*hw)*s/steps; set that equal to r+1 and it solves to
// s/steps = 1/2, so any EVEN `steps` puts a sample exactly on v = r+1 -- and
// for the last crossing that is v = nn, which wraps to 0 and collides with
// the 0 bracketed on at the front.
function _wo_stations(levels, hw, steps) =
    let(
        nn  = len(levels),
        pts = [ for (r = [0:nn-1])
            let(
                prev = levels[_wo_mod(r - 1, nn)],
                cur  = levels[r],
                nxt  = levels[_wo_mod(r + 1, nn)]
            )
            each concat(
                // Plateau start, only if arriving from a different level.
                prev != cur ? [r + 0.5 - hw] : [],
                // Plateau end and the ramp, only if leaving to a different one.
                cur != nxt  ? [r + 0.5 + hw] : [],
                cur != nxt && steps > 1
                  ? [for (s = [1:steps-1]) r + 0.5 + hw + (1 - 2*hw) * s/steps]
                  : []
            )
        ],
        all = concat([0, nn], [for (v = pts) _wo_mod(v, nn)])
    )
    deduplicate(sort(all), eps=1e-9);

// The strand's cross-section, as 2-D offsets from its centre in (across, z):
// a sharp rectangle W by T, counter-clockwise, starting on the left edge.
// Written out rather than built with rect() so the winding is KNOWN.
//
// DELIBERATELY NOT ROUNDABLE -- see the header.  The full-width flats on the
// top and bottom are what warp and weft weld along at z=0.5; any rounding
// eats into them and tears the mesh, at every value tried.
function _wo_profile(W, T) =
    [[-W/2,-T/2], [W/2,-T/2], [W/2,T/2], [-W/2,T/2]];

// One strand as an open tube.  `warp` true runs it along +Y, false along +X.
//
// WINDING.  vnf_vertex_array() takes rows advancing along the strand and
// columns going round the cross-section.  For outward faces the column order
// must be traversed so its right-hand-rule normal points BACKWARDS along the
// direction of travel:
//
//   warp (travels +Y):  CCW in (X,Z)  ->  normal  X x Z = -Y   (against)
//   weft (travels +X):  CW  in (Y,Z)  ->  normal -Y x Z = -X   (against)
//
// _wo_profile returns a counter-clockwise loop, so the warp takes it as-is
// and the weft reversed.  Two ways to get this wrong, and this file has
// managed both: let the families disagree and one renders inside out while
// the other looks perfect, with NO warning; make them agree in the wrong
// direction and every face is backwards at once, which warns but is then
// silently drawn right way out, so the viewport looks fine and the STL is
// wrong.
function _wo_strand(levels, nn, ac, ahw, w, thick, steps, warp,
                    reverse=false) =
    let(
        hw   = w / 2,
        vs   = _wo_stations(levels, hw, steps),
        prof = _wo_profile(2 * ahw, thick),
        sect = warp ? prof : reverse(prof),
        grid = [ for (v = vs)
            let(
                zc = 0.5 + _wo_level(levels, v, hw) * (1 - thick) / 2,
                s  = v / nn
            )
            [ for (p = sect)
                warp ? [ac + p.x, s, zc + p.y]
                     : [s, ac + p.x, zc + p.y] ]
        ]
    )
    vnf_vertex_array(grid, col_wrap=true, caps=false, reverse=reverse);


// ----------------------------------------------------------- the generator

// draft        -- rows x cols matrix; draft[r][c] nonzero means warp strand
//                 c (along +Y) passes OVER weft strand r (along +X).
// w            -- strand width as a fraction of the strand pitch.  The
//                 openness knob: holes are (1-w) by (1-w) of a cell.  Must
//                 stay below 1, or the ramps have nowhere to go.
// thick        -- slab thickness in Z.  Leave at 0.5: that is what brings
//                 the halves into exact contact on z=0.5, which the
//                 touching-shells weld then fuses -- the contact is not
//                 itself a weld, see the header.  Larger makes warp and weft
//                 overlap and tears the mesh; smaller leaves them not
//                 touching, and the weave falls apart into loose strands.
// steps        -- segments per ramp.  1 gives the straight ramps
//                 diag_weave_vnf has.  The ramp is already a cosine ease, so
//                 this is only how finely that curve is sampled.
//
// COST MATTERS MORE THAN IT LOOKS.  A texture tile is instanced hundreds of
// times, so tile size multiplies through the whole model.  diag_weave_vnf is
// 36 vertices and 32 faces; keep an eye on the numbers and do not reach for
// detail that will not be visible at the size the tile is actually used.
// (The second reason the cross-section is a plain rectangle: rounding cost
// 4*(round_segs+1) points per section instead of 4, tripling the tile and
// with it the whole model -- 1.2M triangles down to about 400k on Basket1.)
function weave_open_vnf(draft, w=0.65, thick=0.5, steps=1) =
    let(
        rows = len(draft),
        cols = len(draft[0]),
        warps = [ for (c = [0:cols-1])
            _wo_strand([for (r = [0:rows-1]) draft[r][c] ?  1 : -1],
                       rows, (c + 0.5)/cols, w/(2*cols), w, thick, steps, true) ],
        wefts = [ for (r = [0:rows-1])
            _wo_strand([for (c = [0:cols-1]) draft[r][c] ? -1 :  1],
                       cols, (r + 0.5)/rows, w/(2*rows), w, thick, steps, false) ]
    )
    vnf_join(concat(warps, wefts));


// ----------------------------------------------------------------- drafts
//
// Plain data and pure functions -- nothing here calls BOSL2, and nothing
// here runs until you call it.

wo_plain_draft = [[1,0],[0,1]];

function wo_twill_draft(over=2, under=2, shift=1) =
    let(p = over + under)
    [ for (r = [0:p-1]) [ for (c = [0:p-1])
        _wo_mod(c - shift * r, p) < over ? 1 : 0 ] ];

function wo_herringbone_draft(over=2, under=2, blk=4) =
    let(p = over + under)
    [ for (r = [0:p-1]) [ for (c = [0:2*blk-1])
        (c < blk ? _wo_mod(c - r, p) : _wo_mod(c + r, p)) < over ? 1 : 0 ] ];

function wo_basket_draft(pair=2) =
    let(nn = 2 * pair)
    [ for (r = [0:nn-1]) [ for (c = [0:nn-1])
        _wo_mod(floor(r/pair) + floor(c/pair), 2) < 1 ? 1 : 0 ] ];
