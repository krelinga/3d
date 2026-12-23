# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A collection of OpenSCAD (`.scad`) source files for 3D-printable parts. Mesh
files (STL/3MF) are treated as build output, not source — they are not
committed.

## Design docs — read the relevant one before building

`docs/design/` holds four docs. They document not just the target state but
the rejected alternatives and the reasoning behind each decision, and several
decisions were revised after being tested. **Re-read the relevant section
rather than re-deriving the design from scratch**, and prefer the doc's
conclusion over what seems obvious — in more than one case the obvious answer
was tried first and failed.

| Doc | Covers | Status |
|---|---|---|
| `initial-design.md` | Repo structure, catalog, versioning, build, CI, releases | **Built and in use** |
| `openscad-image.md` | How the pinned toolchain image is built and reached, locally and in CI | **Built and in use** |
| `previews.md` | Live rotatable preview loop for iterating on a model | **Built and in use** |
| `fonts.md` | Using `text()` safely: what is pinned, and the silent-fallback hazard | **Built and in use** |

They cross-reference rather than duplicate: `initial-design.md` delegates
toolchain-reachability questions to `openscad-image.md`, iteration-preview
questions to `previews.md`, and `text()` questions to `fonts.md`. When
updating one, check whether a claim in another has gone stale.

## Current state

**Built and working:**

- **Toolchain image.** `.devcontainer/Dockerfile` (pinned
  `FROM openscad/openscad:dev.2026-01-12`, plus `python3-trimesh`,
  `python3-yaml`, `imagemagick`), published by `.github/workflows/image.yml`
  to `ghcr.io/krelinga/3d/openscad-build`.
- **`bin/` shim.** `bin/.toolchain-shim` runs a command inside the pinned
  image via `docker run`, dispatched by `argv[0]`; `bin/openscad` is a symlink
  to it. That script is the **only** operative declaration of the image digest
  (`openscad-image.md` quotes it, but only as illustration).
  `devcontainer.json`'s `postCreateCommand` symlinks the shims into
  `/usr/local/bin`, so `openscad` is on `PATH` for every process in the
  container.
- **Catalog and build.** Parts live at
  `parts/<category>/<name>/{entry.yaml,source.scad}` (categories may nest,
  e.g. `parts/mordheim/markers/<name>/`; the leaf directory name is the part
  name), with shared modules in `lib/krelinga/`. The `Makefile`
  generates its per-part rules into `build/parts.mk` via `tools/gen_rules.py`,
  so adding a part means adding a directory and nothing else. Supporting tools:
  `catalog.py` (validate), `render_index.py` (README index block),
  `metrics.py` (3MF → STL + geometry metrics), `drift.py` (built metrics vs.
  the last release), `check_fonts.py` (see below), `build_record.py` and
  `print_md.py` (release assets).
- **`drift.py` omits version-bumped parts on purpose.** It exists to catch a
  *forgotten* version bump. A part whose geometry changed and whose version was
  bumped is therefore not listed in the text report, nor counted as
  "unchanged". That is not a bug to fix; `--json` lists such parts under
  `changed_but_version_bumped`, and `--release-notes PART` (used by
  `release.yml`) describes them.
- **Committed thumbnails.** `thumbnails/<part>/<part>.png`, rendered by
  `make thumbnails`. The rules call `tools/place_thumbnail.sh` rather than
  `mv`: a fresh render replaces the committed PNG only if it differs by more
  than `THUMB_TOLERANCE_PX` (10), because the same mesh rasterizes one pixel
  differently on a different CPU. CI is then just `git diff --quiet --
  thumbnails/`, since noise never reaches the working tree in the first place.
  The number is bounded from both sides by measurement — it was briefly 50,
  which sat above a real 42-pixel change and silently kept a stale thumbnail.
- **Font check.** `tools/check_fonts.py` asks OpenSCAD for the evaluated CSG
  tree and measures each `(text, font)` pair against a deliberately
  unresolvable control name, catching the silent fallback that leaves a
  valid mesh and a zero exit code. Wired into `make check` and `pr.yml`.
