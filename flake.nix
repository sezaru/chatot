# chatot from its release builds: the package unpacks the release's prebuilt
# Linux tarball and links it against your nixpkgs, so nothing compiles.
# This directory is published to the `nix` branch by the release workflow,
# which also writes nix/sources.json for each new tag.
{
  description = "chatot, the GTK4 WhatsApp client, from its prebuilt release";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {
    self,
    nixpkgs,
  }: let
    systems = ["x86_64-linux" "aarch64-linux"];
    sources = builtins.fromJSON (builtins.readFile ./nix/sources.json);
    forEach = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in {
    # Empty until the release workflow has written a version.
    packages = forEach (pkgs:
      nixpkgs.lib.optionalAttrs (sources.version != null) rec {
        chatot = pkgs.callPackage ./nix/package.nix {inherit sources;};
        default = chatot;
      });

    overlays.default = final: _prev: {
      chatot = final.callPackage ./nix/package.nix {inherit sources;};
    };

    nixosModules.default = import ./nix/module.nix self;
  };
}
