class_name CardShare
extends RefCounted
## Sharing the catch card from the web build (proof sprint: a way for anglers
## to show a friend). Where the browser can share files (the Web Share API,
## on phones), the PNG goes to the phone's share sheet, so it reaches a chat
## or a story in one tap; elsewhere, or if sharing fails, it downloads. The
## game sends nothing itself: the player picks where it goes. The call comes a
## frame after the tap, inside the browser's 5 s user activation (Chrome, and
## WebKit since 2022).

const JS := """
(function () {
  if (window.meraCard) { return; }
  var c = window.meraCard = { last: '' };
  c.canShare = function () {
    try {
      return !!(navigator.share && navigator.canShare && navigator.canShare({ files: [new File([new Uint8Array(8)], 'card.png', { type: 'image/png' })] }));
    } catch (e) { return false; }
  };
  c.download = function (file) {
    var a = document.createElement('a');
    a.href = URL.createObjectURL(file);
    a.download = file.name;
    document.body.appendChild(a);
    a.click();
    setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 4000);
  };
  c.share = function (b64, name, text) {
    var s = atob(b64), bytes = new Uint8Array(s.length);
    for (var i = 0; i < s.length; i++) { bytes[i] = s.charCodeAt(i); }
    var file = new File([bytes], name, { type: 'image/png' });
    if (!c.canShare()) { c.download(file); c.last = 'downloaded'; return c.last; }
    c.last = 'sharing';
    navigator.share({ files: [file], text: text }).then(function () { c.last = 'shared'; }, function (e) {
      // Cancelled, or a second tap while the first sheet is still open.
      if (e && (e.name === 'AbortError' || e.name === 'InvalidStateError')) { c.last = 'cancelled'; return; }
      c.download(file);
      c.last = 'downloaded';
    });
    return c.last;
  };
})();
"""


## Whether this browser can hand a picture to other apps; false off the web.
static func can_share() -> bool:
	if not OS.has_feature("web"):
		return false
	JavaScriptBridge.eval(JS, true)
	# A string answer: the bridge hands a JS boolean back as an int.
	return str(JavaScriptBridge.eval("window.meraCard.canShare() ? 'yes' : 'no'", true)) == "yes"


## Opens the share sheet with the PNG ("sharing"), or downloads it where the
## browser cannot share files ("downloaded"). A share that fails later
## downloads it too; one the player cancels, or a second tap while the sheet
## is open, does nothing.
static func share(png: PackedByteArray, file_name: String, text: String) -> String:
	JavaScriptBridge.eval(JS, true)
	var call := "window.meraCard.share(%s, %s, %s)" % [JSON.stringify(Marshalls.raw_to_base64(png)), JSON.stringify(file_name), JSON.stringify(text)]
	return str(JavaScriptBridge.eval(call, true))
