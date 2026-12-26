local ssu = require "stylesheetutil"

function data()
	local result = {}
	local a = ssu.makeAdder(result)
	-- the window: keeps the first button off the edge
	a("Notifier", { padding = { 4, 8, 4, 8 } })
	-- the pop-up is no window and has no background of its own
	a("NotifierPopup", { padding = { 6, 8, 6, 8 }, backgroundColor = ssu.makeColor(20, 35, 45, 230) })
	a("NotifierButton", { padding = { 4, 8, 4, 8 } })
	a("NotifierImportant, #gameInfo NotifierImportant", {
		padding = { 4, 8, 4, 8 },
		backgroundColor = ssu.makeColor(170, 45, 35, 220),
	})
	a("NotifierImportant:hover, #gameInfo NotifierImportant:hover", {
		backgroundColor = ssu.makeColor(205, 65, 50, 240),
	})
	return result
end
