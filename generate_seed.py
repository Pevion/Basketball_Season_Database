"""Generate seed.sql and build basketball.db from the SQL files."""

import random
import sqlite3
import sys
from datetime import date, timedelta
from pathlib import Path


PROJECT = Path(__file__).resolve().parent
SEED_FILE = PROJECT / "seed.sql"
DATABASE_FILE = PROJECT / "basketball.db"
random.seed(42)

TEAMS = [
    (1, "Falcons", "Tehran"),
    (2, "Wolves", "Shiraz"),
    (3, "Lions", "Tabriz"),
    (4, "Titans", "Isfahan"),
]

FIRST_NAMES = [
    "Amir", "Arman", "Reza", "Sam", "Navid",
    "Omid", "Ali", "Kian", "Sina", "Pouya",
]
LAST_NAMES = [
    "Ahmadi", "Karimi", "Hosseini", "Rahimi", "Moradi",
    "Azizi", "Sadeghi", "Nouri", "Jafari", "Ghasemi",
]
POSITIONS = ["PG", "SG", "SF", "PF", "C"]
JERSEY_NUMBERS = [0, 3, 5, 7, 9, 11, 14, 21, 24, 33]


def sql_text(value):
    """Return a safely quoted SQL text literal for generated seed data."""
    return "'" + str(value).replace("'", "''") + "'"


def make_stat(player_id, game_id, roster_number):
    """Create one plausible, internally consistent player stat line."""
    if roster_number <= 5:
        minutes = round(random.uniform(24, 37), 1)
    else:
        minutes = round(random.uniform(8, 24), 1)

    three_attempts = random.randint(1, 7) if roster_number in (1, 2, 3) else random.randint(0, 4)
    three_made = random.randint(0, three_attempts)
    two_attempts = random.randint(2, 10)
    two_made = random.randint(0, two_attempts)
    field_goals_made = three_made + two_made
    field_goals_attempted = three_attempts + two_attempts
    free_throws_attempted = random.randint(0, 6)
    free_throws_made = random.randint(0, free_throws_attempted)
    points = 3 * three_made + 2 * two_made + free_throws_made

    return {
        "player_id": player_id,
        "game_id": game_id,
        "minutes": minutes,
        "points": points,
        "fgm": field_goals_made,
        "fga": field_goals_attempted,
        "tpm": three_made,
        "tpa": three_attempts,
        "ftm": free_throws_made,
        "fta": free_throws_attempted,
        "rebounds": random.randint(1, 14),
        "assists": random.randint(0, 12),
        "steals": random.randint(0, 4),
        "blocks": random.randint(0, 4),
        "turnovers": random.randint(0, 6),
    }


def generate_games_and_stats():
    """Generate 24 games and their player statistics."""
    pairings = [
        ((1, 2), (3, 4)),
        ((1, 3), (2, 4)),
        ((1, 4), (2, 3)),
    ]
    games = []
    all_stats = []
    game_day = date(2026, 1, 5)
    game_id = 1

    for cycle in range(4):
        for round_pairings in pairings:
            for first_team, second_team in round_pairings:
                if cycle % 2 == 0:
                    home_team, away_team = first_team, second_team
                else:
                    home_team, away_team = second_team, first_team

                # The Falcons win their first eight appearances, producing a clear streak.
                if 1 in (home_team, away_team) and game_id <= 16:
                    winner = 1
                else:
                    winner = home_team if (game_id + cycle) % 2 == 0 else away_team

                game_stats = []
                for team_id in (home_team, away_team):
                    team_won = team_id == winner
                    # Eight regulars always play. Player 9 rotates in. Player 10
                    # appears only in wins, so the "never lost" query has results.
                    roster_numbers = list(range(1, 9))
                    if game_id % 2 == 0:
                        roster_numbers.append(9)
                    if team_won:
                        roster_numbers.append(10)

                    for roster_number in roster_numbers:
                        player_id = (team_id - 1) * 10 + roster_number
                        game_stats.append(
                            (team_id, make_stat(player_id, game_id, roster_number))
                        )

                home_total = sum(s["points"] for team, s in game_stats if team == home_team)
                away_total = sum(s["points"] for team, s in game_stats if team == away_team)

                # Add free throws to the winner when needed, ensuring the planned
                # winner and the sum of player points exactly match the game score.
                winning_total = home_total if winner == home_team else away_total
                losing_total = away_total if winner == home_team else home_total
                if winning_total <= losing_total:
                    bonus = losing_total - winning_total + random.randint(3, 10)
                    for team, stat in game_stats:
                        if team == winner:
                            stat["ftm"] += bonus
                            stat["fta"] += bonus
                            stat["points"] += bonus
                            break

                home_total = sum(s["points"] for team, s in game_stats if team == home_team)
                away_total = sum(s["points"] for team, s in game_stats if team == away_team)
                games.append((game_id, game_day.isoformat(), home_team, away_team, home_total, away_total))
                all_stats.extend(stat for _, stat in game_stats)
                game_id += 1
                game_day += timedelta(days=2)

    return games, all_stats


