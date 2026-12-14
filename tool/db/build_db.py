"""Builds the bundled question database, assets/db/curio.db, from seed.json.

Usage (from the project root):
    python tool/db/build_db.py

Edit tool/db/seed.json to add or change categories, topics or questions,
run this script, and commit both files. The app copies the database into
its storage on first launch and re-copies it whenever the bundled file's
content changes: this script stamps a hash of the seed into the
database's user_version, and the app compares that number on startup.
"""
import json
import sqlite3
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SEED = ROOT / "tool" / "db" / "seed.json"
OUT = ROOT / "assets" / "db" / "curio.db"
IMAGES = ROOT / "assets" / "questions"

DIFFICULTIES = ("easy", "medium", "hard")

SCHEMA = """
CREATE TABLE categories (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  accent      TEXT NOT NULL,   -- featured card + chip dot, #RRGGBB
  tint        TEXT NOT NULL,   -- regular card background, #RRGGBB
  deep        TEXT NOT NULL,   -- small text on the tint, #RRGGBB
  sort_order  INTEGER NOT NULL DEFAULT 0
);

-- A topic with no questions yet shows on Home as "Soon".
CREATE TABLE topics (
  id           TEXT PRIMARY KEY,
  category_id  TEXT NOT NULL REFERENCES categories(id),
  name         TEXT NOT NULL,
  sort_order   INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE questions (
  id             INTEGER PRIMARY KEY,
  topic_id       TEXT NOT NULL REFERENCES topics(id),
  difficulty     TEXT NOT NULL CHECK (difficulty IN ('easy', 'medium', 'hard')),
  prompt         TEXT NOT NULL,
  options        TEXT NOT NULL,  -- JSON array of strings
  correct_index  INTEGER NOT NULL,
  explanation    TEXT NOT NULL,
  image          TEXT            -- optional file name under assets/questions/
);

CREATE INDEX idx_topics_category ON topics(category_id, sort_order);
CREATE INDEX idx_questions_topic_difficulty ON questions(topic_id, difficulty);
"""


def is_hex_color(value):
    return isinstance(value, str) and len(value) == 7 and value[0] == "#" and all(
        ch in "0123456789abcdefABCDEF" for ch in value[1:])


def validate(seed):
    errors = []
    category_ids = {c["id"] for c in seed["categories"]}
    for c in seed["categories"]:
        for key in ("accent", "tint", "deep"):
            if not is_hex_color(c.get(key)):
                errors.append(f"category {c['id']!r}: {key} must be #RRGGBB")
    topic_ids = set()
    for t in seed["topics"]:
        if t["id"] in topic_ids:
            errors.append(f"duplicate topic id {t['id']!r}")
        topic_ids.add(t["id"])
        if t["category_id"] not in category_ids:
            errors.append(f"topic {t['id']!r}: unknown category {t['category_id']!r}")
    for i, q in enumerate(seed["questions"]):
        where = f"question #{i + 1} ({q.get('prompt', '')[:40]!r})"
        if q["topic_id"] not in topic_ids:
            errors.append(f"{where}: unknown topic {q['topic_id']!r}")
        if q["difficulty"] not in DIFFICULTIES:
            errors.append(f"{where}: difficulty must be one of {DIFFICULTIES}")
        if len(q["options"]) < 2:
            errors.append(f"{where}: needs at least 2 options")
        if not 0 <= q["correct_index"] < len(q["options"]):
            errors.append(f"{where}: correct_index out of range")
        if q.get("image") and not (IMAGES / q["image"]).is_file():
            errors.append(f"{where}: image {q['image']!r} not found in assets/questions/")
    return errors


def main():
    raw = SEED.read_bytes()
    seed = json.loads(raw)

    errors = validate(seed)
    if errors:
        print("seed.json has problems:", *errors, sep="\n  ", file=sys.stderr)
        sys.exit(1)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.unlink(missing_ok=True)

    con = sqlite3.connect(OUT)
    con.executescript(SCHEMA)
    con.executemany(
        "INSERT INTO categories (id, name, accent, tint, deep, sort_order) "
        "VALUES (:id, :name, :accent, :tint, :deep, :sort_order)",
        seed["categories"],
    )
    con.executemany(
        "INSERT INTO topics (id, category_id, name, sort_order) "
        "VALUES (:id, :category_id, :name, :sort_order)",
        seed["topics"],
    )
    con.executemany(
        "INSERT INTO questions (topic_id, difficulty, prompt, options, correct_index, explanation, image) "
        "VALUES (?, ?, ?, ?, ?, ?, ?)",
        [
            (q["topic_id"], q["difficulty"], q["prompt"],
             json.dumps(q["options"], ensure_ascii=False), q["correct_index"], q["explanation"],
             q.get("image"))
            for q in seed["questions"]
        ],
    )
    # Hash of the content and the schema, so a change to either makes the app
    # re-copy the database. Kept positive to fit SQLite's signed 32-bit
    # user_version.
    version = zlib.crc32(raw + SCHEMA.encode("utf-8")) & 0x7FFFFFFF
    con.execute(f"PRAGMA user_version = {version}")
    con.commit()
    con.execute("VACUUM")
    con.close()

    print(f"Wrote {OUT.relative_to(ROOT)}: {len(seed['categories'])} categories, "
          f"{len(seed['topics'])} topics, {len(seed['questions'])} questions "
          f"(version {version}, {OUT.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
