-- The engine state holds and saves the messages, the UI state shows them.
local core = require "notifier/core"
local window = require "notifier/window"

local state = core.new()
local errors = 0

local function now()
	return api.engine.getComponent(api.engine.util.getWorld(), api.type.ComponentType.GAME_TIME).gameTime / 1000
end

-- The calendar date of the game, shown with each message
local function today()
	local date = game.interface.getGameTime().date
	return string.format("%02d.%02d.%d", date.day, date.month, date.year)
end

local function guarded(fn)
	-- After several errors, rather stay quiet than flood the log
	if errors >= 5 then return end
	local ok, err = pcall(fn)
	if not ok then
		errors = errors + 1
		print("[Notifier] Error: " .. tostring(err))
	end
end

function data()
	return {
		save = function() return state end,
		-- Engine: once from the savegame. UI: again and again with the engine's state
		load = function(saved) state = core.restore(saved) end,
		handleEvent = function(src, id, name, param)
			if id ~= "notifier" then return end
			guarded(function() core.handle(state, name, param, now(), today(), os.date("%H:%M")) end)
		end,
		update = function()
			guarded(function() core.expire(state, now()) end)
		end,
		guiUpdate = function()
			guarded(function() window.update(state) end)
		end,
	}
end
