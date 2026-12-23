include <krelinga/defaults.scad>

// Grimdark Future: Firefight status marker: a rounded rectangle with "Fatigue"
// engraved into one face and "Shaken" into the other.
//
// Everything but the length matches grimdark-future-firefight-ready-done, so
// the two read as one set on the table.

/* [Body] */
// 4 mm longer than the ready-done marker's 30. Both words are about 25.2 mm
// wide against 21.4 for "Ready", so this keeps the same 4.3 mm end margins.
length = 34;
width = 20;
thickness = 4;
corner_radius = 3;

/* [Text] */
top_label = "Fatigue";
bottom_label = "Shaken";
// Same face and size as grimdark-future-firefight-ready-done. See
// docs/design/fonts.md.
font = "Liberation Sans:style=Bold";
text_size = 5.25;
// Cut from both faces, so this must stay well under half the thickness
engrave_depth = 1;

module body_outline() {
    offset(r = corner_radius)
        square([length - 2 * corner_radius, width - 2 * corner_radius],
               center = true);
}

// Cuts `label` into the top face, reading along the length.
module engraving(label) {
    // Overshoot the face so the cut leaves no coincident skin.
    translate([0, 0, thickness / 2 - engrave_depth])
        linear_extrude(engrave_depth + 1)
            text(label, size = text_size, font = font,
                 halign = "center", valign = "center");
}

// Modelled centred on Z so that the second face is a plain half turn of the
// first. Turning about X (rather than mirroring) keeps "Shaken" readable, and
// upright when the marker is flipped over its long edge.
translate([0, 0, thickness / 2])
    difference() {
        translate([0, 0, -thickness / 2])
            linear_extrude(thickness) body_outline();
        engraving(top_label);
        rotate([180, 0, 0]) engraving(bottom_label);
    }
