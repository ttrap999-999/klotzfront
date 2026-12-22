---
name: roblox-in-this-town
description: Guide for porting Klotzfront (the browser block shooter in index.html) to a Roblox experience with Luau. Use when the user asks to rebuild, port or continue Klotzfront on Roblox or in Roblox Studio, to write Luau for its weapons, building, zone, bots, maps, waves, shop or battle pass, or to convert its values to studs. Not for changes to the browser game itself.
---

# Porting Klotzfront to Roblox

Klotzfront is one file, `index.html`: Three.js, a voxel world, German identifiers
and UI strings. The port is a rewrite in Luau, not a translation. Keep the rules,
numbers and map layout. Replace rendering, physics, networking and accounts with
Roblox services.

## Ground rules

- Leave `index.html` alone unless asked. It is the live game on GitHub Pages.
- Put the port in `roblox/`, as a Rojo project, unless the user already has a
  Studio project or prefers pasting scripts into Studio.
- `index.html` is the source of truth. Look values up there with `grep` when
  porting a system; the numbers below can go stale. Some lines hold megabytes of
  base64, so always cut the output: `grep -n "const ZPH" index.html | cut -c1-600`.
- Claude can write Luau here but cannot run Studio. Say what was not tested and
  give the user short steps to test it (Play, or Test with several clients).
- Check current Roblox docs (create.roblox.com/docs) for API limits and policy
  before relying on them. If the network blocks the site, say so.
- Build one playable step at a time, in the order below. Do not generate the
  whole game in one go.

## Where things are in index.html

| System | Search for |
|---|---|
| Weapons, skins, paints, parachutes | `const WEAPONS`, `SKINS`, `PAINTS`, `CHUTES` |
| Pickaxe (added to WEAPONS later) | `id: 'hacke'`, `function swing` |
| Rarity | `const RAR`, `rollRar` |
| Shooting, damage, explosions | `function fire`, `damage`, `explode`, `hurt` |
| Player movement, fall, swim, glide | `function update(dt)` |
| Building and harvesting | `pieceCells`, `updBuild`, `PIECE_HP`, `MAT_OF`, `hitStruct` |
| Match start, bots, storm zone | `function newBR`, `updSoldier`, `ZPH`, `updZone` |
| Chests and loot | `function openChest`, `dropPickup` |
| Knockdown, revive, reboot vans | `BLEED_T`, `function teamUpdate` |
| Cars | `const CAR`, `function carDrive` |
| Wave mode | `function startWave`, `ETYPES`, `const SHOP` |
| Maps | `genFrostmere`, `genLindlar`, `genArena` |
| Currency, XP, battle pass | `addXP`, `buyItem`, `BP_TIERS`, `bpSync` |
| Translations (German keys) | `const I18N` |

## Units

Use **1 block = 3 studs**. A 1.8-block player becomes 5.4 studs, close to a
Roblox character. Put it in one constant, `Config.STUDS_PER_BLOCK = 3`.

- Distances, speeds and accelerations: multiply by 3. Times, HP and damage: keep.
- Axes match (Y up, forward is -Z). The source uses (i, k, j) = (x, height, z).

| Value | Browser | Roblox |
|---|---|---|
| Walk / sprint | 5.4 / 8.4 blocks/s | 16.2 / 25.2 studs/s |
| Crouch, aim, knocked | x0.5, x0.7, 1.7 blocks/s | x0.5, x0.7, 5.1 studs/s |
| Gravity / jump speed | 24 / 8 | 72 / 24 (about 4 studs high) |
| Fall damage | (v - 18.5) x 3.5 | convert v back to blocks/s first |
| Hitscan range | 90 blocks | 270 studs |
| Frostmere map | 416 x 416 blocks | 1248 x 1248 studs |

`Workspace.Gravity` defaults to 196.2. Setting it to 72 gives the original floaty
jump but also changes vehicles and loose parts, so decide it once, early.

## Rules that are easy to get wrong

- Luau arrays start at 1, JavaScript arrays at 0. Weapon indices, `RAR`, `ZPH`,
  battle pass tiers and `wi + 10 * rarity` pickup codes all assume 0. Use string
  ids (`"hagel"`) as keys and separate `weaponId` and `rarity` fields.
- Zone damage is `dps * 2` once per second, so the real values are 2, 4, 6, 10,
  14, 20. `f` is the factor for the next radius; the last phase closes to 0.
- `spread` is an offset in screen space, not an angle. Convert it with the camera
  field of view, or retune it and tell the user.
