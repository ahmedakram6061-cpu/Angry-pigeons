extends Node

## Requires the godot-sqlite GDExtension by 2shady4u.
## Add this script as an Autoload named: DatabaseManager

const DATABASE_PATH := "user://angry_pigeons.db"
var _db: SQLite
var is_ready: bool = false

func _ready() -> void:
    initialize()

func initialize() -> bool:
    if is_ready:
        return true
    _db = SQLite.new()
    _db.path = DATABASE_PATH
    _db.foreign_keys = true
    _db.verbosity_level = 1
    if not _db.open_db():
        push_error("Could not open Angry Pigeons database: " + _db.error_message)
        return false

    # Mark ready before schema helpers call execute().
    is_ready = true
    if not _create_schema():
        close_database()
        return false
    if not _seed_default_levels():
        close_database()
        return false
    print("Angry Pigeons database ready: ", DATABASE_PATH)
    return true

func close_database() -> void:
    if _db != null and is_ready:
        _db.close_db()
        is_ready = false

func execute(sql: String, params: Array = []) -> bool:
    if not _ensure_ready():
        return false
    var success := _db.query(sql) if params.is_empty() else _db.query_with_bindings(sql, params)
    if not success:
        push_error("SQLite query failed: %s | %s" % [sql, _db.error_message])
    return success

func fetch_all(sql: String, params: Array = []) -> Array:
    if not execute(sql, params):
        return []
    return _db.query_result.duplicate(true)

func fetch_one(sql: String, params: Array = []) -> Dictionary:
    var rows := fetch_all(sql, params)
    return {} if rows.is_empty() else rows[0]

func last_error() -> String:
    return "Database is not initialized." if _db == null else _db.error_message

func _ensure_ready() -> bool:
    return true if is_ready and _db != null else initialize()

func _create_schema() -> bool:
    var statements: Array[String] = [
        """CREATE TABLE IF NOT EXISTS player_profiles (
            id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
            display_name TEXT NOT NULL DEFAULT 'Player',
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );""",
        """CREATE TABLE IF NOT EXISTS levels (
            id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
            level_number INTEGER NOT NULL UNIQUE CHECK (level_number > 0),
            name TEXT NOT NULL,
            difficulty TEXT NOT NULL CHECK (difficulty IN ('easy', 'medium', 'hard')),
            scene_path TEXT NOT NULL UNIQUE,
            is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );""",
        """CREATE TABLE IF NOT EXISTS level_progress (
            id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
            player_id TEXT NOT NULL,
            level_id TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'locked' CHECK (status IN ('locked', 'unlocked', 'completed')),
            best_score INTEGER NOT NULL DEFAULT 0 CHECK (best_score >= 0),
            stars_earned INTEGER NOT NULL DEFAULT 0 CHECK (stars_earned BETWEEN 0 AND 3),
            completed_at TEXT,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (player_id) REFERENCES player_profiles(id) ON DELETE CASCADE,
            FOREIGN KEY (level_id) REFERENCES levels(id) ON DELETE RESTRICT,
            UNIQUE (player_id, level_id)
        );""",
        """CREATE TABLE IF NOT EXISTS gameplay_attempts (
            id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
            player_id TEXT NOT NULL,
            level_id TEXT NOT NULL,
            score INTEGER NOT NULL DEFAULT 0 CHECK (score >= 0),
            pigeons_used INTEGER NOT NULL DEFAULT 0 CHECK (pigeons_used >= 0),
            targets_hit INTEGER NOT NULL DEFAULT 0 CHECK (targets_hit >= 0),
            completed INTEGER NOT NULL DEFAULT 0 CHECK (completed IN (0, 1)),
            duration_seconds INTEGER NOT NULL DEFAULT 0 CHECK (duration_seconds >= 0),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (player_id) REFERENCES player_profiles(id) ON DELETE CASCADE,
            FOREIGN KEY (level_id) REFERENCES levels(id) ON DELETE RESTRICT
        );""",
        """CREATE TABLE IF NOT EXISTS game_settings (
            id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
            player_id TEXT NOT NULL UNIQUE,
            music_volume INTEGER NOT NULL DEFAULT 100 CHECK (music_volume BETWEEN 0 AND 100),
            sfx_volume INTEGER NOT NULL DEFAULT 100 CHECK (sfx_volume BETWEEN 0 AND 100),
            fullscreen INTEGER NOT NULL DEFAULT 0 CHECK (fullscreen IN (0, 1)),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (player_id) REFERENCES player_profiles(id) ON DELETE CASCADE
        );""",
        "CREATE INDEX IF NOT EXISTS idx_level_progress_player ON level_progress(player_id);",
        "CREATE INDEX IF NOT EXISTS idx_gameplay_attempts_player ON gameplay_attempts(player_id);",
        "CREATE INDEX IF NOT EXISTS idx_gameplay_attempts_level ON gameplay_attempts(level_id);",
        "CREATE INDEX IF NOT EXISTS idx_gameplay_attempts_created ON gameplay_attempts(created_at);",
        "CREATE INDEX IF NOT EXISTS idx_levels_active ON levels(is_active);"
    ]
    for statement in statements:
        if not execute(statement):
            return false
    return true

func _seed_default_levels() -> bool:
    var default_levels: Array[Dictionary] = [
        {"number": 1, "name": "First Flight", "difficulty": "easy", "scene": "res://scenes/levels/level_01.tscn"},
        {"number": 2, "name": "Wooden Trouble", "difficulty": "medium", "scene": "res://scenes/levels/level_02.tscn"},
        {"number": 3, "name": "Pigeon Challenge", "difficulty": "hard", "scene": "res://scenes/levels/level_03.tscn"}
    ]
    for level in default_levels:
        var success := execute(
            """INSERT OR IGNORE INTO levels (level_number, name, difficulty, scene_path)
            VALUES (?, ?, ?, ?);""",
            [level.number, level.name, level.difficulty, level.scene]
        )
        if not success:
            return false
    return true
