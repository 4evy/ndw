{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.magicmouse = {
    MouseButtonMode = mkNullableOption (types.enum [
      "OneButton"
      "TwoButton"
    ]) "Treat every click as a left click or allow separate left and right clicks.";
  };
}
