/*
Index proof for this query:
    SELECT * FROM player_game_stats WHERE game_id = 5;

Before creating idx_player_game_stats_game_id:
    2 | 0 | 216 | SCAN player_game_stats

After creating idx_player_game_stats_game_id:
    3 | 0 | 61 | SEARCH player_game_stats USING INDEX idx_player_game_stats_game_id (game_id=?)

The scan checks the whole table. The indexed search goes directly to rows for game 5.
The index itself is created at the bottom of schema.sql.
*/

-- Question 1: Who is the top total scorer on each team?
WITH player_totals AS (
    SELECT p.player_id, p.team_id, p.first_name, p.last_name,
           SUM(s.points) AS total_points
    FROM players AS p
    JOIN player_game_stats AS s ON s.player_id = p.player_id
    GROUP BY p.player_id, p.team_id, p.first_name, p.last_name
),
ranked AS (
    SELECT *, DENSE_RANK() OVER (
        PARTITION BY team_id ORDER BY total_points DESC
    ) AS scoring_rank
    FROM player_totals
)
SELECT t.team_name AS team,
       r.first_name || ' ' || r.last_name AS player,
       r.total_points
FROM ranked AS r
JOIN teams AS t ON t.team_id = r.team_id
WHERE r.scoring_rank = 1
ORDER BY t.team_name;

-- Question 2: Who has the best three-point percentage with at least 25 attempts?
SELECT p.first_name || ' ' || p.last_name AS player,
       t.team_name AS team,
       SUM(s.three_pointers_made) AS made,
       SUM(s.three_pointers_attempted) AS attempted,
       ROUND(100.0 * SUM(s.three_pointers_made) /
             SUM(s.three_pointers_attempted), 1) AS three_point_percentage
FROM players AS p
JOIN teams AS t ON t.team_id = p.team_id
JOIN player_game_stats AS s ON s.player_id = p.player_id
GROUP BY p.player_id, p.first_name, p.last_name, t.team_name
HAVING SUM(s.three_pointers_attempted) >= 25
ORDER BY three_point_percentage DESC, attempted DESC
LIMIT 1;

-- Question 3: Which team has the longest winning streak of the season?
WITH team_games AS (
    SELECT game_id, game_date, home_team_id AS team_id,
           CASE WHEN home_score > away_score THEN 1 ELSE 0 END AS won
    FROM games
    UNION ALL
    SELECT game_id, game_date, away_team_id AS team_id,
           CASE WHEN away_score > home_score THEN 1 ELSE 0 END AS won
    FROM games
),
win_groups AS (
    SELECT *,
           SUM(CASE WHEN won = 0 THEN 1 ELSE 0 END) OVER (
               PARTITION BY team_id ORDER BY game_date, game_id
           ) AS streak_group
    FROM team_games
),
streak_lengths AS (
    SELECT team_id, streak_group, COUNT(*) AS streak_length
    FROM win_groups
    WHERE won = 1
    GROUP BY team_id, streak_group
),
longest_by_team AS (
    SELECT team_id, MAX(streak_length) AS longest_streak
    FROM streak_lengths
    GROUP BY team_id
),
ranked AS (
    SELECT *, DENSE_RANK() OVER (ORDER BY longest_streak DESC) AS streak_rank
    FROM longest_by_team
)
SELECT t.team_name AS team, r.longest_streak
FROM ranked AS r
JOIN teams AS t ON t.team_id = r.team_id
WHERE r.streak_rank = 1;

-- Question 4: Which players have never lost a game in which they appeared?
SELECT p.first_name || ' ' || p.last_name AS player,
       t.team_name AS team,
       COUNT(*) AS games_played
FROM players AS p
JOIN teams AS t ON t.team_id = p.team_id
JOIN player_game_stats AS s ON s.player_id = p.player_id
JOIN games AS g ON g.game_id = s.game_id
GROUP BY p.player_id, p.first_name, p.last_name, p.team_id, t.team_name
HAVING SUM(
    CASE
        WHEN p.team_id = g.home_team_id AND g.home_score < g.away_score THEN 1
        WHEN p.team_id = g.away_team_id AND g.away_score < g.home_score THEN 1
        ELSE 0
    END
) = 0
ORDER BY games_played DESC, player;

