# vanta-crafting

Workbenches for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-crafting.

- **Benches:** use an `item_bench` or `attachment_bench` item to put one down in front of you; the owner can pick
  it back up. Placed benches are kept across restarts. Fixed benches (optionally for one job) can be added in
  `Config.Locations`.
- **Recipes:** each bench has its own list in `config.lua`. The Vanta UI menu shows what each recipe needs, how
  much you have, and which recipes need more reputation. Craft up to `Config.MaxAmount` at once.
- **Crafting:** a skill check (`Config.SkillCheck`, or off), then a progress bar. Failing the skill check loses
  some of one material.
- **Reputation:** each bench has a reputation (`craftingrep`, `attachmentcraftingrep`) kept in the character's
  `metadata.rep`. Recipes can need some, and every item crafted adds `xpGain`.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory)
- [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target) (optional; without it, `[E]` and `[G]` prompts)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core` and `vanta-inventory`:

```cfg
ensure vanta-crafting
```

It also answers to the `qb-crafting` name. Settings and recipes are in `config.lua`. The `item_bench` and
`attachment_bench` items are already in vanta-core's shared items.

### For other resources

Nothing to call: benches are items, and recipes are config. The rep is the normal vanta-core one, so other
resources can read it with `Player.Functions.GetRep('craftingrep')`.

## Security

The server owns the recipes, the benches, the timing and the reputation. The client only asks:

- **Where:** a bench must exist on the server (placed by its item, or in `Config.Locations`) and you must be within
  `Config.UseDistance` of it, both when you start and when you finish. Job benches check your job.
- **What:** the client sends a recipe number and an amount (a whole number from 1 to `Config.MaxAmount`). The
  item, its materials, its reputation and its time all come from the server's config.
- **Materials:** counted over all your slots when you start and again when you finish, then taken before the
  item is given. If any of them can't be taken, or there's no room for the result, everything taken is given back.
- **Time:** the server rolls how long it takes and refuses a finish that comes too early. One craft at a time.
- **Benches:** the bench item is taken when you put one down and only given back when its owner picks it up
  (once). The bench props are local to each client, so nobody can move or delete someone else's.

### Changes from qb-crafting

- **Free workbenches:** `qb-crafting:server:addCraftingTable` gave a bench item to anyone who sent it, as often as
  they liked. Placing one only tried to take the item after the client had already spawned the prop.
- **Craft anywhere, instantly:** `qb-crafting:server:receiveItem` didn't check for a bench nearby, and gave the item
  as soon as it was asked: the progress bar and the skill check were only on the client.
- **Lost materials:** when one material couldn't be taken, the ones already taken were gone for nothing; when the
  result didn't fit, all of them were.
- **Reputation never worked:** the server checked `metadata[xpType]` while vanta-core keeps it in
  `metadata.rep[xpType]`, so every locked recipe stayed locked, and each craft added the whole total again
  (`AddRep(type, current + gain)`) instead of the gain.
- The client decided which material a failed skill check lost (`qb-crafting:server:removeMaterials` removed
  whatever the client named).
- The bench was a networked prop made by the client, which anyone could delete; picking it up just deleted the
  closest one and asked for a new item.
- Replaced: qb-menu, qb-input, the `progressbar` progress bar, `qb-minigames` and qb-target-only interaction, with
  the Vanta UI (menu and skill check), a built-in progress bar and `[E]` prompts when vanta-target is off.
- Only English is included (the old translations used the old texts).

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (54 checks: the old holes, placing and picking up benches, the menu,
amounts, materials, timing, walking away, full pockets, reputation, the skill check, job benches, benches kept
across a restart, the client files compiling and every text key).

## Credits

Based on qb-crafting by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-crafting (see LICENSE).
