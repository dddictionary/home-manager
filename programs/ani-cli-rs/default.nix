{ pkgs, ... }:

{
  # Not in nixpkgs; built from source. Bump version + hashes in package.nix.
  # Don't use its `--update` flag: it can't replace a binary in the Nix store.
  home.packages = [ (pkgs.callPackage ./package.nix { }) ];
}
