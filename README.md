# Notifier

A mod for Transport Fever 2: one place for messages from mods. An entry "Notifier" in the bottom bar shows how many are open and turns red for important ones; its window takes you to the place concerned.

## For mod authors

Send messages with a script event. No dependency is needed: without the Notifier the event does nothing. `game.config.notifier` is set when it is active, so you can keep your own display otherwise.

```lua
-- from the UI state (guiUpdate, button clicks)
api.cmd.sendCommand(api.cmd.make.sendScriptEvent("my_mod.lua", "notifier", "post", {
	source = "author_my_mod",   -- unique id of your mod
	sender = "My Mod",          -- shown name, optional
	key = "depot-full",         -- same source and key replace the message
	level = "normal",           -- "info", "normal" or "important"
	text = _("my_text"),        -- already translated
	entity = depotId,           -- optional: the player can jump there
}))
```

In the engine state use `game.interface.sendScriptEvent("notifier", "post", message)`.

**Callback:** when the player presses the jump button or ticks it off, the Notifier sends a script event your engine script receives in `handleEvent`: id `notifier.reply`, name `clicked` or `confirmed`, param `{ source, key }`. Set `action = true` on a message to get the button even without an entity, and do whatever fits in your mod.

| name | parameter | effect |
|---|---|---|
| `post` | the message | adds or replaces it |
| `remove` | `source`, `key` | withdraws it |
| `sync` | `source`, `messages`, `complete` | posts all; with `complete = true` withdraws every other message of that source |

- `info` disappears after 60 seconds of game time. `normal` can be ticked off, `important` stays until ticked off (red entry).
- A ticked message stays hidden while you keep sending its key, until its level rises. Withdraw it once the matter is over.
- At most 100 messages are kept; old unimportant ones go first.
