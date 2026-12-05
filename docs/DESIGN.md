# Point & Pray: Design Doc (living)

## Pitch
A fast, movement-heavy first-person shooter. A pastor wakes inside an abstract,
shifting church run by a cult. Each level he pushes deeper, purging cultists and
uncovering what they worship, while trying to find himself and the way out.

## Audience
18+. Players who like fast shooters with movement tech (dash, slide, jump).
Short mobile sessions (3 to 6 minutes per level), fully playable offline.

## Core loop
1. Enter a level, fight through cultist encounters using movement and the map.
2. Enemies drop glowing loot: **gold coins**, **red health**, rare **violet butterflies**
   (coins + heal), and an ember **cigarette** from headshot kills ("Last Smoke": 30 s of tighter aim).
3. Spend coins between levels on weapon upgrades and cosmetic skin crates.
4. Every 5 levels: a new gun with a unique ability. Difficulty ramps each level.

## Weapons (each has a unique ability that benefits the player)
| Unlock | Gun | Class | Ability (draft) |
| --- | --- | --- | --- |
| Start | **Sermon** | Pistol | *Amen Round*: every 6th shot ricochets into the nearest other enemy. |
| Lv 5 | **Tithe Collector** | SMG | Kills refund 2 rounds and pull nearby coins toward you. |
| Lv 10 | **Hellfire Hymnal** | Shotgun | Close-range kills launch you upward (shotgun jump). |
| Lv 15 | **Choir of Nails** | Nail launcher (ridiculous) | Nails pin enemies to walls; pinned enemies explode in blood. |
| Lv 20 | **The Censer** | Flail-gun hybrid (ridiculous) | Swing to reflect projectiles; reflected shots home in. |
Arms are always visible (fully animated draw, fire, reload, inspect).

## Story beats (draft)
- Act 1 *The Narthex* (Lv 1-5): the Pastor wakes at the doors; acolytes in bone masks.
- Act 2 *The Nave of Hands* (Lv 6-10): pews that move; the cult's sermons echo his own voice.
- Act 3 *The Bell Tower Inverted* (Lv 11-15): gravity tilts; the Deacon boss.
- Act 4 *The Vestry* (Lv 16-20): the cult's god is revealed to be a reflection of the Pastor's guilt.

## Economy and monetisation (design only, nothing implemented)
- **One currency: coins.** Earned only by playing. No stamina, no energy, no timers.
- **Skin crates** bought with coins only. Odds shown in-game.
- **Slight pay-to-win (design only, needs owner approval before any real purchase is built):**
  optional one-time "Tithe" coin packs that speed up upgrades. Everything stays earnable by playing.
- **Never:** ads between levels, stamina bars, multiple currencies, paywalls, pop-up spam, always-online.

## Tech
Godot 4.6, GDScript, Compatibility renderer, iOS + Web export. Offline-first; saves stored locally.
