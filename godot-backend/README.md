# Angry Pigeons — Local Backend Starter

This package is a **local persistence layer**, not an HTTP backend/server. It stores the single-player game's save data in SQLite.

## Pinned setup (Windows x86_64)
- Godot: 4.7.1-stable, Standard (not .NET).
- SQLite extension: godot-sqlite v4.9 by 2shady4u, built against Godot 4.7.1-stable.
- Database: SQLite file at `user://angry_pigeons.db`.

Official Godot archive: https://godotengine.org/download/archive/
SQLite v4.9 release: https://github.com/2shady4u/godot-sqlite/releases/tag/v4.9
SQLite plugin documentation: https://github.com/2shady4u/godot-sqlite

## Install Godot
1. Download Godot 4.7.1-stable Windows x86_64 Standard (not .NET).
2. Extract the ZIP, e.g. to `C:\Godot\Godot_4.7.1`.
3. Run `Godot_v4.7.1-stable_win64.exe`.

## Install SQLite extension
1. Download the v4.9 release archive containing the demo project and compiled binaries. Do not use v5.0-dev.
2. Copy `addons/godot-sqlite` into the game project, preserving structure and matching Windows x86_64 binaries.
3. Open the project and check the Output panel for extension loading errors.

## Add backend scripts
1. Copy `scripts` into the project as `res://scripts/`.
2. Add `DatabaseManager.gd` as an Autoload named `DatabaseManager`.
3. Add `GameData.gd` as an Autoload named `GameData`.
4. Keep DatabaseManager above GameData in the Autoload list.

## Smoke test
Create a temporary scene with a root Node and attach:
```gdscript
extends Node
func _ready() -> void:
    var player: Dictionary = GameData.initialize_player("Player")
    if player.is_empty():
        push_error("Backend initialization failed. Check Output.")
        return
    print("PLAYER: ", player)
    print("LEVELS: ", GameData.get_level_selection())
    print("SETTINGS: ", GameData.get_settings())
    print("DB FILE: ", OS.get_user_data_dir(), "/angry_pigeons.db")
```
Expected: a player is created, three levels are seeded, Level 1 is unlocked, Levels 2 and 3 are locked, and default settings exist. A second run should load the same player.

## Use the data layer
```gdscript
var levels: Array = GameData.get_level_selection()
if GameData.can_play_level(level_id):
    pass # Load scene_path returned by get_level_by_number().
var saved: bool = GameData.record_attempt(
    level_id, final_score, pigeons_used, targets_hit,
    did_complete_level, elapsed_seconds, stars_earned
)
GameData.save_settings(80, 100, false)
```
record_attempt rejects locked levels, stores valid attempts, updates best score, awards stars for completed runs, and unlocks the next sequential level.

## Important notes
- DatabaseManager creates the schema automatically; schema.sql is included for inspection.
- Seeded scene paths are placeholders: `res://scenes/levels/level_01.tscn`, `level_02.tscn`, and `level_03.tscn`. Create scenes or update paths.
- Level geometry, blocks, targets, pigeons, and physics belong in Godot scenes/resources, not SQLite.
- This starter supports one local player. It does not implement login, multiplayer, cloud saves, or online leaderboards.
- The package has not been run inside a local Godot installation; run the smoke test after installing the extension.