- **CI.** `pr.yml` (catalog, fonts, build, thumbnail freshness, index, a
  metrics-diff comment, mesh artifacts), `main.yml` (check, build, then
  file/update drift issues against each part's most recent release), and
  `release.yml` (per-part tag and release), alongside `image.yml`.
- **Pre-commit hook.** `.githooks/pre-commit` runs `make check` — see Commands
  for what that does and does not cover.
- **Preview server.** `viewer/server.mjs` + `viewer/index.html` — watches
  `parts/` and `lib/`, runs `make`, and pushes a reload over SSE to a three.js
  viewer that preserves the camera across re-renders.

**Nothing from the design docs is outstanding** — all four now have an
implementation. `mordheim-marker-stood` is the first part to draw text
(`Liberation Sans:style=Bold`), so `check_fonts.py` is now exercised rather
than only wired.

Before assuming any command, file, or convention from a design doc exists,
check the tree.

## Commands

```sh
make pr    # validate, build, regenerate thumbnails + README index; run before pushing
```

Individual targets exist (`make check`, `make test`, `make index`, `make thumbnails`) but
`make pr` runs them in CI's order and regenerates rather than only checking.

A committed `pre-commit` hook (`.githooks/pre-commit`, enabled via
`core.hooksPath` in `postCreateCommand`) runs `make check` on every commit:
catalog validation, README-index freshness, font resolution and the tools'
unit tests, about a second. It does not build or check thumbnails. It validates the *working
tree*, not the staged content, so a partially staged tree can produce a false
pass or fail — it is a fast first filter, not the authority. Bypass with
`git commit --no-verify`.

Run OpenSCAD directly through the shim, which executes it inside the pinned
image:

```sh
openscad --backend=manifold --hardwarnings -o out.3mf parts/bases/minibase-one-inch/source.scad
```

Bare `openscad` works because of the `/usr/local/bin` symlink; `./bin/openscad`
is equivalent and works regardless of `PATH`.

Live preview while editing (then open the forwarded port 5173):

```sh
node viewer/server.mjs minibase-one-inch      # --format stl|3mf, --port N
```

`make test` runs the tools' unit tests (`tools/test_*.py`, stdlib `unittest`);
only `drift.py` has any so far. Prefer putting logic in a tested tool over
`jq`/`sed` in a workflow. There is no linter. CI is the four workflows above;
the parts themselves are checked by the geometry assertions in
`tools/metrics.py`.

### Gotchas that have already bitten

- **Absolute paths outside the workspace don't resolve.** The shim bind-mounts
  `$PWD` at `/work`, so arguments must be repo-relative.
- **OpenSCAD infers export format from the file suffix** and hard-errors on an
  unknown one (`-o foo.stl.tmp` → *"Invalid suffix tmp"*). Temp files need a
  format-valid suffix, or an explicit `--export-format`.
- **OpenSCAD streams its output** — a render produces many incremental writes,
  so anything reading the output concurrently should read a path that was
  atomically renamed into place.
- **`imagemagick` / `bin/magick` are load-bearing again.** They were briefly
  not: thumbnails were compared byte-for-byte, and dropping imagemagick was a
  candidate for the next pin bump. Then a thumbnail turned out to differ
  between the devcontainer and the GitHub runner by exactly one pixel — a
  depth tie at a silhouette corner, broken differently by different CPUs — so
  `tools/place_thumbnail.sh` now measures pixels on every build. Do not remove
  imagemagick from the image. `initial-design.md`, "Why not a pixel tolerance",
  has the measurements.
- **OpenSCAD's exit code is not a sufficient gate.** An *empty* top-level
  object exits 1 (so the build stops there), but a *non-manifold* result exits
  0 with a file written, and `--hardwarnings` does not change that — measured,
  not assumed. `tools/metrics.py`'s assertions are the only thing catching
  non-manifold output, which makes them load-bearing rather than belt-and-braces.

## Adding a new part — the end-to-end workflow

Follow these steps in order when asked to add a part. Each step names the
command to run. The lessons behind the steps come from earlier parts.

1. **Clarify the requirements if needed.** Ask before building when the request
   leaves out a dimension, a fit, or which features to keep. If a reference
   mesh is attached, measure it rather than eyeballing it. Copy it under
   `build/` first: that directory is git-ignored and inside the shim's mount.
   Bare `python3` is the toolchain shim (it resolves to `bin/python3`), and
   trimesh in the image gives you the bbox, the Z levels and per-level areas.
   For pictures, render a `projection(cut=true)` slice with `openscad`.
   Report what you measured before you build. Don't ask about things the
   repo already decides: units are mm, tessellation comes from
   `krelinga/defaults.scad`, and fonts follow `docs/design/fonts.md`.

2. **Branch from up-to-date `main`.** Run `git fetch origin` and then
   `git switch -c drydock/<type>/<part-name> origin/main`, where `<type>`
   is something like `feat` or `fix`. **Branch names must start with
   `drydock`** when the branch is created and pushed from the drydock
   system. Don't build on whatever branch happens to be checked out: it may
   be unrelated work or already merged.

3. **Create the part.**
   - **Path.** Use `parts/<category>[/<subcategory>...]/<part-name>/`. The
     **leaf directory name is the part name**, and part names are unique
     across the whole repo. If the user gives a path and a part name that
     disagree, use the part name for the leaf directory and say so.
   - **`entry.yaml`.** Start with `version: "1.0"`, `status: active`, a
     `description` (it lands in the README index), a `camera`, and a
     `print:` block. Copy the shape from an existing part.
   - **`source.scad`.** Start with `include <krelinga/defaults.scad>` (and
     `units.scad` if you use `inch`). Put tunables in Customizer
     `/* [Section] */` groups. Comment the *why*: where a dimension came
     from, and why a font was chosen.
   - **Text.** Name the font explicitly and pick only from the families in
     `fonts.md`. To match a reference, compare candidates by rendered
     extents rather than by name.
   - **Camera.** Check the thumbnail by looking at it. If the part has text,
     turn the camera so the text reads the right way up.

4. **Run `make pr` and inspect the result.** It must end with "Ready to
   push". Read the part's `out/<name>/*.metrics.json` (bbox and watertight)
   and look at the thumbnail. Then commit together: the part directory, its
   `thumbnails/<name>/` PNG, the regenerated `README.md`, and any
   `CLAUDE.md` / design-doc claims the part makes stale (part counts,
   "no part uses X yet").

5. **Push and open the PR.** Run `git push -u origin <branch>` and then
   `gh pr create --base main`. In the body, list the dimensions, the
   features, and any choices the user didn't specify (font, depth, path
   adjustments).

