# Package signing and distribution

This describes the planned trust model for the Red Vision package repository. Public distribution is not yet available.

## Signing

GitHub Actions builds and validates unsigned packages. Signing is performed separately from CI using an independently verified signing-capable OpenPGP key. Private signing material is never stored in Git, CI or the distribution service.

Before signing, the maintainer approves the exact package set, source and packaging revisions, checksums, build provenance, installation and rollback validation, and signing fingerprint. The approved package archives are retained unchanged.

Each package receives a detached signature. The matching repository database and release manifest are also signed. All hashes and signatures are verified before publication; a failed check blocks the release.

## Distribution and trust

Only public release artifacts are distributed: packages, signatures, repository databases, a signed manifest and the public key. Clients must independently verify the public key's fingerprint and require valid package and database signatures. Hosting the files does not establish trust by itself.

## Retention and recovery

At least three complete signed release sets are retained for rollback, including their packages, signatures, databases, manifests and provenance. Prior releases are not overwritten.

Key recovery, rotation, revocation and emergency withdrawal procedures must be established and tested before distribution begins. Recovery material remains encrypted and access-controlled outside the public repository. Signing and publication require separate maintainer approval.
