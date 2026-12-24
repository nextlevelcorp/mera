class_name SaveCode
extends RefCounted
## The save as one line of text (owner, 2026-12-24), for a backup or another
## phone: MERA1.<the save's JSON, deflated, in web-safe base64>.<the first
## eight signs of the SHA-256 of what is before it>. The end tells a code
## that was cut or changed on the way from a whole one; it is no lock, and
## the code holds nothing but the save. Pure: no file, no browser.

const WHOLE := "whole"
const DAMAGED := "damaged"
const NEWER := "newer"
const MARK := "MERA1"
const MAX_CODE := 400000        ## signs: longer is not one of ours
const MAX_SAVE := 8000000       ## bytes it may unpack to


static func encode(save: Dictionary) -> String:
	var packed := JSON.stringify(save).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	var body := "%s.%s" % [MARK, Marshalls.raw_to_base64(packed).replace("+", "-").replace("/", "_").rstrip("=")]
	return "%s.%s" % [body, _seal(body)]


## The save in a text that holds a code, whatever a chat put around or into
## it: {"status": WHOLE, DAMAGED or NEWER, "save": the save, {} unless WHOLE}. An
## older game's save is brought up to date as when it is read from the phone.
static func decode(text: String) -> Dictionary:
	if text.length() > MAX_CODE:
		return {"status": DAMAGED, "save": {}}
	var at := text.find(MARK + ".")
	var parts := RegEx.create_from_string("\\s").sub(text.substr(maxi(at, 0)), "", true).split(".")
	if at < 0 or parts.size() < 3 or parts[2].left(8) != _seal("%s.%s" % [parts[0], parts[1]]):
		return {"status": DAMAGED, "save": {}}
	var b64 := parts[1].replace("-", "+").replace("_", "/")
	var bytes := Marshalls.base64_to_raw(b64 + "=".repeat((4 - b64.length() % 4) % 4))
	var json := JSON.new()
	if bytes.is_empty() or json.parse(bytes.decompress_dynamic(MAX_SAVE, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"status": DAMAGED, "save": {}}
	var version: Variant = (json.data as Dictionary).get("version")
	if typeof(version) in [TYPE_INT, TYPE_FLOAT] and int(version) > SaveGame.VERSION:
		return {"status": NEWER, "save": {}}
	var read := SaveGame.from_data(json.data)
	if read["status"] == SaveGame.STATUS_RESET:
		return {"status": DAMAGED, "save": {}}
	return {"status": WHOLE, "save": read["save"]}


## What a save holds, in the few numbers a player knows theirs by: {level,
## fish, species, last_day ("" before the first day fished)}.
static func holds(save: Dictionary, goals: Array, k: Dictionary) -> Dictionary:
	return {
		"level": AnglerLevel.level_of(save, goals, k), "fish": int((save["stats"] as Dictionary).get("fish_landed", 0)),
		"species": (save["log"] as Dictionary).size(), "last_day": String((save["days"] as Dictionary).get("last", "")),
	}


static func _seal(body: String) -> String:
	return body.sha256_text().left(8)
