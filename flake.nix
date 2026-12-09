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
    flake-utils.lib.eachSystem [ "x86_64-linux" ] (system:
      let
        pkgs = import nixpkgs { inherit system; overlays = [ (import rust-overlay) ]; };
        rustToolchain = pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;
        # The release binary, linked against glibc only; patched for the nix loader.
        lightpanda = pkgs.stdenv.mkDerivation {
          pname = "lightpanda";
          version = "1.0.7";
          src = pkgs.fetchurl {
            url = "https://github.com/lightpanda-io/browser/releases/download/1.0.7/lightpanda-x86_64-linux";
            hash = "sha256-lVSRhjsO7IySogk2lyBdMxqJRBdJZbo/dyxnSS46TRY=";
          };
          dontUnpack = true;
          nativeBuildInputs = [ pkgs.autoPatchelfHook ];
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
