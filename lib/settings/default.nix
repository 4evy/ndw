# Settings catalog and engine adapted from SushyDev/nix-plist-manager
# https://github.com/SushyDev/nix-plist-manager/commit/4ef635b8b2f4c88929ea7d1a8a941acbab5de719
# Copyright (c) 2025-2026 SushyDev, MIT license in ../../LICENSE
/**
  Declare macOS settings and turn configured values into activation scripts

  All helpers from storage, codecs, behaviors, relations, setting constructors,
  controls, and descriptions are exported directly as `lib.darwin.settings`. The
  engine helpers keep their namespaces: `module`, `render`, `read`, `ops`,
  `live`, `shows`, and `shortcuts`

  A `StorageKey` identifies a domain, key name, user or system scope, optional
  host specificity, and optional storage type. A single key becomes the `value`
  member of a setting's key record. A multi-key record names each key

  A `Codec` supplies `type`, `kind`, `choices`, `examples`, `fromName`, and
  `encode keys value`. Encoding returns a `Plan`, a list of operation records
  from `ops`. Some codecs also supply `decode keys get`, where `get` reads a
  stored key and returns null when absent. Wrappers that change storage remove
  an inherited decoder so current-value reads do not use the wrong mapping

  A `Setting` contains its UI path, keys, scope, codec, module option, and
  `plan value`. Null leaves the setting unmanaged. When `canUnset` is true, the
  string `"unset"` deletes its keys. Other values are encoded and passed through
  behaviors. A `Behavior` transforms a plan using `{ keys, value }`

  A `Constructor` accepts an attribute set of setting arguments and returns a
  `Setting`. Page constructors bind shared arguments before accepting an entry

  A `Relation` receives `{ path, value, get, planFor }` and returns diagnostic
  records, optionally with an implied plan. Dotted paths are relative to the
  settings catalog, such as `applications.systemSettings.appearance.appearance`,
  without the `system.settings` module prefix

  A `Catalog` is a nested attribute set whose leaves are settings.
  `module.optionTree` exposes their options, and `module.build` collects plans,
  warnings, and assertions. `standalone` checks values against the built-in
  catalog and returns separate user and system scripts. Generating a script does
  not execute it. Run user scripts in the intended user's session and system
  scripts as root

  Examples throughout the settings sources use `s = lib.darwin.settings` and
  `lib` for the Nixpkgs library

  # Examples
  :::{.example}
  ## `lib.darwin.settings` usage example

  ```nix
  let
    s = inputs.darwin.lib.darwin.settings;
    tree.hideDock = s.setting {
      ui = [ "Dock" "Automatically hide and show the Dock" ];
      storage = s.user "com.apple.dock" "autohide";
      value = s.bool;
      behaviors = [ (s.restarts "Dock") ];
    };
  in
  s.module.standalone { inherit tree; values.hideDock = true; }
  ```

  :::
*/
{ lib, settingsScripts }:
lib.fixedPoints.fix (
  finalAttrs:
  import ./storage.nix { inherit lib finalAttrs; }
  // import ./codecs.nix { inherit lib finalAttrs; }
  // import ./behaviors.nix { inherit lib finalAttrs; }
  // import ./relations.nix { inherit lib; }
  // import ./setting.nix { inherit lib finalAttrs; }
  // import ./controls.nix { inherit lib finalAttrs; }
  // import ./describe.nix {
    inherit lib;
    inherit (finalAttrs) render;
  }
  // import ./catalog.nix { inherit lib finalAttrs; }
  // import ./standalone.nix { inherit lib finalAttrs; }
  // {
    ops = import ./ops.nix;
    shortcuts = import ./shortcuts.nix { inherit lib; };
    shows = import ./shows.nix { inherit lib; };
    live = import ./live { inherit lib settingsScripts; };
    render = import ./render.nix {
      inherit lib;
      inherit (finalAttrs) live;
    };
    module = import ./module.nix {
      inherit lib;
      inherit (finalAttrs) render isSetting;
    };
    read = import ./read.nix {
      inherit lib settingsScripts;
      inherit (finalAttrs) module render;
    };
  }
)
