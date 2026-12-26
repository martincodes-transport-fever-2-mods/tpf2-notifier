from pathlib import Path

from tpf2_forge import luatest

MOD = Path(__file__).resolve().parents[1] / "notifier_1"
game = luatest.Game(MOD)
game.lua.execute(r'''
local reg = {}
sent = {}
local function widget(a)
	local t = { items = {}, visible = true, first = a }
	function t:setId(i) reg[i] = self; self.id = i end
	function t:setText(s) assert(type(s) == "string"); self.text = s end
	function t:setVisible(v) self.visible = v end
	function t:isVisible() return self.visible end
	function t:setName(n) self.style = n end
	function t:setTooltip() end
	function t:setSelected(v) self.selected = v end
	function t:onToggle(f) self.toggle = f end
	function t:addTab() end
	function t:setCurrentTab() end
	function t:setGravity() end
	function t:addRow(r) table.insert(self.items, r[1]) end
	function t:setMinimumSize() end
	function t:setMaximumSize() end
	function t:onClick(f) self.click = f end
	function t:setLayout(l) self.layout = l end
	function t:getLayout() return self.layout end
	function t:addItem(x) table.insert(self.items, x) end
	function t:addHideOnCloseHandler() end
	function t:setPosition() end
	function t:getId() return self.id or "" end
	function t:getNumItems() return #self.items end
	function t:getItem(i) return self.items[i + 1] end
	function t:setAlignment(i, x, y) self.aligned = { self.items[i + 1], x, y } end
	return t
end
local function new() return { new = function(a) return widget(a) end } end
local bar = widget()
reg["gameInfo"] = widget()
reg["gameInfo"].layout = bar
-- the free layout at the top of the screen that holds the game's exclamation mark
overlay = widget()
local top = widget()
top.layout = overlay
reg["menu.warningsButton"] = widget()
reg["menu.warningsButton"].getParent = function() return top end
overlay:addItem(reg["menu.warningsButton"])
windows = 0
now = 0 -- read and set by the second chunk
game = { interface = { getGameTime = function() return { date = { day = 3, month = 8, year = 2000 } } end } }
api = {
	gui = {
		util = { Size = { new = function() end }, getById = function(i) return reg[i] end, getGameUI = function() return {
			getMainRendererComponent = function() return { getCameraController = function() return {
				focus = function(_, id) focused = id end } end } end,
			getViewManager = function() return { openWindow = function() end } end,
		} end },
		comp = { Table = new(), CheckBox = new(), ScrollArea = new(), TabWidget = new(), TextView = new(), ImageView = new(), Button = new(), Component = new(), Window = { new = function(a) windows = windows + 1; return widget(a) end } },
		layout = { BoxLayout = new() },
	},
	cmd = { sendCommand = function(c) sent[#sent + 1] = c end,
		make = { sendScriptEvent = function(file, id, name, param) return { id = id, name = name, param = param } end } },
	engine = { entityExists = function(id) return id == 7 end, util = { getWorld = function() return 0 end },
		getComponent = function() return { gameTime = now * 1000 } end },
	type = { ComponentType = {} },
}
''')
script = MOD / "res/config/game_script/notifier.lua"
game.lua.execute(script.read_text(encoding="utf-8"))
game.lua.execute(r'''
local engine = data()
local ui = data() -- the UI is a second Lua state: only save and load connect them
local function frame() ui.load(engine.save()); ui.guiUpdate() end
local function get(name) return api.gui.util.getById("notifier." .. name) end

frame()
assert(get("button") and get("label").text == "nf_button" and get("button").style == "NotifierButton")

engine.handleEvent("x", "other", "post", { source = "s", key = 1, level = "important", text = "no" })
engine.handleEvent("x", "notifier", "post", { source = "s", sender = "Mod S", key = 1, level = "important", text = "jam", entity = 7 })
frame()
assert(get("label").text == "nf_button_count", get("label").text)
assert(get("button").style == "NotifierImportant")

get("button").click(); frame()
assert(get("window"):isVisible() and get("alert1").text:find("^Mod S: nf_level_important  ·  03%.08%.2000  ·  %d%d:%d%d  ·  nf_ago\njam$"), get("alert1").text)
assert(get("alert1").style == "NotifierImportant" and get("alert1"):isVisible() and not get("text1"):isVisible())
get("jump1").click(); frame()
assert(focused == 7)
get("tick1").click(); frame()
local command = sent[#sent]
assert(command.id == "notifier.reply" and command.name == "confirmed")
assert(command.param.source == "s" and command.param.key == 1)
command = sent[#sent - 1]
assert(command.id == "notifier" and command.name == "confirm")
assert(sent[1].name == "clicked")
engine.handleEvent("x", command.id, command.name, command.param)
frame()
assert(get("button").style == "NotifierButton" and not get("row1"):isVisible())

-- pop-ups: by default only important ones; a muted sender never
local function arrive(key, level, source)
	if get("popup") then get("popup"):setVisible(false) end
	engine.handleEvent("x", "notifier", "post", { source = source or "s", key = key, level = level, text = "p" .. key })
	frame()
	return get("popup") ~= nil and get("popup"):isVisible()
end
assert(not arrive(20, "normal"))
-- a window would close every window of the player that is not pinned
local before = windows
assert(arrive(21, "important") and get("popupAlert").text:find("^s  ·  %d%d:%d%d\np21$") and get("popupAlert"):isVisible())
engine.handleEvent("x", "notifier", "setting", { level = "normal", on = true })
assert(arrive(22, "normal"))
assert(windows == before, "the pop-up is a window")
assert(overlay.aligned[1] == get("popup") and overlay.aligned[2] > 0.9 and overlay.aligned[3] < 0.2)
assert(#overlay.items == 2, "built once")
get("popupClose").click(); frame(); assert(not get("popup"):isVisible())
assert(arrive(25, "important")); get("popupOpen").click(); frame()
assert(not get("popup"):isVisible() and get("window"):isVisible())
engine.handleEvent("x", "notifier", "remove", { source = "s", key = 25 })
engine.handleEvent("x", "notifier", "setting", { source = "s", on = false })
assert(not arrive(23, "important") and arrive(24, "important", "t"))
for key = 20, 24 do engine.handleEvent("x", "notifier", "remove", { source = key == 24 and "t" or "s", key = key }) end
frame()

-- info: no tick button, gone after 60 s
engine.handleEvent("x", "notifier", "post", { source = "s", key = 2, level = "info", text = "hi" })
frame()
assert(get("row1"):isVisible() and not get("tick1"):isVisible() and not get("jump1"):isVisible())
now = 60
engine.update(); frame()
assert(not get("row1"):isVisible())
''')
game.lua.execute(r'''
-- loading: a fresh engine state gets what the savegame holds
local first = data()
first.load(nil)
first.handleEvent("x", "notifier", "post", { source = "s", key = 9, level = "important", text = "kept" })
local saved = first.save()
data().load(nil)
local fresh = data()
fresh.load(saved)
assert(fresh.save().items["s/9"].text == "kept")
''')
print("script ok")
