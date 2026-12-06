# Point & Pray: Style Guide (draft v0.1)

## Feel
Dark, bloody, edgy, abstract. A sacred space that is wrong: leaning pillars,
impossible arches, floating fragments of stained glass, blood used as a graphic
element (smears, drips, splatter shapes) more than gore realism.
Loud, fast, grimy. Never cute, never clean.

## Palette
| Role | Name | Hex |
| --- | --- | --- |
| Background / void | Abyss | `#0B0A0D` |
| Stone | Ash Stone | `#1E1B1F` |
| Primary accent | Sacrament Red | `#B3121E` |
| Dried blood | Clot | `#5C0A12` |
| Highlight / masks / text | Bone | `#E8E1D3` |
| Loot: coins (glow) | Tithe Gold | `#FFC233` |
| Loot: health (glow) | Vein Red | `#FF2A3A` |
| Loot: butterfly (glow) | Halo Violet | `#9B7BFF` |
| Power-up: cigarette (glow) | Ember | `#FF7A1A` |
Rule: only loot and power-ups glow. Glow colour = meaning, always.

## Shapes and environments
- Architecture: gothic church broken into abstract geometry (tilted planes, floating slabs, fractured crosses).
- Lighting: low ambient, strong red key lights, volumetric fog. The player should read paths by light.
- Enemies: cultists in dark robes with featureless bone masks and a glowing red eye slit.

## Viewmodel (arms and guns)
- Arms always visible, black sleeves, scarred hands, a rosary wrapped on the left wrist.
- Every gun has draw, fire, reload, and inspect animations. Reloads are physical (mag out, mag in, rack).
- Guns look hand-modified and ritual: etched scripture, candle wax, wire, bone grips.

## UI
- Typography: a condensed blackletter-inspired display font for titles (licence must allow commercial use, logged in Notion) and a clean condensed sans for numbers.
- HUD: minimal, bottom-left health + coins, bottom-right ammo. Bone text, Sacrament Red for warnings.
- Touch controls: translucent, large hit areas, never covering the crosshair.
- No pop-up spam. At most one end-of-level summary screen.

## Audio direction
- Music: intense rock with grunge/sludge guitars, distorted bass, pounding drums; tempo rises in combat. Short seamless loops (30 to 60 s).
- SFX: punchy and dry. Guns crack, reloads are mechanical and satisfying, coins chime with a slight reverb "church" tail.
- Voices: cultists whisper and chant; the Pastor is gravel-voiced, sparse lines.
- Format: `.ogg` (Vorbis, q4) for music and SFX; mono SFX, stereo music. Names like `sfx_coin_pickup.ogg`, `mus_narthex_loop.ogg`, `vo_pastor_line01.ogg`.
- Every ElevenLabs prompt is logged in Notion (Sound Log).

## Asset naming
`<type>_<subject>_<variant>.<ext>` e.g. `spr_hud_coin.png`, `tex_stone_floor_01.png`, `sfx_pistol_fire.ogg`.

## Licensing
Only assets we created or that are licensed for commercial use. Every asset gets a row in the Notion Asset/Sound License Log.
