include <krelinga/defaults.scad>

// Mordheim status marker: a flat arrow with "Stood" engraved into the top.
//
// The footprint matches an existing two-sided "Stunned / Knocked Down" arrow
// marker so the two sit together on the table. This one carries text on one
// face only, so the bottom stays flat for the bed.

/* [Arrow] */
// Overall width, across the barbs of the head
head_width = 20;
// Tip to tail
length = 30;
// Length of the triangular head, measured from the tip
head_length = 15;
shaft_width = 12.5;
thickness = 4;

/* [Text] */
label = "Stood";
// Liberation Sans Bold is the closest shipped face to the reference marker's
// bold humanist sans: its "Stunned" at this size lands within half a
// millimetre of the reference's 20.9 x 4.24 mm. See docs/design/fonts.md.
font = "Liberation Sans:style=Bold";
text_size = 4.2;
engrave_depth = 1;
// Where the text's centre sits along the arrow, from the arrow's centre
// (negative is toward the tail); the reference text sits here too
text_offset = -2.4;

// Arrow pointing +Y, centred on the origin, tail at -length/2.
module arrow_outline() {
    tip = length / 2;
    barb = tip - head_length;
    polygon([
        [0, tip],
        [ head_width / 2, barb],
        [ shaft_width / 2, barb],
        [ shaft_width / 2, -length / 2],
        [-shaft_width / 2, -length / 2],
        [-shaft_width / 2, barb],
        [-head_width / 2, barb],
    ]);
}

// Reads tip-to-tail, with letter tops toward +X,
// matching the reference marker.
module label_text() {
    translate([0, text_offset])
        rotate(-90)
            text(label, size = text_size, font = font,
                 halign = "center", valign = "center");
}

difference() {
    linear_extrude(thickness) arrow_outline();
    // Overshoot the top face so the cut leaves no coincident skin.
    translate([0, 0, thickness - engrave_depth])
        linear_extrude(engrave_depth + 1) label_text();
}
