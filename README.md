# Upload621

Upload621 is a cross-platform desktop Flutter application (Windows, macOS, and Linux) for preparing and submitting image and video uploads to **e621** via the `/uploads.json` API.

---

## How the App Works

### 1. Authentication & Local Storage (`~/.upload621`)
On launch, Upload621 checks your home directory for a `.upload621` JSON file:
- If no saved credentials are found, the app presents the **Sign in with e621 API Key** screen with direct links to `e621.net` and `e621.net/api_keys` so you can generate an API key and enter it alongside your username.
- Credentials are stored locally in `~/.upload621` and never bundled in the repository.
- API requests authenticate using HTTP Basic Auth (`username:api_key`) with the `User-Agent` header set to `Upload621 by radio_falcon`.
- Any HTTP or upload errors are appended to the `error_logs` array inside `~/.upload621` for debugging without removing your saved credentials.

---

### 2. Five-Step Upload Workflow

The main interface guides you through a five-step wizard while keeping a live preview of your media visible alongside the forms on Steps 2–5.

#### Step 1 — Select Media
- **Local files:** Pick a file using the native desktop file picker.
  - **Supported formats & size limits:**
    - `PNG`, `JPEG`, `WebP`: up to **100 MiB**
    - `GIF`, `APNG` (must use the `.png` extension): up to **20 MiB**
    - `WebM` (VP8 / VP9 / AV1; Opus / Vorbis): up to **100 MiB**
    - `MP4` (AV1 / H.264; AAC / MP3 / Opus for AV1): up to **100 MiB**
    - `.apng` and `.mkv` files are rejected with guidance.
  - **Video previews:** For `.mp4` and `.webm` files, the first frame is extracted locally using `video_player` + `fvp` (`libmdk`) and shown as the preview across all steps.
- **Remote URLs:** Paste a direct media URL.
  - URLs are validated against e621's whitelisted domain/path rules (a reference table of whitelisted domains and URL stubs is included on the screen).
  - Non-whitelisted CDN/page URLs (such as `cdn.bsky.app`, Discord, Dropbox, Imgur, Reddit, and Weibo links) are automatically detected and can be converted to their whitelisted equivalents with one click.

#### Step 2 — Post Details
- **Rating:** Choose **Safe** (`s`), **Questionable** (`q`), or **Explicit** (`e`).
- **Source URLs:** Add up to 10 source URLs using single-line entries (press **Space** or **Enter** to commit a URL and start the next line), or tick **No available source** if the work has never been posted elsewhere.
- **Artists / Contributors:** Add artist tags (live API tag search filtered to the `artist` category).
- **Parent Post ID (optional)** and **Description (optional, multiline)**.

#### Step 3 — Characters & Species
- **Character Sexes:** Toggle applicable sexes (`Male`, `Female`, `Andromorph`, `Gynomorph`, `Hermaphrodite`, `Male-Herm`, `Ambiguous`). Selecting sexes dynamically generates **Combinations** options (e.g. `Male/Female`, `Male/Male`) in a separate section.
- **Character Count:** Select `Solo`, `Duo`, `Trio`, `Group`, or `Zero Pictured`.
- **Character Names:** Typeable single-line tag input with live API search filtered to `character` tags.
- **Body Types:** Select `Anthro`, `Feral`, `Humanoid`, `Human`, or `Taur`.
- **Species:** Typeable single-line tag input with live API search filtered to `species` tags.

#### Step 4 — General & Contentious Tags
- **General Tags:** Typeable single-line tag input with live API search across general tags, plus a floating **Tag Progress Bar** at the bottom:
  - Minimum **10 tags** required to proceed (counts artist, character/sex/combination/count, body type/species, and general tags).
  - Colour and emoji feedback: **Red** (`< 15`), **Amber** (`15–24`), **Green** (`25+`).
- **Contentious Content:** Dedicated section for extreme/objectionable tags (excluded from the 10-tag minimum counter, with the progress bar hidden here).

#### Step 5 — Review & Upload
- Displays a full summary of the post (thumbnail preview, rating, sources, artist/character/species/general/contentious tags, parent ID, and description).
- Submits a `POST /uploads.json` multipart/form request with `upload[as_pending] = true` (all posts are uploaded as pending).
- Handles HTTP `200 OK` (showing a link to the created post and a celebratory confetti burst) as well as HTTP `412` duplicate responses (linking to the existing post).

---

### 3. Tag Input & Live API Search Behaviour
All tag boxes share the same keyboard-friendly behaviour:
- **Space** or **Enter** commits the current entry and keeps the cursor in the input field ready for the next tag.
- Clicking any existing tag lets you **edit it inline**.
- Typing `2+` characters queries `GET /tags.json` (debounced) filtered by the relevant tag category and displays matching tags with their category and post count.
- **Up / Down arrows** highlight suggestions and scroll the suggestions box; pressing **Space** or **Enter** on a highlighted suggestion inserts it and keeps the cursor ready for the next tag.

---

## Development & Testing

```bash
# Static analysis (runs inside sandbox)
flutter analyze

# Unit and widget tests (on Windows, run outside sandbox due to loopback test WebSocket)
flutter test

# Run locally on desktop
flutter run -d windows   # or macos / linux
```

---

## Automated Releases (GitHub Actions)

Pushing a new Git tag triggers [`.github/workflows/release.yml`](.github/workflows/release.yml), which builds release bundles across all 6 desktop targets:
- **Windows:** `x64` (`windows-latest`) and `arm64` (`windows-11-arm`) → `.zip`
- **macOS:** `x64` (`macos-15-intel`) and `arm64` (`macos-latest`) → `.zip`
- **Linux:** `x64` (`ubuntu-latest`) and `arm64` (`ubuntu-24.04-arm`) → `.tar.gz`

All six archives are uploaded as workflow artifacts and attached to the GitHub Release for that tag.
