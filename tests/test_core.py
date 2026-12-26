from pathlib import Path

from tpf2_forge import luatest

MOD = Path(__file__).resolve().parents[1] / "notifier_1"
game = luatest.Game(MOD)
game.lua.execute(r'''
local core = require "notifier/core"
local logged = {}
print = function(s) logged[#logged + 1] = s end
local function msg(key, level, text, extra)
	local m = { source = "s", key = key, level = level, text = text or key }
	for k, v in pairs(extra or {}) do m[k] = v end
	return m
end
local state = core.new()
local function listed() local t = {} for i, m in ipairs(core.list(state)) do t[i] = m.text end return table.concat(t, ",") end
local function handle(name, param, now) core.handle(state, name, param, now or 0) end

-- replace keeps the confirmation unless the level rises
handle("post", msg("a", "normal", "one"))
handle("post", msg("a", "normal", "two"))
assert(listed() == "two")
handle("confirm", { id = "s/a" })
handle("post", msg("a", "normal", "three"))
assert(listed() == "")
handle("post", msg("a", "important", "four"))
assert(listed() == "four")

-- unusable messages
handle("post", { source = "s", key = "x", level = "normal" })
handle("post", msg("x", "loud"))
handle("post", "nonsense")
assert(listed() == "four" and #logged == 2, #logged) -- once per source

-- order, count, red
handle("post", msg("b", "normal"), 1)
handle("post", msg("c", "normal"), 2)
assert(listed() == "four,c,b")
local count, red = core.count(state)
assert(count == 3 and red)

-- info goes after 60 s and cannot be confirmed
handle("post", msg("i", "info"), 10)
handle("confirm", { id = "s/i" })
core.expire(state, 69)
assert(listed() == "four,i,c,b")
core.expire(state, 70)
assert(listed() == "four,c,b")

-- withdraw, confirmed or not
handle("remove", { source = "s", key = "b" })
handle("confirm", { id = "s/a" })
handle("remove", { source = "s", key = "a" })
handle("post", msg("a", "normal", "again"), 3)
assert(listed() == "again,c")

-- sync: adds, and withdraws the missing only when complete
handle("sync", { source = "s", messages = { msg("d", "important") }, complete = false }, 4)
assert(listed() == "d,again,c")
handle("sync", { source = "other", messages = {}, complete = true })
assert(listed() == "d,again,c")
handle("sync", { source = "s", messages = { msg("d", "important") }, complete = true }, 5)
assert(listed() == "d")

-- limit: unimportant first, oldest first
state = core.new()
handle("post", msg("keep", "important"), 0)
for i = 1, 100 do handle("post", msg("n" .. i, "normal"), i) end
local all = core.list(state)
assert(#all == 100 and all[1].text == "keep" and all[100].text == "n2")

-- foreign senders: wrong types never get in or break anything
state = core.new()
handle("post", { source = {}, key = "a", level = "info", text = "t" })
handle("sync", { source = "s", messages = "x", complete = true })
handle("sync", { source = "s", messages = { 5 }, complete = true })
handle("post", msg("e", "normal", "e", { entity = "12", sender = {} }))
local only = core.list(state)
assert(#only == 1 and only[1].entity == nil and only[1].sender == "s")

handle("post", msg("f", "normal", "f", { entity = 1.5 }))
assert(core.list(state)[1].entity == nil)

-- ticked off messages make room first
state = core.new()
for i = 1, 100 do
	handle("post", msg("c" .. i, "important"), i)
	handle("confirm", { id = "s/c" .. i })
end
handle("post", msg("new", "info"), 101)
assert(listed() == "new")

-- the time is that of the last change, a mere repeat keeps it
state = core.new()
core.handle(state, "post", msg("u", "normal", "one"), 1, "d", "20:00")
core.handle(state, "post", msg("u", "normal", "one"), 2, "d", "20:01")
assert(core.list(state)[1].clock == "20:00")
core.handle(state, "post", msg("u", "normal", "two"), 3, "d", "20:02")
local u = core.list(state)[1]
assert(u.clock == "20:02" and u.arrived == 3)

-- a saved state from nothing
assert(#core.list(core.restore(nil)) == 0 and core.restore(state) == state)
''')
print("core ok")
