//////////////////////////////////////////////////////////////////////////////
// weave_tile_test.scad -- small, fast harness for checking the weave tile
// and the sweep SEPARATELY.  The full preview takes 80 seconds, far too slow
// to test a hypothesis against; this runs in about a second.
//
// mode="tile"   draws one bare tile.
// mode="sweep"  wraps it into a small tube, the same construction the
//               preview and Basket1 use, but only a few tiles across.
//
// pattern="diag" is the CONTROL: diag_weave_vnf itself, copied in literally
// (36 vertices, 32 faces) so this file needs nothing from the Basket_Weave
// folder.  It is known to work -- Basket1.scad renders it with caps=true and
// no base cylinder, clean and in about a second.  So any difference between
// it and a generated tile under the SAME sweep settings is a difference in
// the tile, and nothing else.
//
// WHAT WE KNOW -- SETTLED
//   * The generated tile is sound: twill reports 64 boundary edges against
//     64 expected, so every opening is one that belongs there.  Its opposing
//     edges match exactly, 48 vertices each way, so tiles really do stitch.
//   * Winding is correct: purple shows only inside the open ends.
//   * It is not the caps -- the control caps fine with no base.
//   * The culprit was the CROSS-SECTION ROUNDING, since removed.  Warp and
//     weft are separate shells touching only on the z=0.5 plane; that
//     contact, exactly coplanar and full width, is all that joins them, and
//     the evaluator's touching-shells weld is what fuses it.  Rounding
//     narrows and perturbs the contact, so the weld half-takes and tears the
//     mesh: an 8-tile twill tube gives 0 boundary edges sharp, 64 at
//     strand_round=0.3, 96 at 0.05.  Not monotonic -- it was fragile numeric
//     coincidence, not a threshold, so there was no safe small value.
//     Overlapping the strands (thick=0.56) is worse still: 96.
//   * With rounding gone, twill sweeps CLOSED.  The note that once stood
//     here -- that only plain weave worked -- predates the _wo_stations fix
//     and is no longer true of any draft.
//
// A REAL DIFFERENCE REMAINS, worth understanding but not a defect.  Look at
// where each tile is cut by its own edge:
//
//   diag_weave_vnf at y=0:  strand S1 spans z 0..0.5 and S4 spans z 0.5..1,
//                           both over x 0.2..0.8.  Two strands STACKED into
//                           one contiguous rectangle filling the full depth.
//   generated tile at y=0:  one warp strand per column, each at whatever
//                           level its draft puts it, floating at partial
//                           depth with nothing above or below it.
//
// That is why the control is one welded surface while a generated tile is a
// bundle of shells in contact -- and why the sharp, exactly-0.5 contact has
// to be left alone.
//////////////////////////////////////////////////////////////////////////////

include <BOSL2/std.scad>
include <weave_open.scad>

/* [What to build] */
// One bare tile, or a small swept tube.
mode = "tile";  // [tile, sweep]
// Which tile. "diag" is diag_weave_vnf itself, the known-good control.
pattern = "twill";  // [diag, plain, twill, herringbone, basket]

/* [Tile] */
// Open space, as in the preview. No effect on the control.
openness = 0.35;  // [0.05:0.05:0.65]
// Segments per ramp.
ramp_steps = 1;  // [1:1:16]
// Slab thickness. 0.5 makes warp and weft touch on z=0.5; below that they are fully separate.
strand_thick = 0.5;  // [0.30:0.01:0.50]

/* [Sweep] */
// Tiles around the tube. Keep it small; this is a test, not a picture.
sweep_around = 4;  // [2:1:12]
// Tiles up the tube.
sweep_tall = 2;  // [1:1:6]
// Size of one repeat, mm.
sweep_cell = 14;
// Wall thickness, mm.
sweep_depth = 4;
// Cap the tube ends.
sweep_caps = true;
// Bend points per strand around the sweep; 0 uses BOSL2's default of 8 per tile.
sweep_samples = 0;  // [0:1:24]

/* [View] */
// Scale the unit tile up so it is visible.
view_scale = 40;

/* [Hidden] */

