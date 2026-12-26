from pathlib import Path

from tpf2_forge import luatest

MOD = Path(__file__).resolve().parents[1] / "notifier_1"
game = luatest.Game(MOD)
info = game.run(MOD / "mod.lua").info
for language, texts in game.run(MOD / "strings.lua").items():
    for key in (info.name, info.description):
        assert texts[key] is not None, (language, key)

# shown as Notification Center everywhere; "notifier" is only the name in the code
import os
_names = open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'notifier_1', 'strings.lua'), encoding='utf8').read()
assert 'Notifier' not in _names, 'old name still shown'
assert _names.count('nf_button = "Benachrichtigungscenter"') == 1