def build_seed_sql():
    statements = [
        "-- Generated by generate_seed.py. Do not edit this file by hand.",
        "BEGIN TRANSACTION;",
    ]

    for team_id, team_name, city in TEAMS:
        statements.append(
            "INSERT INTO teams (team_id, team_name, city) VALUES "
            f"({team_id}, {sql_text(team_name)}, {sql_text(city)});"
        )

    for team_id, _, _ in TEAMS:
        for roster_number in range(1, 11):
            player_id = (team_id - 1) * 10 + roster_number
            first_name = FIRST_NAMES[(roster_number + team_id - 2) % len(FIRST_NAMES)]
            last_name = LAST_NAMES[(roster_number * 2 + team_id - 2) % len(LAST_NAMES)]
            position = POSITIONS[(roster_number - 1) % len(POSITIONS)]
            jersey = JERSEY_NUMBERS[roster_number - 1]
            statements.append(
                "INSERT INTO players "
                "(player_id, team_id, first_name, last_name, position, jersey_number) VALUES "
                f"({player_id}, {team_id}, {sql_text(first_name)}, {sql_text(last_name)}, "
                f"{sql_text(position)}, {jersey});"
            )

    games, stats = generate_games_and_stats()
    for game in games:
        game_id, game_date, home, away, home_score, away_score = game
        statements.append(
            "INSERT INTO games "
            "(game_id, game_date, home_team_id, away_team_id, home_score, away_score) VALUES "
            f"({game_id}, {sql_text(game_date)}, {home}, {away}, {home_score}, {away_score});"
        )

    for stat in stats:
        statements.append(
            "INSERT INTO player_game_stats "
            "(player_id, game_id, minutes_played, points, field_goals_made, "
            "field_goals_attempted, three_pointers_made, three_pointers_attempted, "
            "free_throws_made, free_throws_attempted, rebounds, assists, steals, blocks, turnovers) "
            "VALUES "
            f"({stat['player_id']}, {stat['game_id']}, {stat['minutes']}, {stat['points']}, "
            f"{stat['fgm']}, {stat['fga']}, {stat['tpm']}, {stat['tpa']}, "
            f"{stat['ftm']}, {stat['fta']}, {stat['rebounds']}, {stat['assists']}, "
            f"{stat['steals']}, {stat['blocks']}, {stat['turnovers']});"
        )

    statements.append("COMMIT;")
    return "\n".join(statements) + "\n"


def build_database(seed_sql):
    if DATABASE_FILE.exists():
        DATABASE_FILE.unlink()

    with sqlite3.connect(DATABASE_FILE) as connection:
        connection.execute("PRAGMA foreign_keys = ON")
        connection.executescript((PROJECT / "schema.sql").read_text(encoding="utf-8"))
        connection.executescript(seed_sql)

        problems = connection.execute("PRAGMA foreign_key_check").fetchall()
        if problems:
            raise RuntimeError(f"Foreign-key problems found: {problems}")

        counts = {
            table: connection.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
            for table in ("teams", "players", "games", "player_game_stats")
        }
    return counts


def show_queries():
    """Run queries.sql and print readable results without needing the SQLite CLI."""
    sql = (PROJECT / "queries.sql").read_text(encoding="utf-8")
    statements = []
    current = ""

    for line in sql.splitlines(keepends=True):
        current += line
        if sqlite3.complete_statement(current):
            statements.append(current.strip())
            current = ""

    if current.strip():
        raise RuntimeError("queries.sql ends with an incomplete SQL statement")

    with sqlite3.connect(DATABASE_FILE) as connection:
        for query_number, statement in enumerate(statements, start=1):
            cursor = connection.execute(statement)
            columns = [column[0] for column in cursor.description]
            rows = cursor.fetchall()
            print(f"\nQUERY {query_number}")
            print(" | ".join(columns))
            print("-" * len(" | ".join(columns)))
            for row in rows:
                print(" | ".join(str(value) for value in row))


def main():
    seed_sql = build_seed_sql()
    SEED_FILE.write_text(seed_sql, encoding="utf-8")
    counts = build_database(seed_sql)
    print("Success! Created seed.sql and basketball.db")
    for table, count in counts.items():
        print(f"  {table}: {count} rows")
    if "--show-queries" in sys.argv:
        show_queries()


if __name__ == "__main__":
    main()