// diag_weave_vnf, copied literally.  Four strands, each a slab of thickness
// 0.5 in Z that ramps from the lower half at the edge it enters to the upper
// half at the edge it leaves, with a hexagonal footprint spanning one corner
// of the tile.  Strands SHARE vertices where they meet -- points 6, 7 and 11
// belong to two strands at once -- so it is one welded surface, not four
// tubes that happen to touch.
diag_control = [
    [[0.2,0,0],[0.8,0,0],[1,0.2,0.5],[1,0.8,0.5],[0.7,0.5,0.5],[0.5,0.3,0],
     [0.2,0,0.5],[0.8,0,0.5],[1,0.2,1],[1,0.8,1],[0.7,0.5,1],[0.5,0.3,0.5],
     [1,0.2,0],[1,0.8,0],[0.8,1,0.5],[0.2,1,0.5],[0.5,0.7,0.5],[0.7,0.5,0],
     [0.8,1,1],[0.2,1,1],[0.5,0.7,1],[0.8,1,0],[0.2,1,0],[0,0.8,0.5],
     [0,0.2,0.5],[0.3,0.5,0.5],[0.5,0.7,0],[0,0.8,1],[0,0.2,1],[0.3,0.5,1],
     [0,0.8,0],[0,0.2,0],[0.3,0.5,0],[0.2,0,1],[0.8,0,1],[0.5,0.3,1]],
    [[0,1,5],[1,2,4,5],[7,11,10,8],[8,10,9],[7,8,2,1],[9,10,4,3],[10,11,5,4],
     [0,5,11,6],[12,13,17],[13,14,16,17],[3,4,20,18],[18,20,19],[3,18,14,13],
     [19,20,16,15],[20,4,17,16],[12,17,4,2],[21,22,26],[22,23,25,26],
     [15,16,29,27],[27,29,28],[15,27,23,22],[28,29,25,24],[29,16,26,25],
     [21,26,16,14],[30,31,32],[31,6,11,32],[24,25,35,33],[33,35,34],
     [24,33,6,31],[34,35,11,7],[35,25,32,11],[30,32,25,23]]
];

is_diag = pattern == "diag";

draft = pattern == "plain"       ? wo_plain_draft
      : pattern == "herringbone" ? wo_herringbone_draft(2,2,4)
      : pattern == "basket"      ? wo_basket_draft(2)
      :                            wo_twill_draft(2,2);

tile = is_diag
     ? diag_control
     : weave_open_vnf(draft,
                      w     = 1 - openness,
                      thick = strand_thick,
                      steps = ramp_steps);

rows = is_diag ? 2 : len(draft);
cols = is_diag ? 2 : len(draft[0]);
asp  = cols / rows;

// The control has 4 strands with 4-point sections; a generated tile has one
// strand per row and per column.  Every cross-section is now a 4-point
// rectangle, control and generated alike.
strands  = is_diag ? 4 : rows + cols;
sect_pts = 4;

echo(str("pattern=", pattern, "  draft=", rows, "x", cols,
         "  strands=", strands, "  points/section=", sect_pts));
echo(str("tile vertices = ", len(tile[0]), "   tile faces = ", len(tile[1]),
         "   (the control is 36 / 32)"));

if (mode == "tile") {
    echo(str("TILE: expected boundary edges = ", strands * 2 * sect_pts));
    scale(view_scale) vnf_polyhedron(tile, convexity=10);
} else {
    rad    = sweep_around * sweep_cell * asp / (2 * PI);
    height = sweep_tall * sweep_cell;

    echo(str("SWEEP: ", sweep_around, " around x ", sweep_tall, " up,  r=", rad));
    echo(str("SWEEP: expected 0 boundary edges -- the control gives 0"));

    rotate_sweep([[rad, 0], [rad, height]], 360,
                 texture     = tile,
                 tex_size    = [sweep_cell * asp, sweep_cell],
                 tex_depth   = sweep_depth,
                 tex_samples = sweep_samples <= 0 ? 8 : cols * sweep_samples,
                 caps        = sweep_caps,
                 style       = "min_edge",
                 convexity   = 12);
}
