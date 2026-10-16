# Popcornd

Track the movies and TV shows you've watched — episode by episode, season by
season. Modeled on TVTime. See `CLAUDE.md` for full project context and
architecture notes.

## Setup

### 1. Generate the Android platform folder (one-time, only if missing)

This project ships without an `android/` folder (it contains generated/binary
files that shouldn't be hand-written). If `android/` doesn't already exist here,
generate it once with your local Flutter SDK:

```
flutter create --platforms android --org com.mattis.popcornd .
```

Running this in a folder that already has `pubspec.yaml` and `lib/` will **not**
overwrite them — it only fills in the missing platform folder.

### 2. Get a TMDb API key

1. Create a free account at https://www.themoviedb.org
2. Go to Settings → API → request a key (choose "Developer", personal/non-commercial use)
3. Copy your **API Key (v3 auth)**

### 3. Install dependencies

```
flutter pub get
```

### 4. Run the app

The TMDb key is passed in at build/run time via `--dart-define`, so it's never
committed to source:

```
flutter run --dart-define=TMDB_API_KEY=your_tmdb_key_here
```

If you use an IDE run configuration instead of the CLI, add
`TMDB_API_KEY=your_tmdb_key_here` under "Additional run args" as
`--dart-define=TMDB_API_KEY=...`.

Without a key set, the app will still launch but API calls (e.g. search) will
fail — the search screen surfaces this as an error state.
