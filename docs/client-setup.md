# Client setup (deferred)

Client configuration is intentionally deferred. Do not modify `pacman.conf` until the owner separately approves the signing-key hierarchy, public-key bootstrap process, repository URL, and client rollout.

When approved, the setup documentation must:

1. Verify the Red Vision signing-key fingerprint through an independent authoritative channel.
2. Install and locally trust only the verified public key according to the approved procedure.
3. Configure `[redvision]` before `[omarchy]` and `[extra]` because Pacman selects the first repository containing a package name.
4. Require package and database signatures, without `TrustAll` or signature-bypass exceptions.
5. Provide a tested removal and rollback path.

No package, database, key, or client configuration is currently available from this repository.
