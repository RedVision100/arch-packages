# Clean-build plan (not yet approved for execution)

## Host tooling

The required host package is `devtools`, which provides the clean-chroot build workflow. Install `namcap` with it for package analysis of the first build; it is small and catches Arch packaging defects that shell and `.SRCINFO` checks cannot.

Exact proposed command, pending owner approval:

```sh
sudo pacman -S --needed devtools namcap
```

Do not install `pandoc-cli`, Zig, or application build dependencies on the host for this workflow. `makechrootpkg` installs declared `makedepends` in the clean chroot.

## Resources

- Clean chroot: `/var/lib/archbuild/extra-x86_64/root`
- Work/build location: `packages/ghostty/` through `makechrootpkg`
- Unsigned artifact destination after validation: `release-artifacts/ghostty/x86_64/1.4.1.r6.g5245f09-1/`
- Reserve: 25 GiB free disk for the base chroot, package cache, source/dependency cache, work tree, and artifacts.
- Host capacity at plan time: 816 GiB free under `/home` and `/var`.
- Expected memory: plan for 8 GiB RAM plus swap; use one build job initially on the 4-CPU host. Current physical RAM is 7.2 GiB with 12 GiB swap free, so do not increase parallelism until the first build has measured peak use.
- Estimated duration: 45–120 minutes for the first clean build, dominated by chroot creation and Ghostty's 40 pinned Zig dependency downloads. This is an estimate, not a measured build result.

## Source sufficiency findings

The pinned source archive has no Git submodule entries; its `.gitmodules` file is empty. It includes `build.zig`, `build.zig.zon`, the Linux resources, license, and `nix/build-support/fetch-zig-cache.sh`. The build script declares version `1.4.1-dev` and minimum Zig `0.17.0`; the package passes its explicit `-Dversion-string`, so it does not require `.git` metadata for versioning.

The source contains 40 pinned Zig dependency URLs and matching indexed hashes. During `prepare()`, the included fetch script downloads them into an isolated Zig system cache; the subsequent build uses that cache. Network availability is therefore required for the dependency-fetch step, but not because of unpinned Git submodules.

## First-build validation sequence

1. Create/update the clean chroot with `devtools`.
2. Run one clean x86_64 build only; do not sign, install, or publish its outputs.
3. Run `namcap` against the generated packages and compare package file lists/metadata with the installed official package identity requirements.
4. Record nonsecret build environment, source/recipe revisions, checksums, package metadata, and validation results.
5. Present artifacts and evidence for owner approval before any signing or release action.
