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
          x86_64-linux = { asset = "x86_64-linux"; hash = "sha256-lVSRhjsO7IySogk2lyBdMxqJRBdJZbo/dyxnSS46TRY="; };
          aarch64-linux = { asset = "aarch64-linux"; hash = "sha256-qxKMTuPkiSeBvhF/DB7+e6ALcZIv0S5QdWirT0hhBRE="; };
          aarch64-darwin = { asset = "aarch64-macos"; hash = "sha256-XdaEgfFD03O94h4dfFZ7OeNtli7YrN35X2mSz86vu7w="; };
        };
        release = lightpandaReleases.${system};
        lightpanda = pkgs.stdenv.mkDerivation {
          pname = "lightpanda";
          version = "1.0.7";
          src = pkgs.fetchurl {
            url = "https://github.com/lightpanda-io/browser/releases/download/1.0.7/lightpanda-${release.asset}";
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
