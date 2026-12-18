class_name Plural
extends RefCounted
## Count strings. The CSV translation table has no plural forms, so a string
## that counts something has a sibling KEY_ONE for a count of one ("1 coin",
## "1 peixe"). A key without a sibling is used for every count.


static func key(base: String, n: int) -> String:
	var one := base + "_ONE"
	return one if n == 1 and TranslationServer.translate(one) != one else base


## The string for a count, formatted with that count.
static func text(base: String, n: int) -> String:
	return TranslationServer.translate(key(base, n)) % n
