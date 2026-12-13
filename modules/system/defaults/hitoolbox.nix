{ lib, ... }:
let
  inherit (lib.darwin.options) mkNullableOption;
  # macOS stores the selected value as its index in this list
  choices = [
    "Do Nothing"
    "Change Input Source"
    "Show Emoji & Symbols"
    "Start Dictation"
  ];
in

{
  options.system.defaults.hitoolbox = {

    AppleFnUsageType =
      mkNullableOption (lib.types.enum choices) "Action for the Fn key after the next restart."
      // {
        apply = lib.trivial.mapNullable (key: lib.lists.findFirstIndex (value: value == key) null choices);
      };

  };
}
