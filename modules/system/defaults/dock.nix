{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.options) mkOption;
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
  hotCorner =
    position:
    mkNullableOption lib.types.ints.positive ''
      Action for the ${position} hot corner.

      Use `1` for off, `2` for Mission Control, `3` for app windows,
      `4` for Desktop, `5` to start or `6` to disable the screen saver,
      `7` for Dashboard, `10` for display sleep, `11` for Apps (formerly
      Launchpad), `12` for Notification Center, `13` for Lock Screen,
      or `14` for Quick Note.
    '';
  # Dock masks modifiers with 0x1e0000 in _setCornerActionWithModifier
  hotCornerModifier =
    position:
    mkNullableOption
      (lib.types.addCheck lib.types.ints.unsigned (value: lib.trivial.bitAnd value 1966080 == value))
      ''
        Required keys for the ${position} hot corner.

        Add the values for Shift (`131072`), Control (`262144`), Option
        (`524288`), and Command (`1048576`), or use `0` for no modifiers.
      '';
in

{
  options.system.defaults.dock = {
    appswitcher-all-displays = mkNullableOption types.bool "Show the app switcher on every display.";

    autohide = mkNullableOption types.bool "Hide the Dock until the pointer reaches it.";

    autohide-delay = mkNullableOption types.float "Seconds to wait before revealing the Dock." // {
      example = 0.24;
    };

    autohide-time-modifier =
      mkNullableOption types.float "Duration of the Dock’s slide animation in seconds."
      // {
        example = 1.0;
      };

    dashboard-in-overlay = mkNullableOption types.bool "Show Dashboard as an overlay.";

    enable-spring-load-actions-on-all-items = mkNullableOption types.bool "Open any Dock item when you drag a file over it.";

    expose-animation-duration =
      mkNullableOption types.float "Duration of the Mission Control animation in seconds."
      // {
        example = 1.0;
      };

    expose-group-apps = mkNullableOption types.bool "Group windows by app in Mission Control.";

    launchanim = mkNullableOption types.bool "Animate apps as they open from the Dock.";

    mineffect = mkNullableOption (types.enum [
      "genie"
      "suck"
      "scale"
    ]) "Animation for minimizing and restoring windows.";

    minimize-to-application = mkNullableOption types.bool "Minimize windows into their app’s Dock icon.";

    mouse-over-hilite-stack = mkNullableOption types.bool "Highlight the item under the pointer in a Dock stack’s grid.";

    mru-spaces = mkNullableOption types.bool "Reorder Spaces by recent use.";

    orientation = mkNullableOption (types.enum [
      "bottom"
      "left"
      "right"
    ]) "Screen edge for the Dock.";

    persistent-apps = mkOption {
      type =
        let
          taggedType = types.attrTag {
            app = mkOption {
              description = "Path to the app to pin.";
              type = types.str;
            };
            file = mkOption {
              description = "Path to the file to pin.";
              type = types.str;
            };
            folder = mkOption {
              description = "Folder to pin in the Dock.";
              type = types.str;
            };
            spacer = mkOption {
              description = "Gap between Dock items.";
              type = types.submodule {
                options.small = mkDefaultOption types.bool false "Use a narrow spacer.";
              };
            };
          };

          simpleType = types.either types.str types.path;
          # Preserve filesystem paths without copying applications to the store
          toTagged = path: { app = lib.toString path; };
        in
        types.nullOr (types.listOf (types.coercedTo simpleType toTagged taggedType));
      default = null;
      example = [
        { app = "/Applications/Safari.app"; }
        {
          spacer = {
            small = false;
          };
        }
        {
          spacer = {
            small = true;
          };
        }
        { folder = "/System/Applications/Utilities"; }
        { file = "/User/example/Downloads/test.csv"; }
      ];
      description = "Apps, spacers, files, and folders to pin on the app side of the Dock.";
      apply =
        let
          toTile =
            item:
            if item ? app then
              {
                tile-data.file-data = {
                  _CFURLString = item.app;
                  _CFURLStringType = 0;
                };
              }
            else if item ? spacer then
              {
                tile-data = { };
                tile-type = if item.spacer.small then "small-spacer-tile" else "spacer-tile";
              }
            else if item ? folder || item ? file then
              {
                tile-data.file-data = {
                  _CFURLString = "file://" + (item.folder or item.file);
                  _CFURLStringType = 15;
                };
                tile-type = if item ? folder then "directory-tile" else "file-tile";
              }
            else
              item;
        in
        lib.trivial.mapNullable (lib.lists.map toTile);
    };

    persistent-others = mkOption {
      type =
        let
          folderType = types.submodule {
            options.path = mkOption {
              description = "Path to the folder to pin.";
              type = types.str;
            };
            options.arrangement = mkDefaultOption (types.enum [
              "name"
              "date-added"
              "date-modified"
              "date-created"
              "kind"
            ]) "name" "Sort order for the folder’s contents.";
            options.displayas = mkDefaultOption (types.enum [
              "stack"
              "folder"
            ]) "stack" "Closed folder icon or stack of file previews.";
            options.showas = mkDefaultOption (types.enum [
              "automatic"
              "fan"
              "grid"
              "list"
            ]) "automatic" "Layout for the folder’s contents when open.";
          };
          taggedType = types.attrTag {
            file = mkOption {
              description = "Path to the file to pin.";
              type = types.str;
            };
            folder = mkOption {
              description = "Folder to pin in the Dock.";
              type = types.coercedTo types.str (str: { path = str; }) folderType;
            };
          };
          simpleType = types.either types.str types.path;
          # Preserve the legacy inference for untagged file and folder paths
          toTagged =
            _path:
            let
              path = lib.toString _path;
            in
            if lib.strings.hasInfix "." (lib.lists.last (lib.strings.splitString "/" path)) then
              { file = path; }
            else
              { folder = path; };
        in
        types.nullOr (types.listOf (types.coercedTo simpleType toTagged taggedType));
      default = null;
      example = lib.options.literalExpression ''
        [
          ./flake.nix
          "/Volumes"
          { folder = "/Users/@username@/Downloads"; }
          { folder = { path = "/Users/@username@/.emacs.d"; showas = "grid"; }; }
          { file = "/Users/@username@/Desktop/this_is_a_file"; }
        ]'';
      description = "Files and folders to pin on the other side of the Dock separator.";
      apply =
        let
          arrangementMap = {
            name = 1;
            date-added = 2;
            date-modified = 3;
            date-created = 4;
            kind = 5;
          };
          displayasMap = {
            stack = 0;
            folder = 1;
          };
          showasMap = {
            automatic = 0;
            fan = 1;
            grid = 2;
            list = 3;
          };
          parseFolder = folder: {
            arrangement = arrangementMap.${folder.arrangement};
            displayas = displayasMap.${folder.displayas};
            showas = showasMap.${folder.showas};
          };
          toTile = item: {
            tile-data = {
              file-data = {
                _CFURLString = "file://" + (if item ? folder then item.folder.path else item.file);
                _CFURLStringType = 15;
              };
            }
            // (
              if item ? folder then { inherit (parseFolder item.folder) arrangement displayas showas; } else { }
            );
            tile-type = if item ? folder then "directory-tile" else "file-tile";
          };
        in
        lib.trivial.mapNullable (lib.lists.map toTile);
    };

    scroll-to-open = mkNullableOption types.bool "Scroll up on a Dock icon to show app windows across Spaces or open a stack.";

    showAppExposeGestureEnabled = mkNullableOption types.bool "Open App Exposé with the configured three- or four-finger vertical swipe.";

    showDesktopGestureEnabled = mkNullableOption types.bool "Show the desktop by spreading four fingers.";

    showLaunchpadGestureEnabled = mkNullableOption types.bool "Open Launchpad by pinching four fingers.";

    showMissionControlGestureEnabled = mkNullableOption types.bool ''
      Open Mission Control with the configured three- or
      four-finger vertical swipe.
    '';

    show-process-indicators = mkNullableOption types.bool "Mark open apps with a dot in the Dock.";

    showhidden = mkNullableOption types.bool "Dim Dock icons for hidden apps.";

    show-recents = mkNullableOption types.bool "Show recent apps in the Dock.";

    slow-motion-allowed = mkNullableOption types.bool "Hold Shift to slow the minimize animation.";

    static-only = mkNullableOption types.bool "Limit the Dock to open apps.";

    tilesize = mkNullableOption types.int "Dock icon size in points before magnification.";

    magnification = mkNullableOption types.bool "Enlarge Dock icons under the pointer.";

    largesize = mkNullableOption (types.ints.between 16 128) "Dock icon size in points on hover.";

    wvous-tl-corner = hotCorner "top left";

    wvous-bl-corner = hotCorner "bottom left";

    wvous-tr-corner = hotCorner "top right";

    wvous-br-corner = hotCorner "bottom right";

    wvous-tl-modifier = hotCornerModifier "top left";

    wvous-bl-modifier = hotCornerModifier "bottom left";

    wvous-tr-modifier = hotCornerModifier "top right";

    wvous-br-modifier = hotCornerModifier "bottom right";
  };
}
