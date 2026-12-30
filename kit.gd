class_name Kit
# The only props a level may use. Each stands on the floor against the "side"
# wall of its cell. y lifts it; solid ones block the player.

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
}
const SIDES := {"n": 0.0, "w": PI / 2, "s": PI, "e": -PI / 2}
