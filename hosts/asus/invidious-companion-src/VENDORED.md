Vendored from https://github.com/iv-org/invidious-companion at pull request #417
head commit 2c5172d ("Keep visionOS playback working without a PO token"),
licensed AGPL-3.0 (see LICENSE).

Local changes:
- Dockerfile: drop the BuildKit `.git` bind mount used only by `deno task compile`.
- deno.jsonc: hardcode the version date/commit (`2026.12.16` / `2c5172d`) in the
  compile task instead of reading them from git.

Used by hosts/asus/invidious.nix, which builds the image locally and runs the
companion with `JOBS_YOUTUBE_SESSION_PO_TOKEN_ENABLED=false` until upstream
merges a fix and a fixed image is published.
