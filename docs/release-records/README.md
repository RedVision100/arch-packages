# Release provenance records

Keep one small, public, nonsecret record per published release in this directory indefinitely. Do not include private keys, PINs, recovery material, client identifiers, or Budget information.

Required fields:

- Release identifier and publication timestamp
- Application, package version, architecture, and retained-release position
- Approved source commit and immutable packaging Git revision
- Source and final artifact SHA-256 values
- Build environment/toolchain identity and validation outcome
- Repository database checksum and signed manifest reference
- Owner signing and publication approval references
- Signer fingerprint (public)
- Rollback relationship, if applicable

No release record exists until an owner-approved, signed, and published release occurs.