6. **Watch CI and fix what fails.** Run `gh pr checks <N> --watch`. If a
   check fails, read the log (`gh run view <run> --log-failed`), fix the
   cause locally, rerun `make pr`, push a new commit, and watch again.
   Never bypass a gate. In particular, don't loosen `THUMB_TOLERANCE_PX`
   to get past a thumbnail failure. If the thumbnail check fails, the
   `regenerated-thumbnails` artifact holds CI's PNGs. When CI passes, read
   the PR's metrics comment: for a new part it should say "unreleased, no
   baseline: <name>" and report every other part unchanged. An existing part
   whose geometry changed with a version bump is deliberately not listed (see
   `drift.py` under "Current state"), so the comment can still end with "No
   unexpected geometry change since the last release."

7. **Request review once CI is green.** Run
   `gh pr edit <N> --add-reviewer krelinga`. Don't request review before the
   checks pass, and don't merge the PR yourself.

8. **Keep watching the PR until it is merged or closed.** Don't stop and
   wait to be reminded. Run a polling loop in the background (Bash with
   `run_in_background`, so you are re-invoked when it exits). Have it exit
   when the PR's state stops being `OPEN` or a new review from `krelinga`
   arrives. Count only `krelinga`'s reviews. Your own replies to review
   comments are also recorded as reviews, so counting every review would
   make the loop stop on your own reply:

   ```sh
   q='[.reviews[] | select(.author.login == "krelinga")] | length'
   n=$(gh pr view <N> --json reviews --jq "$q")
   until s=$(gh pr view <N> --json state,reviews \
               --jq "\"\\(.state) \\($q)\""); [ "$s" != "OPEN $n" ]; do
     sleep 60
   done; echo "$s"
   ```

   - **New review:** read the review and its inline comments
     (`gh api repos/krelinga/3d/pulls/<N>/comments`). Address each comment,
     rerun `make pr`, push, and go back to step 6. Then reply to each
     comment saying what changed, re-request review from `krelinga`, and
     restart the loop.
   - **Merged:** go on to step 9.
   - **Closed without merging:** stop and tell the user.

9. **Release the part once the PR is merged.** `release.yml` builds from
   `main`, so release only after `gh pr view <N> --json state` reports
   `MERGED`. Skip this step if the PR changes no part. Start it with
   `gh workflow run release.yml -f part=<part-name>`, find the run with `gh run list --workflow release.yml --limit 1`, and
   watch it with `gh run watch <run-id> --exit-status`. The workflow creates
   the `<part-name>/v<version>` tag itself (never tag by hand). It refuses a
   version that has already been released. It then pushes a README-index
   commit to `main`. Check the result with `gh release view <part-name>/v<version>`.

10. **Clean up.** Run `git switch main && git pull --ff-only`, which also
    picks up the release's index commit. Then delete the local branch with
    `git branch -d <branch>`.

## Environment

Ubuntu Noble devcontainer with Node LTS (which the preview server needs) and
Docker-in-Docker.
OpenSCAD is **not** installed natively — it is reached only through the shim,
which runs the pinned image via docker-in-docker.

The devcontainer deliberately has **no OpenSCAD-related VS Code extension**.
`Antyos.openscad` was removed: its preview launches a native GUI needing an X
display the container doesn't have, and its export passes absolute paths the
shim can't resolve. `previews.md` records four 3D-viewer extensions that were
evaluated and why none worked; don't re-add one without reading that.

## Key design principles

These matter for any work extending this repo, not just literal implementation
of the design docs:

- **Directory listing as catalog.** Avoid declaring a part's identity in more
  than one place (e.g. don't add a central manifest duplicating directory
  names).
- **Measure geometry, don't hash it.** OpenSCAD output is not byte-reproducible
  run-to-run (upstream #4931) or across lib3mf versions (#5800). Compare build
  output with tolerances on bbox/volume/area, never checksums.
- **Pin the toolchain by digest, declared once.** Not by version string —
  there's no current OpenSCAD stable release with the needed features.
- **Verify before designing on top.** Several decisions here were reversed by
  actually testing them; the docs record both the failure and the correction.
