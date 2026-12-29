# Ammo Swap

A World of Warcraft addon for hunters: keep a standard set of ammo and special sets for bosses, dungeons, PvP or anything else, and swap with one key or click.

Built for **WoW Forever** (interface `16001`).

## Usage

1. Open the settings with `/ammo`, the minimap button or a right-click on the bar.
2. Drag arrows or bullets into a set. Each set holds up to three kinds, best first. The first one you have, and that fits your weapon, is used.
3. Switch sets with the bar, or click "Set key" next to a set in the settings window and press a key. Right-click removes the key.

There are five sets, and you can rename them all. The bar shows the ones with ammo in them. Shift-drag it to move it.

| Command | What it does |
| --- | --- |
| `/ammo` | Open the settings window |
| `/ammo bosses`, `/ammo 2` | Use a set, by name or number |
| `/ammo auto` | Turn automatic switching on or off |
| `/ammo bar`, `/ammo minimap` | Show or hide the bar or the minimap button |
| `/ammo alert` | See what the out of ammo alert looks like |
| `/ammo status` | Show what's in use |

## Automatic switching

A set can also switch on by itself while you target a boss, in dungeons and raids, or in battlegrounds. Your own choice comes back afterwards. If you pick another set meanwhile, that holds until the situation changes. Sets without usable ammo are skipped.

Many dungeon bosses look like ordinary elites to addons, because the game hides who they are. For those you get a reminder on screen when the fight starts: press the key for your boss set, and your dungeon or standard set comes back when the fight is over.

## Combat

Automatic switching and `/ammo` only work outside combat, so target a boss before you pull. The bar and keys work in combat too, because they use the same kind of command as an `/equip` macro. If the game refuses a swap, it happens when the fight ends.

If you run out of ammo in a fight, hunters get a big alert with a sound. It says what to do: which key to press for a set you still have ammo for, or which ammo to right-click in your bags. It also shows if you start a fight without ammo.

## Installation

Copy this folder to `World of Warcraft/_forever_/Interface/AddOns/AmmoSwap` and restart the game.

## Tests

`lua5.1 tests/run.lua` runs the logic against a small fake game client.

## License

MIT
