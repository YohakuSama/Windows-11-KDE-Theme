# NixOS native expressions

The only editable Nix expressions are in [nix/](../../nix/) and the root [flake.nix](../../flake.nix) (`test-runtime.nix`, `plymouth-theme.nix`, `options.nix`, `packages.nix`, `nixos-module.nix`, `hm-module.nix`). Their path-relative inputs and recipe identity are part of the existing incremental and declarative build contracts. The source-side runtime and recovery tools are in tools/. Native script entry paths are source-only aliases; installation archives carry real files.
