# obelisknet-sql

The SQL integration's HTTP service: one SQLite file served over Hrana v2 (`POST /v2/pipeline`),
the protocol `@libsql/client` and other libSQL clients speak over HTTP.

- `crates/policy`: the app.toml `type = "sql"` settings, migration file names, checksums and
  the prefix rule for applied migrations. No runtime, so it builds for WASM.
- `crates/service`: the Hrana server, the migration runner and the Studio at `/studio/`.

## Protocol

- Batons are refused: every pipeline runs in its own stream. Use `batch` with conditions for
  transactions. A pipeline that leaves a transaction open is rolled back and answered with 400.
- `store_sql` and `close_sql` work within one pipeline.
- Statements that only read run on `query_only` reader connections. Writes share one writer
  connection, and a write is answered after `Syncer::sync` returns. Concurrent writes share a sync.
- Each statement has a deadline (5 s by default, `SQLITE_INTERRUPT`). `max_page_count` caps the
  file size (`SQLITE_FULL`). Requests are capped at 4 MiB and responses at 16 MiB.
- The authorizer refuses `ATTACH`, `VACUUM`, pragmas outside an allowlist, and changes to
  `refinery_schema_history`.
- A trusted proxy sets `obelisknet-sql-access: read` for read-only callers. Their writes fail with
  `SQLITE_READONLY`. Responses echo the granted access.

## Migrations

Files named `V{version}__{name}.sql` are applied in order inside one transaction and recorded in
`refinery_schema_history` with refinery's checksum. A database may have applied newer versions
than the configuration knows, so a previous deployment still starts. An applied migration whose
content changed, or a gap among the known versions, is an error.

## Development

```sh
nix develop -c cargo test --workspace
nix develop -c cargo run --example serve -- /tmp/app.sqlite 9298
cd tests/libsql-client && npm install && SQL_URL=http://127.0.0.1:9298 node --test
```
