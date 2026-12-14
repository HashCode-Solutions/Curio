# Question database

`seed.json` holds every category, topic and question. `build_db.py` turns it
into `assets/db/curio.db`, which ships inside the app.

To add or change questions, edit `seed.json`, then run from the project root:

```
python tool/db/build_db.py
```

Commit both `seed.json` and `assets/db/curio.db`. The app replaces its copy
of the database on the next launch whenever the content has changed.

A topic with no questions shows as "Soon" on the Home screen. Once it has
questions, it can be played.

## Question images (optional)

A question can show a picture above its text. To add one:

1. Put the image in `assets/questions/` (for example `linux-penguin.webp`;
   WebP or JPEG around 800×450 keeps the app small).
2. The first time, add `- assets/questions/` under `assets:` in `pubspec.yaml`.
3. Add `"image": "linux-penguin.webp"` to that question in `seed.json` and
   rebuild. The script stops if the file isn't there.

Questions without an image show their category's illustration instead.
