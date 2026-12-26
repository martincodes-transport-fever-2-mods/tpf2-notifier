-- Entry in the bottom bar and the window with the messages.
-- All rows are created once and only relabelled afterwards.
local core = require "notifier/core"

local window = {}

local ID = "notifier."
local POPUP_SECONDS = 10
local LEVELS = { "important", "normal", "info" }

local shown = {}     -- message per row
local rows = 0       -- rows built so far, at most as many as messages are kept
local senders = {}   -- source -> check box
local latest = {}    -- the engine's state, for the check boxes
local known = nil    -- message id -> rank, to notice new ones
local popupUntil = nil
-- Inside a click the game does not find the mod's texts, so clicks only note
-- the wish and the next frame carries it out
local wish = nil

local function byId(name) return api.gui.util.getById(ID .. name) end

local function button(name, content, tooltip, action)
	local b = api.gui.comp.Button.new(content, false)
	b:setId(ID .. name)
	if tooltip then b:setTooltip(tooltip) end
	b:onClick(function() wish = action end)
	return b
end

local function text(name, value)
	local t = api.gui.comp.TextView.new(value or "")
	t:setId(ID .. name)
	return t
end

local function icon(file) return api.gui.comp.ImageView.new(file) end

-- A plain and a red text. The game colours a text for sure only if it has its
-- name from the start, so the one that fits is shown instead of renaming
local function addTexts(layout, plain, red)
	layout:addItem(text(plain))
	local marked = text(red)
	marked:setName("NotifierImportant")
	layout:addItem(marked)
end

local function show(plain, red, important, value)
	local name = important and red or plain
	byId(name):setText(value)
	byId(plain):setVisible(not important, false)
	byId(red):setVisible(important, false)
end

local function createEntry()
	local bar = api.gui.util.getById("gameInfo")
	-- Not built yet: try again next frame
	if not bar or not bar:getLayout() then return false end
	local entry = button("button", text("label"), _("nf_tooltip"), { "toggle" })
	bar:getLayout():addItem(entry)
	return true
end

local function send(name, param)
	api.cmd.sendCommand(api.cmd.make.sendScriptEvent("notifier.lua", "notifier", name, param))
end

local function scrolling(name, content)
	local area = api.gui.comp.ScrollArea.new(content, ID .. name)
	area:setMinimumSize(api.gui.util.Size.new(780, 560))
	area:setMaximumSize(api.gui.util.Size.new(780, 560))
	return area
end

local function checkBox(label, on, setting)
	local box = api.gui.comp.CheckBox.new(label)
	box:setSelected(on, false)
	box:onToggle(function(checked)
		setting.on = checked
		send("setting", setting)
	end)
	return box
end

local list, settings -- the tables of the two tabs

-- A table starts at the top of its scroll area, a box layout would sit in the middle
local function add(rowsTable, item) rowsTable:addRow({ item }) end

local function createWindow()
	list = api.gui.comp.Table.new(1, "NONE")
	add(list, text("none", _("nf_none")))
	settings = api.gui.comp.Table.new(1, "NONE")
	add(settings, text("help", _("nf_popup_help")))
	add(settings, text("popupTitle", _("nf_popup_levels")))
	for index = 1, #LEVELS do
		local level = LEVELS[index]
		add(settings, checkBox(_("nf_level_" .. level) .. ": " .. _("nf_about_" .. level),
			core.levelPopsUp(latest, level), { level = level }))
	end
	add(settings, text("senderTitle", _("nf_popup_senders")))
	senders = {}
	local tabs = api.gui.comp.TabWidget.new("NORTH")
	tabs:addTab(api.gui.comp.TextView.new(_("nf_title")), scrolling("messages", list))
	tabs:addTab(api.gui.comp.TextView.new(_("nf_settings")), scrolling("options", settings))
	tabs:setCurrentTab(0, false)
	local win = api.gui.comp.Window.new(_("nf_button"), tabs)
	win:setId(ID .. "window")
	win:addHideOnCloseHandler()
	win:setPosition(400, 120)
	rows = 0
	return win
end

local function addRow(i)
	local row = api.gui.layout.BoxLayout.new("HORIZONTAL")
	row:addItem(button("tick" .. i, text("mark" .. i, "OK"), _("nf_confirm"), { "tick", i }))
	row:addItem(button("jump" .. i, icon("ui/button/xxsmall/locate.tga"), _("nf_jump"), { "jump", i }))
	addTexts(row, "text" .. i, "alert" .. i)
	local comp = api.gui.comp.Component.new("NotifierRow")
	comp:setId(ID .. "row" .. i)
	comp:setLayout(row)
	add(list, comp)
end

