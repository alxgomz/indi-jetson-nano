# AGENTS.md

Build automation repo producing Debian packages of INDI, INDI 3rd-party drivers,
PHD2 and libXISF for NVIDIA Jetson Nano (Ubuntu 18.04 bionic / arm64). This repo
contains **no application code** of its own — the sources are git submodules and
the logic lives in `entrypoint.sh`, the `Dockerfile`, and CI workflows.

## Submodules

`indi`, `indi-3rdparty`, `libXISF`, `phd2` are git submodules (see `.gitmodules`).
Always clone/checkout with `--recurse-submodules`. The `indi-3rdparty` submodule
points at a fork (`alxgomz/indi-3rdparty`, branch `ubuntu-18.04`), not upstream.

## How the build actually runs

Packages are built *inside* the `alxgomz/indi-builder` Docker image (Ubuntu 18.04
arm64), not on the host. Reproduce the CI build locally on an arm64 machine:

```sh
docker run --rm \
  -e DEB_BUILD_OPTIONS=noautodbgsym -e DEB_BUILD_PROFILES=noautodbgsym \
  -e INDI_VERSION="$(cat INDI_VERSION)" \
  -e INDI_3RD_PARTY_DRIVERS="$(cat INDI_3RD_PARTY_DRIVERS)" \
  -v $PWD:/usr/src/ alxgomz/indi-builder:2.3.0
```

`entrypoint.sh` is the real build driver. Key behaviors:
- Build order is fixed: libXISF → INDI core → 3rd-party drivers → PHD2. Each step
  installs its `.deb` before the next because later packages link against it.
- 3rd-party drivers to build come from `INDI_3RD_PARTY_DRIVERS` (one per line).
  Order matters: `lib*` packages are built and `dpkg -i`'d first so driver
  packages can find them.
- Steps are skipped if a matching `.deb` already exists in the tree, so wipe
  stale `*.deb` to force a rebuild.
- `patches/*.diff` are applied to the `indi` submodule before building (e.g.
  `SPC900NC.diff` patches the V4L2 driver). `kernel/*/pwc-lxled.diff` are host
  kernel patches, not applied by the build.

## Tests locaux non-Jetson (.local/)

Le répertoire `.local/` contient les ports du patch `pwc-lxled` pour des
noyaux hôtes autres que le Jetson Nano (par exemple `6.12`, `7.3` sur un
laptop x86_64 Debian). Ces patchs **ne sont pas appliqués par le build** et
ne doivent jamais être mergés dans `kernel/` : ce dernier est réservé aux
versions cible du Jetson (actuellement `4.9` et `5.10`, Ubuntu 18.04
bionic / arm64).

`.local/` est ignoré par git (voir `.gitignore`) : n'y commitez rien.

## Config files that drive everything

- `INDI_VERSION` — INDI core version (also used to fetch matching libtoupcam blob).
- `INDI_3RD_PARTY_DRIVERS` — newline list of 3rd-party packages to build.
- `Dockerfile` `DOCKER_TAG` in `docker-build.yml` and the image tag in
  `packages-build.yml` must stay in sync when bumping the builder image.

## CI / release flow

- `docker-build.yml`: rebuilds/pushes `indi-builder` image on changes to
  `Dockerfile`/`entrypoint.sh` on `main` (or manually, to test a branch). Bump
  `DOCKER_TAG` when changing these.
- `packages-build.yml`: manual (`workflow_dispatch`) — builds all `.deb`s and
  publishes them to the `debs` branch as an APT repo (arch arm64, suite bionic).
  Built `.deb`s are cached per component (libXISF, INDI, 3rd-party, PHD2); each
  cache key includes the keys of its build dependencies, so only components whose
  sources or dependencies changed are rebuilt. Caches are saved right after the
  build, so re-running a failed publish does not rebuild anything.
  reprepro rejects a `.deb` whose name already exists in `debs` with a different
  checksum (e.g. PHD2 rebuilt against a new INDI without a PHD2 version bump):
  remove the old file from the `debs` branch by hand before publishing.
- `repo.yml`: deploys the `debs` branch APT repo to GitHub Pages.
- `updatecli.yml` + `updatecli.d/`: weekly automation that bumps `INDI_VERSION`
  and submodule refs via `gitmodule-update.sh`, opening a PR.

## Conventions

- Version/submodule bumps should go through updatecli or mirror its pattern
  (update `INDI_VERSION` and the corresponding submodule branch together).
- Target distro is Ubuntu 18.04 bionic / arm64 only; dependencies and patches
  assume that old toolchain (gcc-8, CMake built from source).
