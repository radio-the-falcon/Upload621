# Upload621

Upload621 is a cross-platform desktop Flutter application (Windows, macOS, and Linux) for preparing and submitting image and video uploads to **e621**.

![Upload621 main screen — Step 1: Select Media](media/main.png)

---

## Getting started

Go to the [releases](https://github.com/radio-the-falcon/Upload621/releases) page and download the version for your computer. 

Releases are available for Windows x64 (most of you), Windows on ARM (freaks like me), MacOS universal, Linux x64 and Linux on ARM.

Extract the files from the zip, and then:

- **On Windows**: Simply click the .exe file in the extracted folder to start the app (*installation not required*). Or you can copy the folder somewhere and make a shortcut to it like a real big-boy app.

- **On MacOS**: You may need to right click the app and choose open because it is unsigned. On newer versions of MacOS, you may also need to go into settings to allow unsigned apps to run (System Settings → Privacy & Security, scroll down to the Security section, and click Open Anyway next to the message about `Upload621.app`.)

- **On Linux**: If you're a furry and use Linux, you don't need me to tell you how (becuase I don't know lol).

---

## How the App Works

### 1. Authentication & Local Storage (`~/.upload621`)
On launch, Upload621 checks your home directory for a `.upload621` JSON file:
- If no saved credentials are found, the app presents the **Sign in with e621 API Key** screen with direct links to `e621.net` and `e621.net/api_keys` so you can generate an API key and enter it alongside your username.
- Credentials are stored locally in `~/.upload621`.
- API requests authenticate using HTTP Basic Auth (`username:api_key`) with the `User-Agent` header set to `Upload621 by radio_falcon`.
- The top bar displays your signed-in username alongside quick actions to **view error logs** (stored in the `error_logs` array inside `~/.upload621`) or **sign out / change API key**.

---

### 2. Five-Step Upload Wizard

Upload621 guides you through a five-step workflow. From Step 2 onwards, a persistent side panel keeps a live preview of your selected image or video visible alongside the form, and a **Save as draft** button in the top bar lets you pause and resume work later.

#### Step 1 — Select Media
Choose a local file or paste a direct media URL:
- **Local files:** Drag and drop a file onto the drop zone or click **Select File from Device** to use the native desktop file picker.
  - **Supported formats & size limits** (expandable in-app reference):
    - `PNG`, `JPEG`, `WebP`: up to **100 MiB**
    - `GIF`, `APNG` (must use the `.png` extension): up to **20 MiB**
    - `WebM` (VP8 / VP9 / AV1; Opus / Vorbis): up to **100 MiB**
    - `MP4` (AV1 / H.264; AAC / MP3 / Opus for AV1): up to **100 MiB**
    - `.apng` and `.mkv` files are rejected with guidance.
  - **Video previews:** For `.mp4` and `.webm` files, the first frame is extracted locally using `video_player` + `fvp` (`libmdk`) and shown as the preview across all steps.
- **Remote URLs:** Paste a direct media URL into the **Direct Media URL** field.
  - URLs are validated against e621's whitelisted domain/path rules (66 allowed rules, viewable in the expandable **Whitelisted URL Sources** section).
  - Non-whitelisted CDN or page URLs (such as `cdn.bsky.app`, Discord, Dropbox, Imgur, Reddit, and Weibo links) are automatically detected and can be converted to their whitelisted equivalents with one click.

#### Saving & Resuming Drafts
- On Steps 2–5, clicking **Save as draft** in the top bar saves your progress (media path or URL, rating, sources, tags, description, and parent ID) as a JSON file in `~/.upload621/drafts/` and returns you to Step 1.
- On Step 1, clicking **Resume draft post** opens the **Saved Drafts** dialog, where you can inspect saved drafts (filename/URL, rating, tag count, source status, and timestamp), reload one into the wizard, or delete drafts you no longer need.

![Saved Drafts dialog](media/drafts.png)

#### Step 2 — Post Info
- **Rating:** Choose **Safe**, **Questionable**, or **Explicit**.
- **Source URLs:** Add up to 10 source URLs using single-line entries (press **Space** or **Enter** to commit a URL and start the next line), or tick **No available source** if the work has never been posted elsewhere.
- **Artists / Contributors:** Add artist tags with live API tag search filtered to the `artist` category.
- **Parent Post ID (optional)** and **Description (optional, multiline)**.

#### Step 3 — Characters & Species
- **Character Sexes:** Toggle applicable visible sexes (`Male`, `Female`, `Andromorph`, `Gynomorph`, `Hermaphrodite`, `Male-Herm`, `Ambiguous`). Selecting sexes dynamically generates **Combinations** options (e.g. `Male/Male`, `Male/Female`) beneath them.
- **Character Count:** Select `Solo`, `Duo`, `Trio`, `Group`, or `Zero Pictured`.
- **Character Names:** Typeable single-line tag input with live API search filtered to `character` tags.
- **Body Types & Species:** Select a body type (`Anthro`, `Feral`, `Humanoid`, `Human`, or `Taur`) and enter species using live API search filtered to `species` tags.

![Step 3 — Characters & Species with live species search and side-by-side preview](media/details.png)

#### Step 4 — Tags
- **General Tags:** Typeable single-line tag input with live API search across general tags, paired with a compact **Post Details** summary card beneath the media preview.
- **Tag Progress Bar:** A floating progress bar at the bottom tracks your tag count towards the **10-tag minimum** required to proceed (counting artist, character/sex/combination/count, body type/species, and general tags, and showing how many were carried over from earlier steps):
  - **Red** (`< 15` tags), **Amber** (`15–24` tags), **Green** (`25+` tags).
- **Contentious Content:** Dedicated section for extreme or objectionable tags (excluded from the 10-tag minimum counter).

![Step 4 — Tags with live general tag autocomplete and tag progress bar](media/tagging.png)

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

## Running Locally

### Prerequisites
- **Flutter & Dart SDK:** Install the [Flutter SDK](https://docs.flutter.dev/get-started/install) (which bundles Dart; this project requires Dart `^3.14.4`).
- **Platform build tools:**
  - **Windows:** Visual Studio with the *Desktop development with C++* workload.
  - **macOS:** Xcode and CocoaPods.
  - **Linux (Debian/Ubuntu):**
    ```bash
    sudo apt-get update
    sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libgl1-mesa-dev
    ```
- Verify your environment is ready with:
  ```bash
  flutter doctor
  ```

### Clone, Install Dependencies & Run
```bash
# 1. Clone the repository
git clone https://github.com/radio-the-falcon/Upload621.git
cd Upload621

# 2. Download the required Dart/Flutter packages
flutter pub get

# 3. Launch the app on desktop
flutter run -d windows   # or macos / linux
```

### Static Analysis & Tests
```bash
# Static analysis
flutter analyze

# Unit and widget tests
flutter test
```

---

## Automated Releases (GitHub Actions)

Pushing a new Git tag triggers [`.github/workflows/release.yml`](.github/workflows/release.yml), which builds release bundles across all 5 desktop targets:
- **Windows:** `x64` (`windows-latest`) and `arm64` (`windows-11-arm`) → `.zip`
- **macOS:** Universal (`macos-latest`) → `Upload621-macos-universal.zip`
- **Linux:** `x64` (`ubuntu-latest`) and `arm64` (`ubuntu-24.04-arm`) → `.tar.gz`

All five archives are uploaded as workflow artifacts and attached to the GitHub Release for that tag.