-- Question 5: Who leads in points per minute among players averaging over 20 minutes per game?
SELECT p.first_name || ' ' || p.last_name AS player,
       t.team_name AS team,
       ROUND(AVG(s.minutes_played), 1) AS average_minutes,
       ROUND(1.0 * SUM(s.points) / SUM(s.minutes_played), 3) AS points_per_minute
FROM players AS p
JOIN teams AS t ON t.team_id = p.team_id
JOIN player_game_stats AS s ON s.player_id = p.player_id
GROUP BY p.player_id, p.first_name, p.last_name, t.team_name
HAVING AVG(s.minutes_played) > 20
ORDER BY points_per_minute DESC
LIMIT 10;

-- Question 6: What is each team's win-loss record?
WITH team_results AS (
    SELECT home_team_id AS team_id,
           CASE WHEN home_score > away_score THEN 1 ELSE 0 END AS win
    FROM games
    UNION ALL
    SELECT away_team_id AS team_id,
           CASE WHEN away_score > home_score THEN 1 ELSE 0 END AS win
    FROM games
)
SELECT t.team_name AS team,
       SUM(r.win) AS wins,
       COUNT(*) - SUM(r.win) AS losses,
       ROUND(100.0 * SUM(r.win) / COUNT(*), 1) AS win_percentage
FROM teams AS t
JOIN team_results AS r ON r.team_id = t.team_id
GROUP BY t.team_id, t.team_name
ORDER BY wins DESC, team;

-- Question 7: Who averages the most assists per game on each team?
WITH assist_averages AS (
    SELECT p.player_id, p.team_id, p.first_name, p.last_name,
           AVG(s.assists) AS assists_per_game
    FROM players AS p
    JOIN player_game_stats AS s ON s.player_id = p.player_id
    GROUP BY p.player_id, p.team_id, p.first_name, p.last_name
),
ranked AS (
    SELECT *, DENSE_RANK() OVER (
        PARTITION BY team_id ORDER BY assists_per_game DESC
    ) AS assist_rank
    FROM assist_averages
)
SELECT t.team_name AS team,
       r.first_name || ' ' || r.last_name AS player,
       ROUND(r.assists_per_game, 1) AS assists_per_game
FROM ranked AS r
JOIN teams AS t ON t.team_id = r.team_id
WHERE r.assist_rank = 1
ORDER BY team;

-- Question 8: Which players have scored at least 20 points in the most games?
SELECT p.first_name || ' ' || p.last_name AS player,
       t.team_name AS team,
       COUNT(*) AS games_with_20_points
FROM players AS p
JOIN teams AS t ON t.team_id = p.team_id
JOIN player_game_stats AS s ON s.player_id = p.player_id
WHERE s.points >= 20
GROUP BY p.player_id, p.first_name, p.last_name, t.team_name
ORDER BY games_with_20_points DESC, player
LIMIT 10;

-- Question 9: Which team has the best average scoring margin?
WITH team_margins AS (
    SELECT home_team_id AS team_id, home_score - away_score AS margin
    FROM games
    UNION ALL
    SELECT away_team_id AS team_id, away_score - home_score AS margin
    FROM games
)
SELECT t.team_name AS team,
       ROUND(AVG(m.margin), 1) AS average_scoring_margin
FROM teams AS t
JOIN team_margins AS m ON m.team_id = t.team_id
GROUP BY t.team_id, t.team_name
ORDER BY average_scoring_margin DESC;

-- Question 10: Which players recorded the most double-doubles?
WITH double_double_games AS (
    SELECT player_id, game_id,
           (CASE WHEN points >= 10 THEN 1 ELSE 0 END +
            CASE WHEN rebounds >= 10 THEN 1 ELSE 0 END +
            CASE WHEN assists >= 10 THEN 1 ELSE 0 END +
            CASE WHEN steals >= 10 THEN 1 ELSE 0 END +
            CASE WHEN blocks >= 10 THEN 1 ELSE 0 END) AS categories_with_10
    FROM player_game_stats
)
SELECT p.first_name || ' ' || p.last_name AS player,
       t.team_name AS team,
       COUNT(*) AS double_doubles
FROM double_double_games AS d
JOIN players AS p ON p.player_id = d.player_id
JOIN teams AS t ON t.team_id = p.team_id
WHERE d.categories_with_10 >= 2
GROUP BY p.player_id, p.first_name, p.last_name, t.team_name
ORDER BY double_doubles DESC, player
LIMIT 10;
