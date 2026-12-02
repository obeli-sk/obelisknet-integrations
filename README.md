# obelisknet-lightpanda

The browser integration's HTTP service: Lightpanda sessions driven by step batches, for Obelisk
components that cannot speak CDP.

- `crates/policy`: the app.toml browser table, `allowed_host` entries, user agents and the `Obelisk-Int-Execution-Id` check.
  No runtime, so it builds for WASM.
- `crates/service`: the session API, CDP over the browser's unix socket, request interception,
  session logs and denial system events.

The service never starts a browser itself. Each consumer implements `Launcher`, `Spawner` and
`Process`, and decides how the browser runs and what confines it.

The flake pins the Lightpanda release as `packages.lightpanda`. Its dev shell sets `LIGHTPANDA`
for the ignored end-to-end test:

```sh
nix develop -c cargo test -- --include-ignored
```
