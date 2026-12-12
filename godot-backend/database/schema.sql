PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS player_profiles (
    id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
    display_name TEXT NOT NULL DEFAULT 'Player',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS levels (
    id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
    level_number INTEGER NOT NULL UNIQUE CHECK (level_number > 0),
    name TEXT NOT NULL,
    difficulty TEXT NOT NULL CHECK (difficulty IN ('easy', 'medium', 'hard')),
    scene_path TEXT NOT NULL UNIQUE,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS level_progress (
    id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
    player_id TEXT NOT NULL,
    level_id TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'locked'
        CHECK (status IN ('locked', 'unlocked', 'completed')),
    best_score INTEGER NOT NULL DEFAULT 0 CHECK (best_score >= 0),
    stars_earned INTEGER NOT NULL DEFAULT 0 CHECK (stars_earned BETWEEN 0 AND 3),
    completed_at TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (player_id) REFERENCES player_profiles(id) ON DELETE CASCADE,
    FOREIGN KEY (level_id) REFERENCES levels(id) ON DELETE RESTRICT,
    UNIQUE (player_id, level_id)
);

CREATE TABLE IF NOT EXISTS gameplay_attempts (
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
);

CREATE TABLE IF NOT EXISTS game_settings (
    id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))),
    player_id TEXT NOT NULL UNIQUE,
    music_volume INTEGER NOT NULL DEFAULT 100 CHECK (music_volume BETWEEN 0 AND 100),
    sfx_volume INTEGER NOT NULL DEFAULT 100 CHECK (sfx_volume BETWEEN 0 AND 100),
    fullscreen INTEGER NOT NULL DEFAULT 0 CHECK (fullscreen IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (player_id) REFERENCES player_profiles(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_level_progress_player ON level_progress(player_id);
CREATE INDEX IF NOT EXISTS idx_gameplay_attempts_player ON gameplay_attempts(player_id);
CREATE INDEX IF NOT EXISTS idx_gameplay_attempts_level ON gameplay_attempts(level_id);
CREATE INDEX IF NOT EXISTS idx_gameplay_attempts_created ON gameplay_attempts(created_at);
CREATE INDEX IF NOT EXISTS idx_levels_active ON levels(is_active);
