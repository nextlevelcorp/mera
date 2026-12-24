class_name AnglerLook
extends RefCounted
## Who the player is (owner, 2026-12-24): six people to pick from, built like
## the shore's others (Person3D, tools/people/build_people.py). The choice is
## a setting in the save; the street, the way down to the water, the photo and
## the first-person hands and sleeves all take it from here. How people look
## is a game-design fill.

const PORTRAITS := "res://assets/people/portraits/"

## Skin and nail tones of the first-person hands, as the skin shader takes
## them, after the figures' own hands.
const FAIR := {
	"back": Color(0.73, 0.51, 0.38), "palm": Color(0.80, 0.59, 0.47), "crease": Color(0.57, 0.37, 0.27),
	"knuckle": Color(0.69, 0.46, 0.35), "tip": Color(0.80, 0.55, 0.45), "nail": Color(0.83, 0.67, 0.60), "edge": Color(0.90, 0.84, 0.78),
}
const LIGHT := {
	"back": Color(0.64, 0.43, 0.33), "palm": Color(0.74, 0.52, 0.42), "crease": Color(0.50, 0.31, 0.24),
	"knuckle": Color(0.62, 0.39, 0.31), "tip": Color(0.76, 0.49, 0.41), "nail": Color(0.80, 0.63, 0.58), "edge": Color(0.90, 0.84, 0.78),
}
const TAN := {
	"back": Color(0.53, 0.33, 0.23), "palm": Color(0.66, 0.44, 0.33), "crease": Color(0.40, 0.23, 0.15),
	"knuckle": Color(0.50, 0.29, 0.20), "tip": Color(0.68, 0.42, 0.32), "nail": Color(0.75, 0.57, 0.50), "edge": Color(0.88, 0.81, 0.74),
}
const DEEP := {
	"back": Color(0.27, 0.145, 0.085), "palm": Color(0.46, 0.28, 0.19), "crease": Color(0.15, 0.07, 0.045),
	"knuckle": Color(0.20, 0.10, 0.06), "tip": Color(0.42, 0.25, 0.18), "nail": Color(0.58, 0.42, 0.35), "edge": Color(0.76, 0.68, 0.60),
}

## The people, the one the game always had first; sleeve: the colour of the
## first-person sleeves (linear).
const LOOKS: Array[Dictionary] = [
	{"figure": "female-c", "skin": LIGHT, "sleeve": Color(0.17, 0.23, 0.32)},
	{"figure": "male-h", "skin": TAN, "sleeve": Color(0.26, 0.10, 0.085)},
	{"figure": "female-g", "skin": DEEP, "sleeve": Color(0.07, 0.22, 0.19)},
	{"figure": "male-j", "skin": LIGHT, "sleeve": Color(0.11, 0.14, 0.17)},
	{"figure": "female-h", "skin": FAIR, "sleeve": Color(0.34, 0.13, 0.17)},
	{"figure": "male-i", "skin": DEEP, "sleeve": Color(0.42, 0.27, 0.10)},
]


## The look of this save's player, else the first.
static func of(save: Dictionary) -> Dictionary:
	var wanted: String = SaveGame.settings_of(save)["angler"]
	for look: Dictionary in LOOKS:
		if look["figure"] == wanted:
			return look
	return LOOKS[0]


static func mine() -> Dictionary:
	return of(Profile.save)


static func portrait_path(figure: String) -> String:
	return PORTRAITS + figure + ".webp"
