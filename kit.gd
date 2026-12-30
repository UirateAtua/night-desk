class_name Kit
# The only props a level may use. Each part is [offset, size, look, solid],
# drawn against the north wall of a cell and rotated to the level's "side".
# A look is a texture name, or "#rrggbb" for something that glows.

const PROPS := {
	"lockers": [[Vector3(-0.35, 0, -0.75), Vector3(0.55, 1.9, 0.45), "metal", true], [Vector3(0.25, 0, -0.75), Vector3(0.55, 1.9, 0.45), "metal", true]],
	"papers": [[Vector3(0, 0, -0.6), Vector3(0.5, 0.02, 0.4), "paper", false], [Vector3(0.35, 0, -0.35), Vector3(0.3, 0.015, 0.4), "paper", false]],
	"poster": [[Vector3(0, 1.2, -0.98), Vector3(0.7, 0.95, 0.03), "poster", false]],
	"shelves": [[Vector3(-0.8, 0, -0.75), Vector3(0.08, 2.2, 0.4), "metal", true], [Vector3(0.8, 0, -0.75), Vector3(0.08, 2.2, 0.4), "metal", true],
		[Vector3(0, 0.5, -0.75), Vector3(1.6, 0.05, 0.4), "metal", false], [Vector3(0, 1.2, -0.75), Vector3(1.6, 0.05, 0.4), "metal", false],
		[Vector3(-0.4, 0.55, -0.75), Vector3(0.45, 0.4, 0.3), "paper", false], [Vector3(0.3, 1.25, -0.75), Vector3(0.6, 0.35, 0.3), "wood", false]],
	"pipes": [[Vector3(0, 2.45, -0.85), Vector3(2.0, 0.16, 0.16), "rust", false], [Vector3(0, 2.15, -0.9), Vector3(2.0, 0.09, 0.09), "rust", false],
		[Vector3(0.5, 0, -0.9), Vector3(0.12, 2.5, 0.12), "rust", false]],
	"chair": [[Vector3(0.45, 0.45, -0.45), Vector3(0.45, 0.06, 0.45), "wood", false], [Vector3(0.45, 0.5, -0.66), Vector3(0.45, 0.55, 0.05), "wood", false],
		[Vector3(0.45, 0, -0.45), Vector3(0.08, 0.45, 0.08), "metal", false]],
	"stain": [[Vector3(0.1, 0.004, -0.4), Vector3(0.8, 0.005, 0.55), "rust", false], [Vector3(-0.3, 0.3, -0.99), Vector3(0.35, 0.9, 0.01), "rust", false]],
	"monitor": [[Vector3(-0.5, 0, -0.65), Vector3(0.5, 0.75, 0.4), "wood", true], [Vector3(-0.5, 0.75, -0.65), Vector3(0.42, 0.34, 0.3), "metal", false],
		[Vector3(-0.5, 0.8, -0.49), Vector3(0.32, 0.23, 0.01), "#47614e", false]],
}
const SIDES := {"n": 0.0, "w": PI / 2, "s": PI, "e": -PI / 2}
