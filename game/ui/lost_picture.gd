class_name LostPicture
extends RefCounted
## A phone can take the drawing surface away from a page, mostly one that was
## in the background ("WebGL context lost"). The engine then shows an English
## box that asks for a reload, over a black view: the game seems to have
## thrown the player out. Here the page starts again by itself instead, and
## the title says why (2026-12-25). Nothing is lost by it: the file on the
## phone already holds the trip (Profile.flush_trip).

## Taken away again this soon after a restart, the page is left to the
## engine's box, or it could go round for ever.
const AGAIN_MS := 60000
const JS := """
(function () {
  if (window.meraPicture) { return; }
  var key = 'mera.picture', store = window.sessionStorage, last = 0, back = false;
  try { last = Number(store.getItem(key + '.at')) || 0; back = store.getItem(key) === '1'; store.removeItem(key); } catch (e) {}
  window.meraPicture = { back: back };
  document.querySelector('canvas').addEventListener('webglcontextlost', function (ev) {
    if (Date.now() - last < %d) { return; }
    try { store.setItem(key + '.at', String(Date.now())); store.setItem(key, '1'); } catch (e) { return; }
    ev.stopImmediatePropagation();
    window.location.reload();
  }, true);
})();
"""


## Watches the page from here on; nothing off the web.
static func watch() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(JS % AGAIN_MS, true)


## Whether this page began because the last one lost its picture.
static func came_back() -> bool:
	return OS.has_feature("web") and str(JavaScriptBridge.eval("window.meraPicture && window.meraPicture.back ? 'yes' : 'no'", true)) == "yes"
