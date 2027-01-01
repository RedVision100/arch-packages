# Releases

Packages are built and validated in CI, then reviewed, signed and published separately. Successful CI builds are not releases.

## Build and review

The manual GitHub Actions workflow retains unsigned packages, SHA-256 checksums, provenance, resource reports, logs and validation results for 14 days. Review the exact packaging and source revisions, package metadata and contents, `.SRCINFO`, `namcap` results and artifact hashes before accepting a build.

## Lifecycle acceptance

GitHub Actions is the standard package lifecycle test environment. Before signing, run **Build Ghostty unsigned Arch packages** manually from the reviewed workflow revision. Select `operation=acceptance` (not `build`), leave `package_jobs` at 1 and enter the retained packaging commit `71ef4888c9d2da3acddd1c3c8f8c3fae930fe45f`. This tests [production build 7](https://github.com/RedVision100/arch-packages/actions/runs/51583827557), not a rebuild of the workflow branch.

The job checks the successful run, both artifact IDs and ZIP hashes, the retained provenance digest, recipe hashes, source verification and all four archives against both checksum records. It recognizes the original runner prefix without following paths in the manifest. Missing, expired or mismatched inputs block acceptance. Never substitute the latest build. For a new candidate, review and update the run, artifact, provenance, recipe and version pins together.

In one disposable Arch container the job installs signed Omarchy 1.4.0-2, upgrades to 1.4.1.r6.g5245f09-1, downgrades to the same official archives and restores the custom set. Each transaction includes Ghostty, shell integration, terminfo and the optional Nautilus extension. Official signatures must match the pinned Omarchy fingerprint. Only custom local transactions allow unsigned files; repository signature policy stays in force. Never apply these test settings to a client or self-hosted runner.

Before installation, the container checks C.UTF-8, the read-only input mount, writable destinations, loader and unprivileged runtime access, then resolves both split sets with `pacman -Up`. It uses `pacman-conf` to expand includes and produce temporary full-extraction configurations. The image normally omits manual pages and translations. Both transaction configurations must resolve without `NoExtract` or `NoUpgrade`, retain the core and extra HTTPS mirrors and trusted package signatures, and differ only in local signature policy. Check `lifecycle.log` for preflight results and any failed transaction. Never create missing paths or waive integrity checks to get a pass.

Each stage requires matching versions, zero altered files for each split package, consistent dependencies and database, matching executable bytes and working headless commands. Both custom stages compare the section 1 and 5 manuals and two Unicode themes byte-for-byte with the archive. The official stages require those custom-only files to be absent, including after downgrade. `copy_last_command_output` must appear only on the custom builds. Headless checks do not demonstrate desktop clipboard behavior or a live workstation rollback.

Require a successful acceptance job and four matching rows in `stages.tsv`. Review `result.json`, `build.json`, provenance, hashes and verification and lifecycle logs in the 14-day `ghostty-acceptance-<run>-<attempt>` artifact. Failed runs may have partial evidence. Save the artifact and full Actions log (`gh run view RUN_ID --log`) outside Git before expiry, and reference the run and result in the release record. Acceptance does not authorize a client install, signing or publication.

## Signing and publication

The maintainer approves the exact release record before signing and separately before publication. Packages, the repository database and a release manifest are signed outside CI and verified before distribution. See the [signing design](signing-distribution-design.md) for the trust model and [release records](release-records/README.md) for the public provenance format.

Private signing keys and recovery material are never stored in Git, CI or the public distribution service.

## Upgrades and rollback

After replacing Ghostty packages, fully exit and restart Ghostty so the new executable is loaded. See [Ghostty clipboard feature](ghostty-custom-fork.md) for details.

Retain matching signed packages, database and manifest for at least three releases. A rollback restores a verified complete release set without overwriting previous artifacts, with maintainer approval and post-restoration validation.
