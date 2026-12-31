class_name Kit
# The only props a level may use. Each stands on the floor against the "side"
# wall of its cell. y lifts it; solid ones block the player. turn (yaw) and tilt
# change how it faces; out is how far from the wall its back sits.

const PROPS := {
	"lockers": {"model": "lockers", "solid": true},
	"filing_cabinet": {"model": "filing_cabinet", "solid": true},
	"shelf_jars": {"model": "shelf_jars", "solid": true},
	"boxes": {"model": "cardboard_boxes", "solid": true, "scale": 0.8},
	"trash_can": {"model": "trash_can", "solid": true, "scale": 0.7},
	"wheelchair": {"model": "wheelchair"},
	"notice_board": {"model": "notice_board", "scale": 0.9},
	"note": {"model": "note_paper", "scale": 1.5},
	"pipe": {"model": "pipe_straight", "y": 2.3},
	"chair": {"model": "rocking_chair", "solid": true, "turn": PI},  # faces the wall
	"altar": {"model": "altar", "solid": true},
	"dagger": {"model": "dagger", "tilt": -PI / 2, "scale": 1.5, "y": 1.02, "out": 0.6},
	"candles": {"model": "candles_melted"},
	"office_chair": {"model": "office_chair", "solid": true, "turn": 2.4},
	"cabinet_open": {"model": "cabinet_open", "solid": true},
	"water_cooler": {"model": "water_cooler", "solid": true},
	"clock": {"model": "wall_clock", "y": 1.9},
	"poster": {"model": "poster", "y": 1.15},
	"papers": {"model": "paper_pile"},
	"doll": {"model": "doll_sitting", "scale": 1.4},
}
const SIDES := {"n": 0.0, "w": PI / 2, "s": PI, "e": -PI / 2}
