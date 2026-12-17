include <krelinga/defaults.scad>
include <krelinga/units.scad>

// Buffer insert for the Project L game box.
//
// A flat, round-cornered slab that is mostly air: a chain-link-fence mesh of
// diagonal struts around square openings, framed by a solid rim so the outline
// stays rigid and the edges stay clean. Openings run all the way through.

/* [Footprint] */
width = (7 + 13/16) * inch;
depth = (3 + 1/8) * inch;
height = 10;
// Radius of the four corners, seen from above
corner_r = 1/4 * inch;

/* [Mesh] */
// Side of each square opening
cell = 1/4 * inch;
// Width of the struts between openings, and of the solid rim
strut = 1/8 * inch;
// Chain-link fences hang their squares on the diagonal
mesh_angle = 45;

pitch = cell + strut;

module rounded_rect(w, d, r) {
    offset(r = r) square([w - 2 * r, d - 2 * r], center = true);
}

// Square openings on a rotated grid, enough of them to cover the whole
// footprint at any angle; the caller clips them to the inside of the rim.
module mesh_openings() {
    n = ceil(sqrt(width * width + depth * depth) / 2 / pitch) + 1;
    rotate(mesh_angle)
        for (i = [-n : n], j = [-n : n])
            translate([i * pitch, j * pitch])
                square(cell, center = true);
}

linear_extrude(height)
    difference() {
        rounded_rect(width, depth, corner_r);
        intersection() {
            rounded_rect(width - 2 * strut, depth - 2 * strut, corner_r - strut);
            mesh_openings();
        }
    }
