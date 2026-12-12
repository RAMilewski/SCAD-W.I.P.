//////////////////////////////////////////////////////////////////////////////
// weave_textures.scad -- procedural woven textures for BOSL2 sweeps.
//
// These are HEIGHTFIELD textures: 2-D arrays of heights in the range [0,1],
// which is one of the two things BOSL2's texture= argument accepts (the other
// being a VNF tile, like the diag_weave_vnf you already have).
//
// Sample (r,c) sits at x = c/cols, y = r/rows and the array WRAPS: the last
// row/column is deliberately NOT a copy of the first.  That is the same
// convention BOSL2's own built-ins use -- texture("trunc_pyramids") has an
// all-zero row 0 and column 0 that meet the next tile's.  So leave tex_extra
// at its default of 1; BOSL2 appends the wrapped line itself.
//
// No BOSL2 dependency -- this file is plain OpenSCAD, so the include order
// does not matter and it cannot clash with anything BOSL2 defines.
//
//   include <BOSL2/std.scad>
//   include <weave_textures.scad>
//
//   rotate_sweep(path, texture=twill_weave, tex_size=[10,10],
//                tex_depth=3, style="min_edge");
//
// Ready-made textures, and the tile shape each one wants:
//
//   texture              strands    tex_size should be      looks like
//   -----------------    -------    --------------------    ------------------
//   plain_weave           2 x 2     [s, s]                  over-under 1/1
//   twill_weave           4 x 4     [s, s]                  diagonal ridges
//   herringbone_weave     8 x 4     [2*s, s]                chevron zigzag
//   basket_weave          4 x 4     [s, s]                  woven 2x2 blocks
//   triaxial_weave        see below [s, s*sqrt(3)]          hexagonal openwork
//
// The tex_size column matters: a tile 8 strands wide and 4 tall squeezed into
// a square comes out with strands twice as wide as they are tall.  Each
// pattern's natural aspect is also exposed as <name>_aspect = x/y, so you can
// write tex_size = [10*twill_weave_aspect, 10] and not think about it.
//
// For anything else -- more strands, a different over/under run, flatter
// tape -- call the generator directly:
//
//   my_tex = weave_heightfield(twill_draft(3,1), n=64, strand_round=0.4);
//
// NOTE ON DEPTH: a heightfield cannot make a strand genuinely pass *under*
// another one -- there are no undercuts in a height map.  What you get is the
// over strand standing proud and the under strand dipping away beneath it,
// which reads convincingly as a weave but is a relief, not an interlace.
// That is why diag_weave_vnf is a VNF.  Use tex_depth around 1/4 to 1/3 of
// the strand width for a believable result; much deeper exaggerates the
// cliff where an over strand crosses an under one.
//////////////////////////////////////////////////////////////////////////////


// ------------------------------------------------------------------ helpers

// Positive modulo, so negative twill shifts behave.
function _wv_mod(a, m) = a - m * floor(a / m);

// Smooth, wrapping interpolation of list v at fractional index t.
// Equal neighbours produce a flat run, which is what lets a 2/2 twill ride
// across two strands instead of peaking over each one individually.
function _wv_blend(v, t) =
    let(
        nv = len(v),
        i0 = floor(t),
        f  = t - i0,
        a  = v[_wv_mod(i0,     nv)],
        b  = v[_wv_mod(i0 + 1, nv)]
    )
    a + (b - a) * (1 - cos(180 * f)) / 2;

// Strand cross-section: 1 at the centre, 0 at both edges.  u is the offset
// from the strand centre in half-width units, so |u| < 1 is inside the
// strand.  strand_round = 1 gives a round cord; smaller values flatten it
// towards a tape with rounded edges.
function _wv_xsec(u, strand_round) =
    abs(u) >= 1 ? 0 : pow(cos(90 * u), strand_round);


// ------------------------------------------------------------- the engine

// draft -- a rows x cols matrix.  draft[r][c] nonzero means warp strand c
//          (running along +Y) passes OVER weft strand r (running along +X).
//          Everything else follows from that one matrix.
// n     -- target samples per tile edge; rounded to a whole number of
//          samples per strand so every strand is sampled identically.
// width -- strand width as a fraction of the strand pitch.  1 means the
//          strands touch, which is how a real basket is woven and which
//          keeps the surface continuous.  Below 1 you get gaps that drop to
//          height 0 (a groove, not a hole).
// amp   -- how far the strands rise and fall, over vs under.
// thick -- strand thickness.  Keep amp + thick = 1 and the peak height
//          lands exactly on 1.0, which is what tex_depth expects.
function weave_heightfield(draft, n=32, width=1, amp=0.55, thick=0.45,
                           strand_round=0.65) =
    let(
        rows = len(draft),
        cols = len(draft[0]),
        nx   = cols * max(1, round(n / cols)),
        ny   = rows * max(1, round(n / rows)),
        // Elevation targets per strand: +1 where it rides over, -1 under.
        warpv = [for (c = [0:cols-1]) [for (r = [0:rows-1]) draft[r][c] ?  1 : -1]],
        weftv = [for (r = [0:rows-1]) [for (c = [0:cols-1]) draft[r][c] ? -1 :  1]]
    )
    [ for (j = [0:ny-1])
        let(
            // The half-sample offset keeps every sample strictly inside a
            // strand instead of landing exactly on an edge, where the
            // cross-section is 0 and a one-sample-deep crack would appear.
            y  = (j + 0.5) / ny,
            vy = y * rows,
            r  = floor(vy),
            uf = (vy - r - 0.5) * 2 / width,
            sf = _wv_xsec(uf, strand_round)
        )
        [ for (i = [0:nx-1])
            let(
                x  = (i + 0.5) / nx,
                vx = x * cols,
                c  = floor(vx),
                uw = (vx - c - 0.5) * 2 / width,
                sw = _wv_xsec(uw, strand_round),
                zw = sw <= 0 ? 0
                   : 0.5 + amp * _wv_blend(warpv[c], vy - 0.5) / 2
                         + thick * sw / 2,
                zf = sf <= 0 ? 0
                   : 0.5 + amp * _wv_blend(weftv[r], vx - 0.5) / 2
                         + thick * sf / 2
            )
            // Whichever strand is on top at this point is what you see.
            max(zw, zf)
        ]
    ];


