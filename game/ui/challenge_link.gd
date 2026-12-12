class_name ChallengeLink
extends RefCounted
## The web side of a link challenge (Challenge): the code a page was opened
## with (?c=...), and handing a link with my score to the phone's share
## sheet or the clipboard. No network: the browser only reads its own
## address, and the player picks where the link goes.

const PARAM := "c"


## The challenge code in the page's address, or "" (off the web, or none).
## The code is then taken out of the address, so a reload starts normally.
static func code_from_page() -> String:
	if not OS.has_feature("web"):
		return ""
	var js := """
(function () {
  var u = new URL(window.location.href);
  var c = u.searchParams.get('%s') || '';
  if (c) { u.searchParams.delete('%s'); window.history.replaceState(null, '', u.pathname + u.search + u.hash); }
  return c;
})()
""" % [PARAM, PARAM]
	return str(JavaScriptBridge.eval(js, true))


## A link to this game with the code: the page's own address on the web,
## else the published one (tests, desktop).
static func url_for(code: String, base: String = "") -> String:
	var at := base
	if at == "" and OS.has_feature("web"):
		at = str(JavaScriptBridge.eval("window.location.origin + window.location.pathname", true))
	if at == "":
		at = "https://nextlevelcorp.github.io/mera/"
	return "%s?%s=%s" % [at, PARAM, code.uri_encode()]


## Shares the text and link: "sharing" (the share sheet opened), "copied"
## (the clipboard has it) or "none" (nothing could take it; show the code).
static func share(text: String, code: String) -> String:
	var url := url_for(code)
	if not OS.has_feature("web"):
		DisplayServer.clipboard_set(text + " " + url)
		return "copied"
	var js := """
(function (text, url) {
  if (navigator.share) {
    navigator.share({ text: text, url: url }).catch(function () {});
    return 'sharing';
  }
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(text + ' ' + url).catch(function () {});
    return 'copied';
  }
  return 'none';
})(%s, %s)
""" % [JSON.stringify(text), JSON.stringify(url)]
	return str(JavaScriptBridge.eval(js, true))
