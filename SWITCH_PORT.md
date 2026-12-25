# Super Mario Bros. Remastered: Nintendo Switch Port Notes

An unofficial homebrew port of **Super Mario Bros. Remastered** (a Godot fan game) to the Nintendo Switch, built with Godot 4.7.2 and a Switch platform exporter. This document lists what was changed and why, so others can reproduce, review or reuse the work. The game version number is unchanged from upstream (1.1.0).

## Credits and attribution

- **Game:** Super Mario Bros. Remastered by JHDev2006 and contributors, licensed GPL-3.0. Upstream: https://github.com/JHDev2006/Super-Mario-Bros.-Remastered-Public
- **Godot Switch platform and exporter:** the godot-platform-switch project (MIT license) and its prebuilt Godot 4.7.2 exporter and export templates.
- **Switch port:** Ant-man, with Claude (AI assistant from Anthropic).
- This is an unofficial fan project, not affiliated with or endorsed by Nintendo. No Nintendo assets and no ROM are included. You must supply your own legally obtained ROM.

## What you need

- A Switch running Atmosphere custom firmware.
- Your own legally obtained `Super Mario Bros. (World).nes` ROM (the game verifies it by hash).
- SD card layout:
  - `/switch/SMBR/SMB1R.nro`
  - `/switch/SMBR/Super Mario Bros. (World).nes` (next to the .nro)
  - `/switch/SMBR/portable.txt` (optional empty file; keeps saves and settings in a `config` folder next to the .nro instead of `data`)
- Launch with full RAM: install a forwarder, or open the Homebrew Menu with a title override (hold R while launching a game). Launching from the Album (applet mode) does not give the game enough memory.

On first launch the game generates its sprite and sound pack from your ROM into `resource_packs/BaseAssets`. This takes a while, once. Do not share those generated files.

## Building from source

1. Install Godot 4.7.2 stable (standard build, not .NET).
2. Add the Switch exporter addon (`addons/switch_exporter/`) from the exporter package for Godot 4.7.2. The prebuilt templates are large, so they are not part of this repository.
3. Project Settings, Rendering, Textures: enable **Import ETC2 ASTC** (required by the Switch). The project uses the Compatibility renderer.
4. Project, Export, Nintendo Switch preset: custom templates from the addon (release and debug), Debug Mode off, Embed PCK on, Scripts set to Binary tokens, and non-resource filters `*.bgm, *.json, *.mp3, *.txt, *.fnt`.
5. Export to `SMB1R.nro`.

## Results

Measured with on-console timing logs; values are approximate.

| Situation | First working port | Final |
| --- | --- | --- |
| Starting a level from the lives screen | about 5 to 7 s of black screen | about 2.5 to 3.3 s, behind a frozen lives screen |
| Returning to the title screen | about 8.5 to 9 s of black | about 4.5 to 5.8 s, behind a frozen frame |
| Pipe cutscene and pipe warps | about 4 to 5 s of black | about 2.5 to 3.3 s, behind a frozen frame |
| Frame rate in 1-1 | about 30 fps | about 60 fps (Visuals: Pixelated, Scaling: Integer, Drop Shadows off) |

## Changes, by area

### 1. Removed or disabled things that cannot run on the Switch

- `project.godot`: `use_discord=false`; the Discord Rich Presence plugin was removed from the enabled plugins and its folder `addons/discord-rpc-gd` was deleted.
- Deleted `godotgif/` (a GDExtension with no Switch build). In `Scripts/Parts/ResourcePackLoader.gd` the one call that loaded `icon.gif` was replaced with a no-op. PNG pack icons still work; GIF icons are not supported.
- Removed the mod loader autoloads (`ModLoaderStore`, `ModLoader`) and the Mod Loader exporter and Mod Tool plugins from the enabled plugins. Early Switch builds crashed during startup while the mod loader was loading its options. `Scripts/Parts/ModsTransfer.gd` (which only migrated old mod folders) was replaced with a no-op stub. The `addons/mod_loader` and `addons/mod_tool` folders remain in the project but are unused.
- `Global.gd`, `get_server_version()`: returns immediately. The startup HTTPS version check is disabled and the game reports the version as unknown.

### 2. Display

- `Scripts/UI/WindowChanger.gd`, `set_window_size()`: returns immediately when `DisplayServer.get_name() == 'Switch'`. Without this, the saved desktop window size (4:3) was applied to the native Switch window and the console stretched it to 16:9.
- Recommended in-game settings (not code): Visuals Pixelated, Scaling Integer, Drop Shadows off.
- New boot splash (`boot_splash.png`, set in `project.godot`): a loading screen based on the game's own icon, shown while the console starts the game.

### 3. Text and translations

- Some scene labels showed raw keys (`HUD_WORLD`, `MENU_SETTINGS`) even though the translation tables were loaded. The cause was not determined. Workaround in `Global.gd`: `_fix_label_text()` (connected to `SceneTree.node_added`) translates the text of Labels and Buttons whose text is a translation key, and `_fix_existing_labels()` does the same once for nodes that already exist at startup.
- Faster startup: `load_default_translations()` now builds only English and the saved language. `ensure_language()` builds another language the first time it is chosen (`WindowChanger.gd` calls it). The connection that rebuilt every language table on each theme change was removed.
- The HUD labels `HUD_WORLD` and `HUD_TIME` were replaced with the plain text `WORLD` and `TIME` in `GameHud.tscn`, `LevelTransition.tscn` and `ChallengeModeResults.tscn`. Side effect: these labels stay in English in every language.

