{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs = { self, nixpkgs, flake-utils, rust-overlay }:
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (system:
      let
        pkgs = import nixpkgs { inherit system; overlays = [ (import rust-overlay) ]; };
        rustToolchain = pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;
        # The release binaries. Linux ones link glibc only and are patched for the nix loader; macOS
        # ones are signed and link system frameworks only.
        lightpandaReleases = {
          x86_64-linux = { asset = "x86_64-linux"; hash = "sha256-c1LlOaoeL4Y1Wh4p8HyT85VnMC8YPwvC7Db/xvF5Lqo="; };
          aarch64-linux = { asset = "aarch64-linux"; hash = "sha256-n0P3i4c3xKw3sDGkiylDqdgWgKLFS9ypHT2yFRepgcg="; };
          aarch64-darwin = { asset = "aarch64-macos"; hash = "sha256-V461WWUBf+rOcysp29q0BxzdqtsrbEXjiguGQhBE93Q="; };
        };
        release = lightpandaReleases.${system};
        lightpanda = pkgs.stdenv.mkDerivation {
          pname = "lightpanda";
          version = "1.0.8";
          src = pkgs.fetchurl {
            url = "https://github.com/lightpanda-io/browser/releases/download/1.0.8/lightpanda-${release.asset}";
            inherit (release) hash;
          };
          dontUnpack = true;
          nativeBuildInputs = pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;
          installPhase = "install -Dm755 $src $out/bin/lightpanda";
          # Run as a separate process, never linked.
          meta.license = pkgs.lib.licenses.agpl3Only;
        };
      in
      {
        packages = {
          inherit lightpanda;
          default = lightpanda;
        };
        devShells.default = pkgs.mkShell {
           packages = with pkgs; [
            rustToolchain
            lightpanda
            nodejs
            jq
            yq-go
          ];
          LIGHTPANDA = "${lightpanda}/bin/lightpanda";
        };
      });
}
