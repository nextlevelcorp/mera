class_name HomeScreen
extends RefCounted
## Whether this page is one an iPhone or iPad may erase the save of: WebKit
## deletes what a page keeps after seven days of use without a visit to it,
## and leaves a page opened from the home screen alone
## (https://webkit.org/tracking-prevention/, read 2026-12-25). Only those
## browsers say whether a page was opened from there. A page inside another
## site's frame (a game portal) cannot be put on the home screen by itself.

const JS := "window.navigator.standalone === false && window.self === window.top ? 'yes' : 'no'"

static var pretend := false   ## the tests and the debug build see it elsewhere too


static func missing() -> bool:
	return pretend or OS.has_feature("web") and str(JavaScriptBridge.eval(JS, true)) == "yes"
