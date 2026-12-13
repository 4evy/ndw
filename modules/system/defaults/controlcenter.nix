{ lib, ... }:
let
  inherit (lib.darwin.options) mkNullableOption;
  menuItem =
    location:
    mkNullableOption (lib.types.either lib.types.bool lib.types.ints.unsigned) ''
      Show ${location} in the menu bar always (`true` or `18`), never
      (`false` or `8`), or when active (`2` where supported).
    ''
    // {
      apply = lib.trivial.mapNullable (
        value: if lib.trivial.isBool value then (if value then 18 else 8) else value
      );
    };
in

{
  options.system.defaults.controlcenter = {

    BatteryShowPercentage = mkNullableOption lib.types.bool "Show the battery percentage in the menu bar.";

    # ControlCenter.framework's BatteryPreferences.ShowEnergyModeOption
    # maps whenActive to 0 and always to 1
    BatteryShowEnergyMode = mkNullableOption (lib.types.enum [
      0
      1
    ]) "Show the battery’s energy mode when active (`0`) or always (`1`).";

    Sound = menuItem "Sound";

    Bluetooth = menuItem "Bluetooth";

    AirDrop = menuItem "AirDrop";

    Display = menuItem "Display";

    FocusModes = menuItem "Focus";

    NowPlaying = menuItem "Now Playing";

    WiFi = menuItem "Wi-Fi";

    StageManager = menuItem "Stage Manager";

    ScreenMirroring = menuItem "Screen Mirroring";

  };
}