// ----------------------------------------------------------------- drafts

// Plain weave -- every crossing alternates.
plain_draft = [[1,0],[0,1]];

// Twill -- over `over`, under `under`, stepping `shift` strands each row.
// twill_draft(2,2) is the classic 2/2 diagonal; twill_draft(3,1) is a
// steeper, more pronounced ridge.
function twill_draft(over=2, under=2, shift=1) =
    let(p = over + under)
    [ for (r = [0:p-1]) [ for (c = [0:p-1])
        _wv_mod(c - shift * r, p) < over ? 1 : 0 ] ];

// Herringbone -- a twill whose diagonal reverses every `blk` warp strands,
// so the ridges zigzag.  The reversal line is the chevron point.
function herringbone_draft(over=2, under=2, blk=4) =
    let(p = over + under)
    [ for (r = [0:p-1]) [ for (c = [0:2*blk-1])
        (c < blk ? _wv_mod(c - r, p) : _wv_mod(c + r, p)) < over ? 1 : 0 ] ];

// Basket weave -- plain weave on groups of `pair` adjacent strands, giving
// the blocky woven-square look.  Each strand in a pair still reads
// individually, since each one gets its own cross-section.
function basket_draft(pair=2) =
    let(nn = 2 * pair)
    [ for (r = [0:nn-1]) [ for (c = [0:nn-1])
        _wv_mod(floor(r/pair) + floor(c/pair), 2) < 1 ? 1 : 0 ] ];


// --------------------------------------------------- triaxial / hex weave

// Three strand families at 0, 60 and 120 degrees, leaving the hexagonal
// holes of a split-cane basket.  Two things differ from the drafts above:
//
//  * The repeat is 1 wide by sqrt(3) tall, so it needs
//    tex_size = [s, s*sqrt(3)] or the strands come out skewed.
//  * `strands` must be a multiple of 4 for the tile to meet itself.  4 is
//    one hexagon across the tile, 8 is two.
//
// width defaults below 1 here on purpose: three overlapping families at full
// width would leave no holes, and the holes are the whole point.
//
// The interlace is approximate -- the three families are given 120 degrees
// of phase so that one rides highest at each crossing, which looks right,
// but it is not the strict over-under-over cycle a real triaxial weave has.
// It is a relief either way, so the difference does not show.
function triaxial_heightfield(n=64, strands=4, width=0.72, amp=0.55,
                              thick=0.45, strand_round=0.65) =
    let(
        p  = sqrt(3) / strands,   // pitch, measured across the strands
        L  = 2 / strands,         // undulation period along a strand
        nx = n,
        ny = round(n * sqrt(3))
    )
    [ for (j = [0:ny-1])
        let(y = (j + 0.5) / ny * sqrt(3))
        [ for (i = [0:nx-1])
            let(
                x = (i + 0.5) / nx,
                zs = [ for (k = [0:2])
                    let(
                        ang    = 60 * k,
                        across = -sin(ang) * x + cos(ang) * y,
                        along  =  cos(ang) * x + sin(ang) * y,
                        u  = across / p,
                        s  = (u - floor(u) - 0.5) * 2 / width,
                        xs = _wv_xsec(s, strand_round),
                        e  = sin(360 * along / L + 120 * k)
                    )
                    xs <= 0 ? 0 : 0.5 + amp * e / 2 + thick * xs / 2
                ]
            )
            max(zs)
        ]
    ];


// ------------------------------------------------------ ready-made tiles

plain_weave       = weave_heightfield(plain_draft,              n=32);
twill_weave       = weave_heightfield(twill_draft(2,2),         n=48);
herringbone_weave = weave_heightfield(herringbone_draft(2,2,4), n=64);
basket_weave      = weave_heightfield(basket_draft(2),          n=48);
triaxial_weave    = triaxial_heightfield();

// Natural tile aspect (x/y) of each, for tex_size = [10*aspect, 10].
plain_weave_aspect       = 1;
twill_weave_aspect       = 1;
herringbone_weave_aspect = 2;
basket_weave_aspect      = 1;
triaxial_weave_aspect    = 1 / sqrt(3);
