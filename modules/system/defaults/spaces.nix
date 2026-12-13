{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.spaces = {
    spans-displays = mkNullableOption types.bool "Use one Space across all displays after the next login.";
  };
}
