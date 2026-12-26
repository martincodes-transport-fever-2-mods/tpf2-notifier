function data()
	return {
		info = {
			minorVersion = 0,
			severityAdd = "NONE",
			severityRemove = "NONE",
			name = _("notifier_name"),
			description = _("notifier_desc"),
			tags = { "Script Mod", "Misc" },
			authors = { { name = "martincodes", role = "CREATOR" } },
		},
		runFn = function()
			-- Senders may check this before they send
			game.config.notifier = { version = 1 }
		end,
	}
end
