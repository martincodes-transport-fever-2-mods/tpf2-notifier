from pathlib import Path

from tpf2_forge import luatest

MOD = Path(__file__).resolve().parents[1] / "notifier_1"
game = luatest.Game(MOD)
info = game.run(MOD / "mod.lua").info
for language, texts in game.run(MOD / "strings.lua").items():
    for key in (info.name, info.description):
        assert texts[key] is not None, (language, key)
