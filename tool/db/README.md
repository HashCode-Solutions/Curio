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
