class_name SaveTransfer
extends RefCounted
## Carries a save's code (SaveCode) between the game and the rest of the
## phone: the clipboard, and on the web a file the player keeps. The game
## sends nothing itself.
##
## A browser gives its clipboard and its file picker only to a tap, and the
## game hears of a tap a frame later, too late for some. So a key says what
## it is for as it goes down (copy, ask_paste, ask_file), the browser does it
## as the finger lifts, and the key calls lift() when it is pressed, for a
## tap so quick that the finger was up before the game knew. The answer comes
## later still: fetch it with take().

const FILE_NAME := "mera_save_%s.txt"
const COPIED := "+"
const REFUSED := "!"
const JS := """
(function () {
  if (window.meraSave) { return; }
  var m = window.meraSave = { got: '', todo: null };
  var give = function (t) { m.got = t || ' '; };
  m.lift = function () { var f = m.todo; m.todo = null; if (f) { f(); } };
  m.copy = function (t) {
    m.got = '';
    m.todo = function () {
      if (!navigator.clipboard) { m.got = '!'; return; }
      navigator.clipboard.writeText(t).then(function () { m.got = '+'; }, function () { m.got = '!'; });
    };
  };
  m.paste = function (ask) {
    m.got = '';
    m.todo = function () {
      var typed = function () { var t = window.prompt(ask, ''); if (t !== null) { give(t); } };
      if (!navigator.clipboard || !navigator.clipboard.readText) { typed(); return; }
      navigator.clipboard.readText().then(give, typed);
    };
  };
  m.open = function () {
    m.got = '';
    m.todo = function () {
      var i = document.createElement('input');
      i.type = 'file';
      i.accept = '.txt,text/plain';
      i.style.display = 'none';
      i.onchange = function () {
        i.remove();
        if (i.files[0] && i.files[0].size < 1000000) { i.files[0].text().then(give, function () { give(' '); }); } else { give(' '); }
      };
      document.body.appendChild(i);   // some browsers open no picker for a field outside the page
      i.click();
    };
  };
  m.take = function () { var t = m.got; m.got = ''; return t; };
  window.addEventListener('touchend', m.lift, true);
  window.addEventListener('mouseup', m.lift, true);
})();
"""

static var _here := ""   ## off the web: what the next take() gives


static func has_files() -> bool:
	return OS.has_feature("web")


## Copies the code; take() then gives COPIED, or REFUSED when the browser
## keeps its clipboard to itself.
static func copy(code: String) -> void:
	if _web():
		JavaScriptBridge.eval("window.meraSave.copy(%s)" % JSON.stringify(code), true)
	else:
		DisplayServer.clipboard_set(code)
		_here = COPIED


## Asks for the clipboard's text; ask is what a browser that keeps its
## clipboard to itself says over a field to paste into.
static func ask_paste(ask: String) -> void:
	if _web():
		JavaScriptBridge.eval("window.meraSave.paste(%s)" % JSON.stringify(ask), true)
	else:
		_here = DisplayServer.clipboard_get()


static func ask_file() -> void:
	if _web():
		JavaScriptBridge.eval("window.meraSave.open()", true)


static func lift() -> void:
	if _web():
		JavaScriptBridge.eval("window.meraSave.lift()", true)


static func download(code: String, date: String) -> void:
	JavaScriptBridge.download_buffer(code.to_utf8_buffer(), FILE_NAME % date, "text/plain")


## What the browser answered since the last call, "" if nothing yet.
static func take() -> String:
	if _web():
		return str(JavaScriptBridge.eval("window.meraSave.take()", true))
	var got := _here
	_here = ""
	return got


static func _web() -> bool:
	if not OS.has_feature("web"):
		return false
	JavaScriptBridge.eval(JS, true)
	return true
