{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.".GlobalPreferences" = {
    "com.apple.sound.beep.sound" =
      mkNullableOption types.path "Path to the system alert sound, such as a file in `/System/Library/Sounds`.";

    "com.apple.mouse.scaling" =
      mkNullableOption types.float "Mouse tracking speed, with `-1.0` disabling acceleration."
      // {
        example = -1.0;
      };
  };
}