### 4. Loading-time optimizations

The game does a lot of small resource work whenever a scene starts, which is fast on a PC but slow on the Switch CPU. These changes remove repeated work.

- `ResourceSetterNew.gd`: decoded sprite sheets are cached by file path (`img_cache`); loaded sprite JSON files are kept in memory (`json_keep`); and instead of wiping one cache whenever the theme, time or room state changes, there is one cache per state (`state_caches`), cleared only by an explicit `clear_cache()`.
- `ResourceGetter.gd`: decoded atlas textures (`tex_cache`) and pack file lookups (`path_cache`) are cached.
- Removed redundant `ResourceSetterNew.clear_cache()` calls in `Global.update_theme()`, `LevelTransition.value_cleanup()` and `LevelClass.update_theme()`.
- `Global.gd`: while a scene change is in progress (`scene_loading`), the several theme refreshes that scene startup triggers are combined into one deferred refresh (`theme_emit_pending`, `_emit_theme_changed()`).
- Removed the original game’s debug prints that ran on every boot and scene change (settings dump, theme and audio prints).

### 5. Scene transitions (hiding the remaining load time)

- `Global.transition_to_scene()`: waits shortened (0.1 s and 0.15 s became 0.05 s). Instead of fading to black, the current screen is frozen with the game’s own `freeze_screen()` and released with `close_freeze()` when the new scene is ready, so there is no black gap. This is skipped in the Smooth visuals mode, where the freeze function does not work.
- After a scene swap it waits a few frames, and for levels waits (up to 0.7 s) until the HUD time is visible, so a half-initialized level is never shown. It accepts a ready-made Node and swaps it with `change_scene_to_node()`.
- `LevelTransition.gd`: while the lives screen is showing, the next scene is loaded and instantiated in advance (`_prebuild_next_scene()`, `_get_next_scene_path()`), and `transition()` uses it. The lives screen timer in `LevelTransition.tscn` was reduced from 2.0 s to 0.3 s so loading starts right away under the frozen frame.

### 6. Audio and cutscene timing

- New signal `Global.scene_revealed`, emitted when a transition finishes revealing the new scene.
- `PipeCutscene.gd`: the cutscene holds (processing disabled) until `scene_revealed`, then starts its music and animation together, with an 8 s safety timeout.
- `AudioManager.gd`, `handle_music()`: returns early while `Global.scene_loading`, so level and menu music starts at the reveal and not under the frozen screen.

### 7. Gameplay fixes

- `Scripts/Classes/Entities/Projectile.gd`: the check that frees a projectile that spawned off screen now waits two rendered frames instead of one physics step. Below about 50 fps the old check ran before the first frame was drawn, so the on-screen notifier had no answer yet, and fireballs were deleted the moment they appeared.
- `Scenes/Levels/TimeUp.tscn`: the timer was raised from 2.0 s to 4.2 s so the 3.7 s game over jingle finishes.

### 8. Credits

- `credits.txt`: added a Switch Port section.

## Known limitations and untested areas

- The ‘Open Folder’ buttons (resource packs, custom levels, editor blueprints) do nothing on the Switch because there is no file manager. Copy files into the folders on the SD card instead: `config/resource_packs`, `config/custom_levels`, `config/level_packs`, `config/custom_characters`, `config/blueprints` (or `data/...` if you do not use `portable.txt`).
- Online features (level browser, pack downloads) and the level editor were not tested on hardware. The editor is mouse oriented.
- Some harmless messages in the log come from upstream: `There is no animation with name 'LevelTransition'`, `summon_gib` argument errors when stomping a Goomba (an intentional upstream trick), and `res://.tscn` when a projectile is destroyed.
- Frame rate depends on the level. Some levels (for example 1-2) dip below 60 fps.

## Changes that could also go upstream

These are not Switch specific and could be proposed to the original project as separate pull requests:

- The `Projectile.gd` off-screen check fix (affects any low-frame-rate machine).
- The `ResourceSetterNew` and `ResourceGetter` caches (benefit slow machines; needs review by the maintainers).
- Removing the redundant `clear_cache()` calls.
- Skipping the empty `res://.tscn` load in `Projectile.summon_extra_projectile()`.

The Switch specific changes (platform guards, removing Discord, GIF and the mod loader, the version check, the window size guard) belong only in the port.

## License and distribution

- The game is licensed GPL-3.0, so this port is too. If you distribute the `.nro`, make the corresponding source (this repository) available, keep the original copyright notices, and state that the files were modified (this document and the commit history do that).
- Do not distribute the ROM, or any file generated from it such as `resource_packs/BaseAssets`.
- Mario and related characters belong to Nintendo. Keep the project free and non-commercial, and be aware that fan projects using Nintendo characters can receive takedown requests.
