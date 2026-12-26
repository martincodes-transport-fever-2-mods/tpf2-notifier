-- The messages and their lifetime. Pure computation without game API,
-- times in seconds of game time. The state is what the savegame stores.
local core = {}

local LIMIT, INFO_SECONDS = 100, 60
local RANK = { info = 1, normal = 2, important = 3 }

function core.new()
	return { items = {}, seq = 0 }
end

function core.restore(saved)
	return saved and saved.items and saved or core.new()
end

local function idOf(message)
	return tostring(message.source) .. "/" .. tostring(message.key)
end

local function trim(state)
	local ids = {}
	for id in pairs(state.items) do ids[#ids + 1] = id end
	if #ids <= LIMIT then return end
	-- Ticked off first, then unimportant before important, then the oldest first
	table.sort(ids, function(a, b)
		local x, y = state.items[a], state.items[b]
		if not x.confirmed ~= not y.confirmed then return x.confirmed == true end
		local xi, yi = x.level == "important", y.level == "important"
		if xi ~= yi then return yi end
		return x.seq < y.seq
	end)
	for i = 1, #ids - LIMIT do state.items[ids[i]] = nil end
end

-- Once per source: a sender posting every frame must not flood the log
local complained = {}
local function complain(message)
	local source = tostring(type(message) == "table" and message.source)
	if complained[source] then return end
	complained[source] = true
	print("[Notifier] Message ignored, source " .. source .. ": source, key, level or text unusable")
end

local function post(state, message, now, date, clock)
	-- Any mod may send: nothing unusable gets into the savegame
	if type(message) ~= "table" or type(message.source) ~= "string"
		or (type(message.key) ~= "string" and type(message.key) ~= "number")
		or type(message.text) ~= "string" or not RANK[message.level] then
		complain(message)
		return
	end
	local id = idOf(message)
	local old = state.items[id]
	-- The time shown is that of the last change: of the text, or a raised level
	local kept = old and old.text == message.text and RANK[message.level] <= RANK[old.level] and old
	if not old then state.seq = state.seq + 1 end
	state.items[id] = {
		source = message.source,
		key = message.key,
		action = message.action == true or nil,
		sender = type(message.sender) == "string" and message.sender or message.source,
		level = message.level,
		text = message.text,
		-- Whole numbers only: the game may choke on others, and the message is saved
		entity = type(message.entity) == "number" and message.entity >= 0 and message.entity % 1 == 0
			and message.entity or nil,
		confirmed = old and old.confirmed and RANK[message.level] <= RANK[old.level] or nil,
		seq = old and old.seq or state.seq,
		at = now,
		date = kept and kept.date or date,
		clock = kept and kept.clock or clock,
		arrived = kept and kept.arrived or now,
	}
	state.senders = state.senders or {}
	state.senders[message.source] = state.items[id].sender
	trim(state)
	return id
end

-- name: post, remove, confirm or sync
function core.handle(state, name, param, now, date, clock)
	if name == "post" then
		post(state, param, now, date, clock)
	elseif type(param) ~= "table" then
		return
	elseif name == "remove" then
		state.items[idOf(param)] = nil
	elseif name == "setting" then
		-- Pop-ups on or off, for a level or for one sender
		local settings = state.settings or {}
		state.settings = settings
		if RANK[param.level] then
			settings.levels = settings.levels or {}
			settings.levels[param.level] = param.on == true
		elseif type(param.source) == "string" then
			settings.muted = settings.muted or {}
			settings.muted[param.source] = param.on ~= true or nil
		end
	elseif name == "confirm" then
		local item = state.items[param.id]
		if item and item.level ~= "info" then item.confirmed = true end
	elseif name == "sync" then
		local kept = {}
		if type(param.messages) ~= "table" then return end
		for _, message in ipairs(param.messages) do
			if type(message) == "table" then message.source = param.source end
			local id = post(state, message, now, date, clock)
			if id then kept[id] = true end
		end
		-- Not complete: the sender does not know everything yet, so nothing is withdrawn
		if not param.complete then return end
		for id, item in pairs(state.items) do
			if item.source == param.source and not kept[id] then state.items[id] = nil end
		end
	end
end

function core.expire(state, now)
	for id, item in pairs(state.items) do
		if item.level == "info" and now - item.at >= INFO_SECONDS then state.items[id] = nil end
	end
end

-- By default only important messages pop up
function core.levelPopsUp(state, level)
	local on = ((state.settings or {}).levels or {})[level]
	if on == nil then return level == "important" end
	return on
end

function core.senderPopsUp(state, source)
	return not ((state.settings or {}).muted or {})[source]
end

function core.rank(level) return RANK[level] end

-- Unconfirmed messages: important first, then newest first
function core.list(state)
	local list = {}
	for id, item in pairs(state.items) do
		if not item.confirmed then
			list[#list + 1] = { id = id, source = item.source, key = item.key,
				action = item.action, sender = item.sender, level = item.level, text = item.text,
				entity = item.entity, date = item.date, clock = item.clock, arrived = item.arrived, seq = item.seq }
		end
	end
	table.sort(list, function(a, b)
		local x, y = a.level == "important", b.level == "important"
		if x ~= y then return x end
		return a.seq > b.seq
	end)
	return list
end

-- Number of unconfirmed messages and whether one is important
function core.count(state)
	local list = core.list(state)
	return #list, list[1] ~= nil and list[1].level == "important"
end

return core
