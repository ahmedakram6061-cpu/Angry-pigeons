extends Node

## Add this script as an Autoload named: GameData
## It uses DatabaseManager for all SQLite access.

var current_player: Dictionary = {}

func initialize_player(display_name: String = "Player") -> Dictionary:
    if not DatabaseManager.is_ready and not DatabaseManager.initialize():
        return {}

    current_player = DatabaseManager.fetch_one(
        "SELECT * FROM player_profiles ORDER BY created_at LIMIT 1;"
    )

    if current_player.is_empty():
        if not DatabaseManager.execute(
            "INSERT INTO player_profiles (display_name) VALUES (?);",
            [display_name]
        ):
            return {}
        current_player = DatabaseManager.fetch_one(
            "SELECT * FROM player_profiles ORDER BY created_at LIMIT 1;"
        )

    if current_player.is_empty():
        push_error("Player profile could not be created or loaded.")
        return {}

    _ensure_player_records()
    return current_player

func _ensure_player_records() -> void:
    var player_id: String = str(current_player.id)
    DatabaseManager.execute(
        """INSERT OR IGNORE INTO game_settings (player_id)
        VALUES (?);""",
        [player_id]
    )
    DatabaseManager.execute(
        """INSERT OR IGNORE INTO level_progress (player_id, level_id, status)
        SELECT ?, id,
            CASE WHEN level_number = 1 THEN 'unlocked' ELSE 'locked' END
        FROM levels
        WHERE is_active = 1;""",
        [player_id]
    )

func get_level_selection() -> Array:
    if current_player.is_empty():
        return []
    return DatabaseManager.fetch_all(
        """SELECT l.id, l.level_number, l.name, l.difficulty, l.scene_path,
            COALESCE(lp.status, 'locked') AS status,
            COALESCE(lp.best_score, 0) AS best_score,
            COALESCE(lp.stars_earned, 0) AS stars_earned
        FROM levels l
        LEFT JOIN level_progress lp
            ON lp.level_id = l.id AND lp.player_id = ?
        WHERE l.is_active = 1
        ORDER BY l.level_number ASC;""",
        [str(current_player.id)]
    )

func can_play_level(level_id: String) -> bool:
    if current_player.is_empty():
        return false
    var progress := DatabaseManager.fetch_one(
        "SELECT status FROM level_progress WHERE player_id = ? AND level_id = ?;",
        [str(current_player.id), level_id]
    )
    return not progress.is_empty() and str(progress.status) in ["unlocked", "completed"]

func get_level_by_number(level_number: int) -> Dictionary:
    return DatabaseManager.fetch_one(
        """SELECT id, level_number, name, difficulty, scene_path
        FROM levels
        WHERE level_number = ? AND is_active = 1;""",
        [level_number]
    )

func record_attempt(
    level_id: String,
    score: int,
    pigeons_used: int,
    targets_hit: int,
    completed: bool,
    duration_seconds: int,
    stars_earned: int = 0
) -> bool:
    if current_player.is_empty():
        push_error("Initialize the player before recording an attempt.")
        return false
    if score < 0 or pigeons_used < 0 or targets_hit < 0 or duration_seconds < 0:
        push_error("Attempt statistics cannot be negative.")
        return false

    var player_id: String = str(current_player.id)
    var progress := DatabaseManager.fetch_one(
        "SELECT status FROM level_progress WHERE player_id = ? AND level_id = ?;",
        [player_id, level_id]
    )
    if progress.is_empty() or str(progress.status) == "locked":
        push_error("This level is locked or has no progress record.")
        return false

    stars_earned = clampi(stars_earned, 0, 3)
    if not DatabaseManager.execute("BEGIN TRANSACTION;"):
        return false

    var attempt_saved := DatabaseManager.execute(
        """INSERT INTO gameplay_attempts
        (player_id, level_id, score, pigeons_used, targets_hit, completed, duration_seconds)
        VALUES (?, ?, ?, ?, ?, ?, ?);""",
        [player_id, level_id, score, pigeons_used, targets_hit, int(completed), duration_seconds]
    )
    if not attempt_saved:
        DatabaseManager.execute("ROLLBACK;")
        return false

    var progress_saved := DatabaseManager.execute(
        """UPDATE level_progress
        SET best_score = MAX(best_score, ?),
            stars_earned = CASE WHEN ? = 1 THEN MAX(stars_earned, ?) ELSE stars_earned END,
            status = CASE WHEN ? = 1 THEN 'completed' ELSE status END,
            completed_at = CASE
                WHEN ? = 1 AND completed_at IS NULL THEN CURRENT_TIMESTAMP
                ELSE completed_at
            END,
            updated_at = CURRENT_TIMESTAMP
        WHERE player_id = ? AND level_id = ?;""",
        [score, int(completed), stars_earned, int(completed), int(completed), player_id, level_id]
    )
    if not progress_saved:
        DatabaseManager.execute("ROLLBACK;")
        return false

    if completed:
        var current_level := DatabaseManager.fetch_one(
            "SELECT level_number FROM levels WHERE id = ?;",
            [level_id]
        )
        if not current_level.is_empty():
            var next_level := DatabaseManager.fetch_one(
                """SELECT id FROM levels
                WHERE level_number = ? AND is_active = 1;""",
                [int(current_level.level_number) + 1]
            )
            if not next_level.is_empty():
                var unlock_saved := DatabaseManager.execute(
                    """UPDATE level_progress
                    SET status = CASE WHEN status = 'locked' THEN 'unlocked' ELSE status END,
                        updated_at = CURRENT_TIMESTAMP
                    WHERE player_id = ? AND level_id = ?;""",
                    [player_id, str(next_level.id)]
                )
                if not unlock_saved:
                    DatabaseManager.execute("ROLLBACK;")
                    return false

    if not DatabaseManager.execute("COMMIT;"):
        DatabaseManager.execute("ROLLBACK;")
        return false
    return true

func get_settings() -> Dictionary:
    if current_player.is_empty():
        return {}
    return DatabaseManager.fetch_one(
        "SELECT * FROM game_settings WHERE player_id = ?;",
        [str(current_player.id)]
    )

func save_settings(music_volume: int, sfx_volume: int, fullscreen: bool) -> bool:
    if current_player.is_empty():
        return false
    return DatabaseManager.execute(
        """UPDATE game_settings
        SET music_volume = ?, sfx_volume = ?, fullscreen = ?,
            updated_at = CURRENT_TIMESTAMP
        WHERE player_id = ?;""",
        [clampi(music_volume, 0, 100), clampi(sfx_volume, 0, 100), int(fullscreen), str(current_player.id)]
    )

func get_recent_attempts(limit: int = 10) -> Array:
    if current_player.is_empty():
        return []
    return DatabaseManager.fetch_all(
        """SELECT a.*, l.level_number, l.name AS level_name
        FROM gameplay_attempts a
        INNER JOIN levels l ON l.id = a.level_id
        WHERE a.player_id = ?
        ORDER BY a.created_at DESC
        LIMIT ?;""",
        [str(current_player.id), maxi(1, limit)]
    )
