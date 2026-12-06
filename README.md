# Point & Pray

A dark, bloody, abstract first-person shooter for iOS (with a web preview build).
You are a pastor trapped in a church that should not exist. Shoot your way
through the cult, find out what they worship, and find your way out.

## Engine: Godot 4.6 (GDScript)

Why Godot:
- Exports to **iOS** and to **Web (HTML5/WebAssembly)** from one project, so every
  weekly demo can go up on Cloudflare Pages and be played from a phone browser.
- Free and MIT-licensed. No royalties, runtime fees or seat licences.
- Light and text-based (scripts, scenes and config are plain text), which suits a
  team that works through Git and pull requests.
- Uses the **Compatibility (OpenGL ES 3 / WebGL 2) renderer** so the same look
  works on iPhone and in mobile Safari.

## Run it

1. Install Godot 4.6.x from https://godotengine.org/download
2. Open this folder as a project and press F5.
   - Desktop: WASD move, mouse aim, click fire, R reload, Space jump, Esc frees mouse.
   - Touch: left thumb moves, right thumb looks, red button fires, pale button reloads.

Headless smoke test (QA runs this before every demo):

```
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
```

## Layout

| Path | What |
| --- | --- |
| `scenes/` | Godot scenes |
| `scripts/` | GDScript (game state, player, enemies, pickups, level) |
| `assets/art`, `assets/audio`, `assets/fonts` | Final assets (also archived in Google Drive, licences logged in Notion) |
| `tests/` | Headless QA tests |
| `docs/` | Design doc, style guide, team briefs |
| `CHANGELOG.md` | Weekly changelog (kept by the Producer) |

## Branches

- `main`: only what the owner has approved.
- `week-00-setup`: studio setup scaffold.
- `week-NN`: one branch per weekly update; a pull request is opened on Day 7
  and merged only after owner approval.
