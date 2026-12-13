{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.screensaver = {
    askForPassword = mkNullableOption types.bool "Require a password to dismiss the screen saver.";

    askForPasswordDelay = mkNullableOption types.int "Seconds before dismissing the screen saver requires a password.";
  };
}
