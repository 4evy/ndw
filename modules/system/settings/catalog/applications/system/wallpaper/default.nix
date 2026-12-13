{ lib, settingsLib, ... }:
let
  page = settingsLib.page {
    ui = [
      "System Settings"
      "Wallpaper"
    ];
  };
  inherit (page) setting select;

  inherit (settingsLib)
    domain
    snapshot
    restartsDiscardingItsState
    user
    byHost
    enum
    conflictsWith
    validates
    live
    ;

  store = domain "~/Library/Application Support/com.apple.wallpaper/Store/Index";
  assets = import ./assets.nix { inherit lib; };
  options = import ./options.nix { inherit lib; };
  kinds = {
    dynamicWallpaper = import ./dynamic.nix { inherit lib options assets; };
    aerial = import ./aerial.nix { inherit lib options assets; };
    picture = import ./picture.nix { inherit lib enum assets; };
    color = import ./color.nix { inherit lib options; };
  }
  // import ./photos.nix { inherit lib options assets; };

  # WallpaperAgent's store, the way System Settings writes it: `all` for
  # every display and Space, or `spaces` for Desktops by their number in
  # Mission Control
  setWallpaper =
    wanted:
    let
      choices =
        lib.lists.optional (wanted ? all) wanted.all ++ lib.attrsets.attrValues (wanted.spaces or { });
      written =
        choice:
        {
          configuration = null;
          options = { };
        }
        // lib.attrsets.removeAttrs choice [
          "downloads"
          "notes"
        ];
      input = lib.attrsets.mapAttrs (
        name: value: if name == "all" then written value else lib.attrsets.mapAttrs (_: written) value
      ) wanted;
    in
    lib.lists.map live.downloadWallpaper (lib.lists.concatMap (choice: choice.downloads or [ ]) choices)
    ++ lib.lists.concatMap (choice: choice.notes or [ ]) choices
    ++ [ (live.wallpaper input) ];

  normalize = kind: kind.value.normalize or lib.trivial.id;

  problemsOf =
    name: value:
    (kinds.${name}.value.problems or (_: [ ])) value
    ++ (kinds.${name}.problems or (_: [ ])) (normalize kinds.${name} value);

  # Alphabetical order applies the shared wallpaper before per-Desktop
  # overrides in `spaces`. A snapshot replaces both
  forEveryDesktop = lib.attrsets.attrNames kinds;
  excludes =
    lib.attrsets.genAttrs forEveryDesktop (
      name: lib.lists.remove name forEveryDesktop ++ [ "snapshot" ]
    )
    // {
      spaces = [ "snapshot" ];
      snapshot = forEveryDesktop ++ [ "spaces" ];
    };

  wallpaper =
    name:
    {
      ui,
      description,
      value,
      apply ? null,
      storage ? store,
      canUnset ? false,
      problems ? (_: [ ]),
    }:
    setting {
      inherit
        ui
        description
        value
        storage
        canUnset
        apply
        ;
      behaviors = [
        (restartsDiscardingItsState "WallpaperAgent")
      ];
      # each pair is reported once
      relations =
        lib.lists.map (
          other:
          conflictsWith "applications.systemSettings.wallpaper.${other}" (
            _: true
          ) "all desktops share one base wallpaper"
        ) (lib.lists.filter (other: name < other) excludes.${name})
        ++ [ (validates problems) ];
    };

  screenSaverDelays = {
    "After 1 minute" = 60;
    "After 2 minutes" = 120;
    "After 3 minutes" = 180;
    "After 5 minutes" = 300;
    "After 10 minutes" = 600;
    "After 20 minutes" = 1200;
    "After 30 minutes" = 1800;
    "After 1 hour" = 3600;
    "After 1 hour, 30 minutes" = 5400;
    "After 2 hours" = 7200;
    "After 2 hours, 30 minutes" = 9000;
    "After 3 hours" = 10800;
    Never = 0;
  };
in
lib.attrsets.mapAttrs (
  name: kind:
  wallpaper name {
    inherit (kind) ui description value;
    apply = value: setWallpaper { all = kind.choice (normalize kind value); };
    problems = problemsOf name;
  }
) kinds
// {
  spaces = wallpaper "spaces" (
    import ./spaces.nix {
      inherit
        lib
        kinds
        normalize
        problemsOf
        setWallpaper
        ;
    }
  );

  snapshot = wallpaper "snapshot" {
    ui = [
    ];
    description = ''
      Directory containing a wallpaper snapshot that references
      personal photos by path.
    '';
    value = snapshot;
    storage.index = store;
    canUnset = true;
  };

  startScreenSaver = select {
    ui = [
      "Screen Saver…"
      "Start Screen Saver…"
    ];
    storage = byHost (user "com.apple.screensaver" "idleTime");
    value = enum screenSaverDelays;
    choices = [
      "After 5 minutes"
      "Never"
    ];
    verify = {
      pane = "com.apple.settings.wallpaper";
      open = [ "AXButton:Screen Saver…" ];
    };
  };
}
