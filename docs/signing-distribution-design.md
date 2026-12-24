# Signing and distribution design (deferred)

This is a design record, not an authorization to sign, publish, configure a
repository, or change client trust.

## Trust boundary

GitHub Actions produces unsigned, time-limited build evidence. It must not hold
private OpenPGP key material, PINs, recovery material, YubiKey access, or a
signing authority. GitHub Pages is an availability transport, not a trust
anchor. Clients verify a public key that they obtained and checked through an
independent authoritative channel.

A YubiKey with an OpenPGP application is not sufficient by itself. Before any
release work, the approved signing identity must have a usable signing-capable
OpenPGP key or signing subkey associated with the card. Authentication-only
card material must not be used as a substitute.

## Required owner-approved release record

Before local signing, approve a nonsecret record containing the exact package
filenames and SHA-256 hashes; source and packaging revisions; CI provenance and
validation evidence; local acceptance record; approved public signing
fingerprint; intended repository database; signed-manifest schema; retention
set; and references to recovery, revocation, and publication approval records.

## Local signing workflow

After approval, sign only the immutable, locally retained package archives
validated against the release record. Create detached package signatures and
verify each immediately against the approved public fingerprint. Build a
versioned repository database from that exact package set, sign the database
artifacts, and create a canonical signed manifest binding the package hashes,
signatures, database hashes, provenance, validation, and approval reference.

Stop on a missing signature, hash mismatch, untrusted signer, ambiguous
identity, or incomplete recovery/revocation record. Do not repair such a
failure by weakening signature checks or substituting an unrelated personal
key.

## Distribution and clients

A future Pages release layout must publish only approved public artifacts:
packages, package signatures, repository databases and signatures, the signed
manifest, and the public key. It must never publish private key material, PINs,
recovery information, or owner-only incident records.

Only after publication approval may a client independently verify the public
fingerprint, establish local trust using the approved procedure, configure
`[redvision]` ahead of `[omarchy]` and `[extra]`, and require package and
database signatures. The rollout must include a tested removal and rollback
procedure and must not use `TrustAll` or signature-bypass exceptions.

## Lifecycle and recovery

Keep the newest three complete signed release sets without overwriting history.
Each set includes packages, signatures, database artifacts, signed manifest,
provenance, and rollback instructions. Key expiration, rotation, replacement,
revocation, compromise declaration, repository withdrawal, and client trust
migration require documented owner-approved procedures.

Recovery evidence is intentionally not stored in this repository. Per SEC-017,
recovery material must be encrypted, access-controlled, intentionally scoped,
and supported by a documented, tested procedure. Until that arrangement is
verified, signing and public distribution remain blocked.
