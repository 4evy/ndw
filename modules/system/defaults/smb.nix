{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.smb = {
    NetBIOSName = mkNullableOption types.str "NetBIOS name for this Mac.";

    ServerDescription = mkNullableOption types.str "Name to display for this Mac’s file shares.";
  };
}