- `rate` is seconds between shots, not shots per second.
- Headshots do x1.8, the LANZE x2.5. Rarity multiplies damage from 1 to 1.38.
- Shield absorbs damage before health. Both max out at 100 in battle royale.
- In battle royale everyone starts with only the pickaxe and no materials.
- `endBR` still assumes 20 players: rewards use `21 - place` and the text says
  "VON 20", but `MAXP` is 50. Scale rewards to the real player count and never
  let them go below 0.
- Building: 4 pieces (wall, floor, stairs, roof) on a 3-block grid (9 studs),
  10 material each. HP: wood 150, stone 220, metal 300. A piece breaks as a whole.
- Solo matches are filled with bots up to 50. Only squads use knockdown; the
  matching timers are bleed-out 30 s, revive 4.5 s, reboot 4 s.

## Architecture

The browser game trusts the party leader's client. In Roblox the server decides.

```
roblox/
  default.project.json
  src/shared/    Config, Weapons, Zone, Pieces, Items (data and pure functions)
  src/server/    MatchService, CombatService, BuildService, LootService,
                 BotService, ZoneService, DataService
  src/client/    Input, Camera, WeaponView, BuildPreview, Hud, Lobby, Effects
```

- The client sends intent only: fire (origin, direction), reload, place piece,
  open chest, buy. Never accept damage, hits, currency or item grants from it.
- For each request the server checks argument types, alive state, fire rate,
  ammo, distance from the character, and cost. Reject NaN values.
- Shooting: the client draws tracer and recoil at once; the server raycasts with
  `workspace:Raycast` and applies damage.
- Send cosmetic effects through `UnreliableRemoteEvent`, everything that matters
  through `RemoteEvent`.
- Keep shield and ammo in server state, shown to the client by attributes.

| Browser | Roblox |
|---|---|
| PeerJS, `NET.*`, `netSend` | Server state, RemoteEvents, replication |
| Firebase account, `save`, `persist` | `DataStoreService` with `UpdateAsync`, retries and session locking |
| Party codes, friends | Roblox friends and invites, `TeleportService` with reserved servers |
| HTML/CSS HUD | `ScreenGui`, scaled for phones |
| `I18N` | `LocalizationTable` and `Translator` |
| `updSoldier` movement | `PathfindingService` plus steering |
| `THREE.InstancedMesh` trees, grass | MeshParts and Terrain decoration |
| Synth audio (`PFX`, `SFX`) | `Sound` instances with uploaded or Creator Store audio |

Drop the login screen, email and password, and the unlock code for the map editor.

## Maps

Do not create one Part per voxel: Frostmere is 416 x 416 x 80 cells.

1. Ground, snow, rock and water: `Terrain`, written in chunks with `WriteVoxels`.
   Terrain voxels are 4 studs, blocks are 3, so resample the height map.
2. Buildings: merge cells of the same material into large anchored Parts, or
   build prefabs per style from `STYLES` and place them at the source positions.
3. Turn on `StreamingEnabled`, and yield between chunks while building.

Start with `genArena` (40 x 40) for combat testing, then Frostmere. `genLindlar`
is switched off in the browser game (`MAP_OFF`), so port it only if asked.
The generators use `Math.random`; use a seeded `Random.new(seed)` instead. The
result will not match the browser map cell for cell, but town positions
come from fixed coordinates and should.

## Shop and policy

- Gold and gems earned in play are plain saved numbers.
- Selling gems for real money needs Developer Products: grant them only in
  `MarketplaceService.ProcessReceipt`, and only once per purchase id. The euro
  prices in `GEMPACKS` do not carry over; ask the user for Robux prices.
- Ask before adding any paid feature. Do not add paid random items.
- Player-written text shown to others must go through `TextService` filtering.
- Remind the user to answer the content questionnaire truthfully: the game has
  weapons and combat.

## Assets and licences

Check the credits near each embedded asset before reusing it.

- The grass photo texture is GPL 2.0: do not upload it, use Terrain grass.
- The gunshot recordings are CC BY 3.0: reuse needs visible credit to Vincent
  Sevedge. Replacing them is simpler.
- Uploading images, meshes or audio needs the user's Roblox account. List what is
  needed and use clearly named placeholder ids. Never invent asset ids.

## Build order

1. Rojo project, `Config`, movement, and the arena as a flat test map.
2. BLASTER end to end with server-side hits, then the other weapons.
3. Health, shield, death, pickups, chests, rarity.
4. Harvesting and building.
5. Zone, helicopter drop, gliding, match loop with a few players.
6. Bots, then wave mode, which reuses combat and the arena.
7. Frostmere, cars, swimming.
8. Squads: knockdown, revive, reboot vans.
9. Saving, lobby, cosmetics, battle pass, shop.

After each step, tell the user what works, how to test it, and what is untested.
