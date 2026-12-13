{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.ActivityMonitor = {
    ShowCategory =
      mkNullableOption
        (types.enum [
          100
          101
          102
          103
          104
          105
          106
          107
        ])
        ''
          Processes to show in Activity Monitor.

          Use `100` for all, `101` for a hierarchy, `102` for yours,
          `103` for system processes, `104` for other users, `105` for
          active, `106` for inactive, or `107` for windowed processes.
        '';

    IconType = mkNullableOption types.int ''
      Dock icon for Activity Monitor.

      Choose `0` for the app icon, `2` for network usage, `3` for
      disk activity, `5` for CPU usage, or `6` for CPU history.
    '';

    SortColumn = mkNullableOption types.str "Column to sort by in Activity Monitor.";

    SortDirection = mkNullableOption types.int "Sort direction for the selected column, with `0` for descending.";

    OpenMainWindow = mkNullableOption types.bool "Show the main window when Activity Monitor opens.";
  };
}
