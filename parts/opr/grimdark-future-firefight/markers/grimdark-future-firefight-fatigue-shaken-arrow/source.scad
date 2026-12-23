include <krelinga/defaults.scad>

// Grimdark Future: Firefight status marker, arrow version: "Fatigue" engraved into
// one face and "Shaken" into the other.
//
// The words, font, text size and engraving depth match
// grimdark-future-firefight-fatigue-shaken; the arrow follows mordheim-marker-stood.
// Everything but the words matches
// grimdark-future-firefight-ready-done-arrow, so change both together.

/* [Arrow] */
// Head, shaft and thickness are mordheim-marker-stood's.
// Overall width, across the barbs of the head
head_width = 20;
// Tip to tail. 7 mm longer than mordheim-marker-stood, all of it in the
// shaft: the longest word of the set, "Fatigue", is 25.2 mm at this text size,
// and at 30 mm it would run off the taper of the head.
length = 37;
// Length of the triangular head, measured from the tip
head_length = 15;
shaft_width = 12.5;
thickness = 4;

/* [Text] */
top_label = "Fatigue";
bottom_label = "Shaken";
// See docs/design/fonts.md.
font = "Liberation Sans:style=Bold";
text_size = 5.25;
// Cut from both faces, so this must stay well under half the thickness
engrave_depth = 1;
// Where the text's centre sits along the arrow, from the arrow's centre
// (negative is toward the tail). Leaves "Fatigue" about 2.2 mm from the
// head's sloping edges and 3.1 mm from the tail.
text_offset = -2.7;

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

// Cuts `label` into the top face, reading tip-to-tail.
module engraving(label) {
    // Overshoot the face so the cut leaves no coincident skin.
    translate([0, text_offset, thickness / 2 - engrave_depth])
        linear_extrude(engrave_depth + 1)
            rotate(-90)
                text(label, size = text_size, font = font,
                     halign = "center", valign = "center");
}

// Modelled centred on Z so that the second face is a plain half turn of the
// first. Turning about Y, the arrow's own axis, keeps "Shaken" readable and
// clear of the head, and the arrow still points the same way when flipped.
translate([0, 0, thickness / 2])
    difference() {
        translate([0, 0, -thickness / 2])
            linear_extrude(thickness) arrow_outline();
        engraving(top_label);
        rotate([0, 180, 0]) engraving(bottom_label);
    }
