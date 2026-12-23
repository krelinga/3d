include <krelinga/defaults.scad>

// Grimdark Future: Firefight activation marker: a rounded rectangle with
// "Ready" engraved into one face and "Done" into the other; flip it over once
// the model has acted.
//
// Width, thickness, font and engraving depth all match mordheim-marker-stood,
// which this was modelled on.

/* [Body] */
// Matches grimdark-future-firefight-fatigue-shaken, whose longer words set it
length = 34;
width = 20;
thickness = 4;
corner_radius = 3;

/* [Text] */
top_label = "Ready";
bottom_label = "Done";
// Same face as mordheim-marker-stood, which picked it to match a reference
// marker. See docs/design/fonts.md.
font = "Liberation Sans:style=Bold";
// 25% larger than the arrow's 4.2: this body has no narrow shaft to fit inside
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
// first. Turning about X (rather than mirroring) keeps "Done" readable, and
// upright when the marker is flipped over its long edge.
translate([0, 0, thickness / 2])
    difference() {
        translate([0, 0, -thickness / 2])
            linear_extrude(thickness) body_outline();
        engraving(top_label);
        rotate([180, 0, 0]) engraving(bottom_label);
    }
