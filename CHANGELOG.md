# Changelog

## Update 3: The Reliquary (branch `update-03`, in progress)
- New **Reliquary** button in the Confessional opens sealed relic crates for 25 coins.
- 10 cosmetic Sermon skins across four rarities, odds printed on the crate: Common 60%, Rare 28%, Holy 10%, Miraculous 2%.
- Duplicates melt back into 10 coins. Owned and equipped skins are saved on the device.
- Tap any owned relic to equip it; the Sermon in your hands changes to match. Skins never change damage, mag, fire rate or reload.
- Smoke test covers odds, crate cost, duplicate refund, equip rules, save, and the skin on the gun in level 2.

## Week 00: Studio setup (branch `week-00-setup`, awaiting owner approval)
- Created the Godot 4.6 project (Compatibility renderer for iOS + web).
- Grey-box playable arena: an abstract nave with leaning pillars, a blood altar and a broken cross.
- First-person Pastor with placeholder arms, starter pistol (8-round mag, reload, recoil).
- Cultist Acolyte enemy: chases, contact damage, headshots do double damage.
- Glowing loot: gold coins, red health, violet butterflies (rare), ember cigarette ("Last Smoke", 30 s tighter aim) every 3rd headshot kill.
- Endless waves that scale per level, HUD, touch controls (move / look / fire / reload).
- Headless smoke test in `tests/smoke_test.gd` (passing).
