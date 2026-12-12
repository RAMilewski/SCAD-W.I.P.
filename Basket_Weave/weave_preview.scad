//////////////////////////////////////////////////////////////////////////////
// weave_preview.scad -- compare the weave patterns, one at a time or all.
//
// Each swatch is a woven tube: rotate_sweep() of a straight vertical path,
// which is the SAME construction Basket1.scad uses.  That matters -- it is
// the only way to see an open weave honestly.
//
// Why not a flat tile?  Two reasons, both learned the hard way:
//
//  * A bare VNF tile drawn with vnf_polyhedron() is an OPEN surface by
//    design -- the strands are uncapped at the tile boundary so they can run
//    into the next tile.  A single tile is therefore never a valid solid,
//    and stamping out a grid of them just gives you N separate open
//    surfaces; they do not stitch.  Only BOSL2's texture machinery joins
//    tile to tile.
//  * textured_tile() would work, but its base layer sits underneath the
//    texture and plugs every hole, which defeats the purpose.
//
// A rotate_sweep() of an OPEN path gives a shell whose wall thickness is
// tex_depth, so the holes go all the way through and you can see daylight.
//
// NOTE ON THE CUSTOMIZER: the tiles are built HERE, from the drafts, by
// calling weave_open_vnf().  weave_open.scad deliberately defines functions
// and plain data only -- there are no ready-made tile constants to use
// instead, and that is the point.  A constant built at include time would
// have its strand width already fixed, and the Customizer only ever shows
// the top-level variables of the main script, never those of an included
// file, so building from the draft here is what makes `openness` and the
// rest live controls.
//////////////////////////////////////////////////////////////////////////////

include <BOSL2/std.scad>
include <weave_textures.scad>
include <weave_open.scad>

/* [Weave] */
// How much open space. 0 = strands touch and the weave closes up; higher = airier. Each hole is this fraction of a cell, squared. No effect on the solid kind, which cannot have holes at all.
openness = 0.35;  // [0.05:0.05:0.65]
// Segments per ramp where a strand climbs over its neighbour. 1 is a straight ramp; higher is a softer, more cord-like undulation. The ramp is already a cosine ease, so this only sets how finely that curve is sampled: past about 8 it stops being visible while the face count keeps climbing.
ramp_steps = 1;  // [1:1:16]
// Points across each strand going AROUND the sweep. This feeds rotate_sweep's tex_samples (total per tile = this x the draft's column count). It only affects the warp (vertical) strands: their cross-section runs around the circumference, which is the direction the sweep discretises. The weft is subdivided by the tile's own stations instead and is unaffected. BOSL2's default of 8 per tile works out to about 2 points across each strand, which squares them off completely.
// Set to 0 to use BOSL2's own default of 8 per tile instead, which is the A/B test for whether this setting is implicated in a bad mesh.
strand_samples = 8;  // [0:1:24]
// Slab thickness in Z. Leave at 0.5. Your suspicion was right: the warp and weft are separate shells that only TOUCH on the z=0.5 plane, sharing no vertices, and the sole thing holding the weave together is that contact being exactly coplanar and full width, which this evaluator's touching-shells weld then fuses. Measured on an 8-tile twill tube: 0 boundary edges at 0.5 with sharp strands, 96 at thick=0.56 where the strands overlap instead. Anything below 0.5 pulls them apart so they never touch: the weave becomes loose unconnected strands.
strand_thick = 0.5;  // [0.30:0.01:0.50]

/* [Preview] */
// Open VNF weave (real holes), or solid heightfield relief (no holes).
kind = "open";  // [open, solid]
// Which weave to show.
pattern = "all";  // [all, plain, twill, herringbone, basket]
// Pattern Size
cell = 14;
// TexReps X
around = 6;
// TexReps Y
tall = 2;
// TexDepth
depth = 4;
// Pattern Labels
show_labels = true;

/* [Hidden] */

$fn = 128;

names  = ["plain", "twill", "herringbone", "basket"];
drafts = [wo_plain_draft,
          wo_twill_draft(2,2),
          wo_herringbone_draft(2,2,4),
          wo_basket_draft(2)];

// `openness` is the gap, so the strand width handed to the generator is its
// complement.  Built once here rather than per swatch.
opens = [for (d = drafts) weave_open_vnf(d, w = 1 - openness, steps = ramp_steps,
                                         thick = strand_thick)];

// A tile's natural aspect is just its shape in strands: the herringbone
// draft is 8 columns by 4 rows, so its tile is twice as wide as it is tall.
// Derived rather than restated, so a new draft cannot get it wrong.
asps = [for (d = drafts) len(d[0]) / len(d)];

solids = [plain_weave, twill_weave, herringbone_weave, basket_weave];

shown = pattern == "all"
      ? [for (k = [0:len(names)-1]) k]
      : [for (k = [0:len(names)-1]) if (names[k] == pattern) k];

assert(len(shown) > 0, str("weave_preview: unknown pattern \"", pattern, "\""));

// One fixed radius for every swatch, so the layout stays simple and the
// patterns are directly comparable.  A wide tile (herringbone) simply gets
// fewer repeats around rather than a bigger tube.
rad    = around * cell / (2 * PI);
height = tall * cell;
pitch  = 2 * rad + cell * 1.5;

module weave_swatch(k) {
    // An open path -- just the outer wall -- so the texture becomes the
    // whole wall rather than relief on top of a solid body.
    rotate_sweep([[rad, 0], [rad, height]], 360,
                 texture   = kind == "open" ? opens[k] : solids[k],
                 tex_size  = [cell * asps[k], cell],
                 tex_depth = depth,
                 // Scaled by the draft's column count, so a herringbone tile
                 // with 8 warp strands gets twice the bend points of a
                 // 4-strand twill and every pattern resolves its strands
                 // equally well.
                 tex_samples = strand_samples <= 0
                                 ? 8                       // BOSL2's own default
                                 : len(drafts[k][0]) * strand_samples,
                 caps      = true,
                 style     = "min_edge",
                 convexity = 12);

    if (show_labels)
        back(rad + 7) up(height/2) text3d(names[k], size=4, h=1, anchor=CENTER);
}

for (n = [0:len(shown)-1])
    right((n - (len(shown) - 1) / 2) * pitch)
        weave_swatch(shown[n]);