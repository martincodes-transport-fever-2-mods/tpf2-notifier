# Notification Center

A mod for Transport Fever 2: one place for messages from mods. An entry "Notification Center" in the bottom bar shows how many are open and turns red for important ones; its window takes you to the place concerned.

![Notifier entry in the bottom bar, red because of an important message](docs/bar.png)

![Window with the messages, important ones on top in red](docs/messages.png)

The pictures show the game in German with example messages; the mod is translated into 13 languages.

**Pop-ups:** by default only important messages pop up. In the settings you choose for which levels and from which mods.

![Pop-up of a new message](docs/popup.png)

![Settings: pop-ups by level and by mod](docs/settings.png)

## For mod authors

Send messages with a script event. No dependency is needed: without the Notification Center the event does nothing. `game.config.notifier` is set when it is active, so you can keep your own display otherwise.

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

The same call works in the UI and in the engine state (`game.interface.sendScriptEvent` does not exist in the engine).

**Callback:** when the player presses the jump button or ticks it off, the Notification Center sends a script event your engine script receives in `handleEvent`: id `notifier.reply`, name `clicked` or `confirmed`, param `{ source, key }`. Set `action = true` on a message to get the button even without an entity, and do whatever fits in your mod.

| name | parameter | effect |
|---|---|---|
| `post` | the message | adds or replaces it |
| `remove` | `source`, `key` | withdraws it |
| `sync` | `source`, `messages`, `complete` | posts all; with `complete = true` withdraws every other message of that source |

- `info` disappears after 60 seconds of game time. `normal` can be ticked off, `important` stays until ticked off (red entry).
- A ticked message stays hidden while you keep sending its key, until its level rises. Withdraw it once the matter is over.
- At most 100 messages are kept; old unimportant ones go first.
