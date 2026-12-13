{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.menuExtraClock = {
    FlashDateSeparators = mkNullableOption types.bool "Blink the clock separator once per second.";

    IsAnalog = mkNullableOption types.bool "Show an analog clock.";

    Show24Hour = mkNullableOption types.bool "Use 24-hour time in the menu bar.";

    ShowAMPM = mkNullableOption types.bool "Show AM or PM on the 12-hour clock.";

    ShowDayOfMonth = mkNullableOption types.bool "Show the day of the month.";

    ShowDayOfWeek = mkNullableOption types.bool "Show the weekday.";

    ShowDate = mkNullableOption (types.enum [
      0
      1
      2
    ]) "Show the date when space permits (`0`), always (`1`), or never (`2`).";

    ShowSeconds = mkNullableOption types.bool "Include seconds in the clock.";
  };
}
