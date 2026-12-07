Open this folder in Godot 4 (double-click project.godot). The game starts by itself once the editor
has loaded, and its game window is maximized; press F5 to restart it. To stop the auto start,
delete addons/graybox_autoplay.
Arrows or WASD move, Space jumps, Up/Down climb ladders, Down + Space drops through a thin plank
(ordinary floor never lets you through),
Tab or M shows the whole map, R returns to the start, H shows hidden walls.
Esc (pad Start) opens the system menu: resume, sound, controls (rebind keys), save and load progress,
restart, quit. It is the shared menu from godot-games shared/addons/game_menu.
Yellow = ladder (its top is a short bar level with the floor), blue = lift (carries you up),
orange = moving platform (rides across a gap), planks that sink while you stand on them,
red = gate (step on its green switch), purple = one-sided door (opens from the far side),
short yellow rungs hanging at the top of a shaft = ladder not yet kicked down (reach its top),
yellow dots = rewards. Hairline cracks on a wall = something behind it.
Body 26x110 px, jump 113 px, speed 260 px/s, gravity 1800.
This is a walk test of a generated graybox, not tuned to any game's real controller.