-- Game date, the player's clock and how many minutes of game time ago
local function when(item)
	local parts = {}
	if item.date then parts[#parts + 1] = item.date end
	if item.clock then parts[#parts + 1] = item.clock end
	if item.arrived then
		local now = api.engine.getComponent(api.engine.util.getWorld(), api.type.ComponentType.GAME_TIME).gameTime / 1000
		parts[#parts + 1] = string.format(_("nf_ago"), math.max(0, math.floor((now - item.arrived) / 60)))
	end
	return table.concat(parts, "  ·  ")
end

local function fill(state)
	local items = core.list(state)
	while rows < #items do
		rows = rows + 1
		addRow(rows)
	end
	for i = 1, rows do
		local item = items[i]
		shown[i] = item
		byId("row" .. i):setVisible(item ~= nil, false)
		if item then
			show("text" .. i, "alert" .. i, item.level == "important",
				item.sender .. ": " .. _("nf_level_" .. item.level) .. "  ·  " .. when(item) .. "\n" .. item.text)
			byId("jump" .. i):setVisible(item.action == true
				or item.entity ~= nil and api.engine.entityExists(item.entity), false)
			byId("tick" .. i):setVisible(item.level ~= "info", false)
		end
	end
	byId("none"):setVisible(#items == 0, false)
	for source, name in pairs(state.senders or {}) do
		if not senders[source] then
			senders[source] = checkBox(name, core.senderPopsUp(state, source), { source = source })
			add(settings, senders[source])
		end
	end
end

local function toggleWindow(open)
	local win = byId("window")
	if not win then
		win = createWindow()
		win:setVisible(true, false)
	else
		win:setVisible(open or not win:isVisible(), false)
	end
end

-- Not a window: a new window closes all others the player has not pinned. The game's
-- exclamation mark sits in a layout with free positions over the whole screen
local function createPopup()
	local mark = api.gui.util.getById("menu.warningsButton")
	local layout = mark and mark:getParent():getLayout()
	if not layout then return nil end
	-- Built like the list: only there does the red background show
	local row = api.gui.layout.BoxLayout.new("HORIZONTAL")
	addTexts(row, "popupText", "popupAlert")
	local comp = api.gui.comp.Component.new("NotifierRow")
	comp:setLayout(row)
	local buttons = api.gui.layout.BoxLayout.new("HORIZONTAL")
	buttons:addItem(button("popupOpen", text("popupOpenLabel", _("nf_open")), nil, { "open" }))
	buttons:addItem(button("popupClose", text("popupCloseLabel", "X"), nil, { "dismiss" }))
	local bar = api.gui.comp.Component.new("NotifierRow")
	bar:setLayout(buttons)
	local content = api.gui.layout.BoxLayout.new("VERTICAL")
	content:addItem(comp)
	content:addItem(bar)
	local box = api.gui.comp.Component.new("NotifierPopup")
	box:setId(ID .. "popup")
	box:setLayout(content)
	layout:addItem(box)
	-- 0 to 1: left to right and top to bottom
	for i = 0, layout:getNumItems() - 1 do
		if layout:getItem(i):getId() == ID .. "popup" then layout:setAlignment(i, 0.985, 0.08) end
	end
	return box
end

local function popup(item)
	local box = byId("popup") or createPopup()
	if not box then return end
	show("popupText", "popupAlert", item.level == "important",
		item.sender .. "  ·  " .. (item.clock or "") .. "\n" .. item.text)
	box:setVisible(true, false)
	popupUntil = os.time() + POPUP_SECONDS
end

-- Pops up what is new since the last frame. Not what a savegame already holds
local function announce(state)
	local seen, newest = {}, nil
	for id, item in pairs(state.items) do
		local rank = core.rank(item.level)
		seen[id] = rank
		if known and not item.confirmed and rank > (known[id] or 0)
			and core.levelPopsUp(state, item.level) and core.senderPopsUp(state, item.source)
			and (not newest or item.seq > newest.seq) then
			newest = item
		end
	end
	known = seen
	if newest then popup(newest) end
	if popupUntil and os.time() >= popupUntil then
		popupUntil = nil
		byId("popup"):setVisible(false, false)
	end
end

-- Tells the sender what the player did: its handleEvent gets id "notifier.reply"
local function reply(name, item)
	api.cmd.sendCommand(api.cmd.make.sendScriptEvent("notifier.lua", "notifier.reply", name,
		{ source = item.source, key = item.key }))
end

local function carryOut(action)
	local what, arg = action[1], action[2]
	if what == "toggle" then
		toggleWindow()
	elseif what == "dismiss" then
		byId("popup"):setVisible(false, false)
	elseif what == "open" then
		byId("popup"):setVisible(false, false)
		toggleWindow(true)
	elseif what == "tick" and shown[arg] then
		send("confirm", { id = shown[arg].id })
		reply("confirmed", shown[arg])
	elseif what == "jump" then
		local item = shown[arg]
		if not item then return end
		reply("clicked", item)
		local entity = item.entity
		if not entity or not api.engine.entityExists(entity) then return end
		local ui = api.gui.util.getGameUI()
		ui:getMainRendererComponent():getCameraController():focus(entity, false)
		ui:getViewManager():openWindow(entity, false, 0)
	end
end

-- Called every frame
function window.update(state)
	latest = state
	if not byId("button") and not createEntry() then return end
	if wish then
		local action = wish
		wish = nil
		carryOut(action)
	end
	announce(state)
	local count, important = core.count(state)
	byId("label"):setText(count > 0 and string.format(_("nf_button_count"), count) or _("nf_button"))
	byId("button"):setName(important and "NotifierImportant" or "NotifierButton")
	local win = byId("window")
	if win and win:isVisible() then fill(state) end
end

return window
