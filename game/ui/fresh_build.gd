class_name FreshBuild
extends RefCounted
## The web app opens from the files the browser keeps, and the debug build is
## kept by the same worker, so a phone could open an old version for days
## (the owner saw the old sea after three updates, 2027-01-01). At the start the
## page takes a version that is already waiting, before anything is played, and
## asks the site for a newer one; that one waits for the key on the title or
## for the next start. Only this page loads again: another tab may be fishing.

const JS := """(function () {
	if (window.meraFresh || !navigator.serviceWorker) return;
	window.meraFresh = true;
	navigator.serviceWorker.getRegistration().then(function (r) {
		if (!r) return;
		if (r.waiting) {
			navigator.serviceWorker.addEventListener('controllerchange', function () { location.reload(); }, { once: true });
			r.waiting.postMessage('claim');
			return;
		}
		var ask = function () { r.update().catch(function () {}); };
		ask();
		document.addEventListener('visibilitychange', function () { if (!document.hidden) ask(); });
	});
})()"""


static func take() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(JS, true)
