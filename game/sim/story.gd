class_name Story
extends RefCounted
## The game's story from the opening to its end (owner, 2026-12-24: "finish
## the game"). The old hand of the home shore lends the player a first rig
## (Homes' intro) and asks three things: learn the year in the boat
## (YearLessons), land named big fish on other shores, and land the home
## shore's own, the one that got away from them. When all three are done the
## end can be told, once, and the player hands the rig on (EndingView).
## Everything is read from what the save already keeps; that the end was told
## is kept with the quests done, as a lesson is, so there is no new save
## field. The story and STORY_SHORES are design fills. Pure.

const ID := "story"


## The home's own named big fish.
static func own_fish(home: Dictionary) -> String:
	return String(home["story"]["legend"])


## [{id: "year"|"shores"|"own", value, target}], in the order they are asked.
static func steps(save: Dictionary, k: Dictionary) -> Array[Dictionary]:
	var own := int(Legends.is_caught(save, own_fish(Homes.chosen(save, k))))
	var need := int(k["STORY_SHORES"])
	return [
		{"id": "year", "value": YearLessons.done_count(save), "target": 12},
		{"id": "shores", "value": mini(AnglerLevel.legends_landed(save) - own, need), "target": need},
		{"id": "own", "value": own, "target": 1},
	]


static func done_count(save: Dictionary, k: Dictionary) -> int:
	return steps(save, k).filter(func(s: Dictionary) -> bool: return s["value"] >= s["target"]).size()


static func is_ready(save: Dictionary, k: Dictionary) -> bool:
	return done_count(save, k) == 3


static func is_told(save: Dictionary) -> bool:
	return Quests.is_done(save, ID)


static func tell(save: Dictionary) -> void:
	if not is_told(save):
		(Quests.state(save)["done"] as Array).append(ID)


## The home whose end can be told: the player's, or, after they moved, the
## one whose big fish they landed.
static func home_of(save: Dictionary, k: Dictionary) -> Dictionary:
	var now := Homes.chosen(save, k)
	if Legends.is_caught(save, own_fish(now)):
		return now
	for h: Dictionary in Homes.all(k):
		if Legends.is_caught(save, own_fish(h)):
			return h
	return now
