local ssu = require "stylesheetutil"

function data()
	local result = {}
	local a = ssu.makeAdder(result)
	-- the window: keeps the first button off the edge
	a("Notifier", { padding = { 4, 8, 4, 8 } })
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
