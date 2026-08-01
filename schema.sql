PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS player_game_stats;
DROP TABLE IF EXISTS games;
DROP TABLE IF EXISTS players;
DROP TABLE IF EXISTS teams;

CREATE TABLE teams (
    team_id INTEGER PRIMARY KEY,
    team_name TEXT NOT NULL UNIQUE,
    city TEXT NOT NULL
);

CREATE TABLE players (
    player_id INTEGER PRIMARY KEY,
    team_id INTEGER NOT NULL,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    position TEXT NOT NULL CHECK (position IN ('PG', 'SG', 'SF', 'PF', 'C')),
    jersey_number INTEGER NOT NULL CHECK (jersey_number BETWEEN 0 AND 99),
    FOREIGN KEY (team_id) REFERENCES teams(team_id),
    UNIQUE (team_id, jersey_number)
);

CREATE TABLE games (
    game_id INTEGER PRIMARY KEY,
    game_date TEXT NOT NULL,
    home_team_id INTEGER NOT NULL,
    away_team_id INTEGER NOT NULL,
    home_score INTEGER NOT NULL CHECK (home_score >= 0),
    away_score INTEGER NOT NULL CHECK (away_score >= 0),
    FOREIGN KEY (home_team_id) REFERENCES teams(team_id),
    FOREIGN KEY (away_team_id) REFERENCES teams(team_id),
    CHECK (home_team_id <> away_team_id),
    CHECK (home_score <> away_score)
);

CREATE TABLE player_game_stats (
    player_id INTEGER NOT NULL,
    game_id INTEGER NOT NULL,
    minutes_played REAL NOT NULL CHECK (minutes_played > 0 AND minutes_played <= 60),
    points INTEGER NOT NULL CHECK (points >= 0),
    field_goals_made INTEGER NOT NULL CHECK (field_goals_made >= 0),
    field_goals_attempted INTEGER NOT NULL CHECK (field_goals_attempted >= field_goals_made),
    three_pointers_made INTEGER NOT NULL CHECK (
        three_pointers_made >= 0 AND three_pointers_made <= field_goals_made
    ),
    three_pointers_attempted INTEGER NOT NULL CHECK (
        three_pointers_attempted >= three_pointers_made
        AND three_pointers_attempted <= field_goals_attempted
    ),
    free_throws_made INTEGER NOT NULL CHECK (free_throws_made >= 0),
    free_throws_attempted INTEGER NOT NULL CHECK (free_throws_attempted >= free_throws_made),
    rebounds INTEGER NOT NULL CHECK (rebounds >= 0),
    assists INTEGER NOT NULL CHECK (assists >= 0),
    steals INTEGER NOT NULL CHECK (steals >= 0),
    blocks INTEGER NOT NULL CHECK (blocks >= 0),
    turnovers INTEGER NOT NULL CHECK (turnovers >= 0),
    PRIMARY KEY (player_id, game_id),
    FOREIGN KEY (player_id) REFERENCES players(player_id),
    FOREIGN KEY (game_id) REFERENCES games(game_id)
);

-- This index speeds up looking up every player's statistics for one game.
CREATE INDEX idx_player_game_stats_game_id
    ON player_game_stats(game_id);
