{ config, lib, ... }:

let
  inherit (lib.darwin.options) mkNullableOption;
  inherit (lib) types;

  cfg = config.system.defaults.finder;
in
{
  options.system.defaults.desktopservices = {
    DSDontWriteNetworkStores = mkNullableOption types.bool "Prevent Finder from creating new `.DS_Store` files on network volumes.";

    DSDontWriteUSBStores = mkNullableOption types.bool "Prevent Finder from creating new `.DS_Store` files on USB volumes.";
  };

  options.system.defaults.finder = {

    # Finder registers these Boolean preferences with its other user defaults
    # The registration table starts at 0x10000652c in the arm64e executable
    WarnOnEmptyTrash = mkNullableOption types.bool "Ask before emptying the Trash.";

    FXEnableRemoveFromICloudDriveWarning = mkNullableOption types.bool "Warn before moving files out of iCloud Drive on all devices.";

    FXCopyAsPathnameQuoted = mkNullableOption types.bool "Quote paths copied with Finder’s Copy as Pathname command.";

    ShowSidebar = mkNullableOption types.bool "Show the Finder sidebar.";

    ShowRecentTags = mkNullableOption types.bool "List recent tags in the Finder sidebar.";

    ShowTabView = mkNullableOption types.bool "Keep the tab bar visible even with one tab.";

    AppleDisableTagBasedIconTinting = mkNullableOption types.bool "Keep tag colors from tinting file and folder icons.";

    AppleShowAllFiles = mkNullableOption types.bool "Show hidden files in Finder.";

    ShowStatusBar = mkNullableOption types.bool "Show item counts and free space in the Finder status bar.";

    ShowPathbar = mkNullableOption types.bool "Show the path bar in Finder windows.";

    FXDefaultSearchScope = mkNullableOption types.str "Starting scope for Finder searches, with `SCcf` for the current folder.";

    FXRemoveOldTrashItems = mkNullableOption types.bool "Delete items after 30 days in the Trash.";

    FXPreferredViewStyle = mkNullableOption types.str "Finder view (`icnv` icons, `Nlsv` list, `clmv` columns, `Flwv` gallery).";

    AppleShowAllExtensions = mkNullableOption types.bool "Show all filename extensions.";

    CreateDesktop = mkNullableOption types.bool "Show icons on the desktop.";

    QuitMenuItem = mkNullableOption types.bool "Add Quit to the Finder menu.";

    ShowExternalHardDrivesOnDesktop = mkNullableOption types.bool "Show external disks on the desktop.";

    ShowHardDrivesOnDesktop = mkNullableOption types.bool "Show hard disks on the desktop.";

    ShowMountedServersOnDesktop = mkNullableOption types.bool "Show connected servers on the desktop.";

    ShowRemovableMediaOnDesktop = mkNullableOption types.bool "Show removable media on the desktop.";

    _FXEnableColumnAutoSizing = mkNullableOption types.bool "Fit column widths to filenames.";

    _FXShowPosixPathInTitle = mkNullableOption types.bool "Show the full POSIX path in Finder window titles.";

    _FXSortFoldersFirst = mkNullableOption types.bool "List folders first when sorting by name.";

    _FXSortFoldersFirstOnDesktop = mkNullableOption types.bool "List folders first when sorting desktop items by name.";

    FXEnableExtensionChangeWarning = mkNullableOption types.bool "Warn before changing a filename extension.";

    NewWindowTarget =
      mkNullableOption (types.enum [
        "Computer"
        "OS volume"
        "Home"
        "Desktop"
        "Documents"
        "Recents"
        "iCloud Drive"
        "Other"
      ]) "Folder for new Finder windows, with `Other` using `NewWindowTargetPath`."
      // {
        apply = lib.trivial.mapNullable (
          key:
          {
            "Computer" = "PfCm";
            "OS volume" = "PfVo";
            "Home" = "PfHm";
            "Desktop" = "PfDe";
            "Documents" = "PfDo";
            "Recents" = "PfAF";
            "iCloud Drive" = "PfID";
            "Other" = "PfLo";
          }
          .${key}
        );
      };

    NewWindowTargetPath = mkNullableOption types.str ''
      Percent-encoded folder URI for `NewWindowTarget = "Other"`,
      falling back to your home directory if invalid.
    '';
  };

  config = {
    assertions = [
      {
        assertion = cfg.NewWindowTargetPath != null -> cfg.NewWindowTarget == "PfLo";
        message = "Set system.defaults.finder.NewWindowTarget to Other when specifying NewWindowTargetPath";
      }
      {
        assertion = cfg.NewWindowTarget == "PfLo" -> cfg.NewWindowTargetPath != null;
        message = "Set system.defaults.finder.NewWindowTargetPath when NewWindowTarget is Other";
      }
    ];
  };
}
