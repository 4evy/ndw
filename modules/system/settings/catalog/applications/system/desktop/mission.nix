{ lib, settingsLib, ... }:
let
  page = settingsLib.systemPage [
    "Desktop & Dock"
    "Mission Control"
  ] "com.apple.settings.desktopAndDock";
  inherit (page) setting toggle;

  inherit (settingsLib)
    user
    global
    bool
    enum
    inverted
    restarts
    activatesShortcuts
    ops
    shortcuts
    ;

  hotKeys = user "com.apple.symbolichotkeys" "AppleSymbolicHotKeys";

  shift = shortcuts.modifiers."⇧".flag;
  modifierMasks = lib.attrsets.mapAttrs (_: modifier: modifier.flag) shortcuts.modifiers;
  functionKey = shortcuts.functionFlag;
  keyCodes = lib.attrsets.mapAttrs (_: key: key.code) (
    lib.attrsets.getAttrs (
      (lib.lists.genList (i: "F${lib.toString (i + 1)}") 13) ++ arrows
    ) shortcuts.namedKeys
  );
  arrows = [
    "←"
    "→"
    "↓"
    "↑"
  ];
  modifierKeys = {
    "Left Control" = 1;
    "Left Shift" = 2;
    "Right Shift" = 4;
    "Left Command" = 8;
    "Right Command" = 16;
    "Left Option" = 32;
    "Right Option" = 64;
    "Right Control" = 8192;
    fn = functionKey;
  };

  modifierCombinations = lib.lists.foldr (
    glyph: rest: rest ++ lib.lists.map (combination: [ glyph ] ++ combination) rest
  ) [ [ ] ] (lib.lists.reverseList (lib.attrsets.attrNames modifierMasks));
  ordered =
    combination: lib.lists.filter (glyph: lib.lists.elem glyph combination) shortcuts.glyphOrder;

  off = {
    enabled = false;
  };
  standard = parameters: {
    enabled = true;
    value = {
      type = "standard";
      inherit parameters;
    };
  };
  modifier = mask: {
    enabled = true;
    value = {
      type = "modifier";
      parameters = [
        mask
        mask
      ];
    };
  };

  entries =
    ids: choice:
    let
      keyEntries = key: shifted: {
        ${lib.toString ids.key} = key;
        ${lib.toString ids.keyShifted} = shifted;
      };
      modifierEntries = plain: shifted: {
        ${lib.toString ids.modifier} = plain;
        ${lib.toString ids.modifierShifted} = shifted;
      };
    in
    if choice == "-" then
      keyEntries off off // modifierEntries off off
    else if modifierKeys ? ${choice} then
      keyEntries off off
      // modifierEntries (modifier modifierKeys.${choice}) (
        modifier (lib.trivial.bitOr modifierKeys.${choice} shift)
      )
    else if lib.strings.hasPrefix "fn F" choice then
      let
        key = lib.strings.removePrefix "fn " choice;
      in
      keyEntries
        (standard [
          65535
          keyCodes.${key}
          functionKey
        ])
        (standard [
          65535
          keyCodes.${key}
          (functionKey + shift)
        ])
      // modifierEntries off off
    else
      let
        inherit (shortcuts.parse choice) modifiers key;
        mask = shortcuts.modifierMask modifiers + (if lib.lists.elem key arrows then functionKey else 0);
      in
      keyEntries
        (standard [
          65535
          keyCodes.${key}
          mask
        ])
        (standard [
          65535
          keyCodes.${key}
          (lib.trivial.bitOr mask shift)
        ])
      // modifierEntries off off;

  functionKeys = lib.lists.filter (key: lib.strings.hasPrefix "F" key) (
    lib.attrsets.attrNames keyCodes
  );

  # macOS sets Show Desktop to fn F11, which System Settings shows as F11
  choices = [
    "-"
  ]
  ++ lib.attrsets.attrNames modifierKeys
  ++ lib.lists.map (key: "fn ${key}") functionKeys
  ++ lib.lists.concatMap (
    key:
    lib.lists.map (
      combination: lib.strings.concatStrings (ordered combination) + key
    ) modifierCombinations
  ) (lib.attrsets.attrNames keyCodes);

  shortcut =
    { ui, ids }:
    setting {
      ui = [
        "Shortcuts…"
        ui
      ];
      description = ''
        Shortcut as shown in System Settings, a modifier alone, or
        `"-"` to disable.
      '';
      storage = hotKeys;
      value =
        enum (
          lib.attrsets.genAttrs choices (choice: {
            value = entries ids choice;
          })
        )
        // {
          encode = keys: choice: [ (ops.mergeDict keys.value (entries ids choice)) ];
        };
      # unset would delete every keyboard shortcut on the Mac
      canUnset = false;
      behaviors = [ activatesShortcuts ];
      verify = {
        open = [ "Shortcuts…" ];
        expect = {
          "⌥F1" = {
            "AXPopUpButton:${ui}" = "⌥ F1";
          };
          "⌃F2" = {
            "AXPopUpButton:${ui}" = "⌃ F2";
          };
        };
      };
    };

  switchCheckbox = settingsLib.checkbox switch;
  switch = args: toggle ({ click = true; } // args);

  dockSwitchCheckbox = settingsLib.checkbox dockSwitch;
  dockSwitch = settingsLib.sectionWith switch {
    behaviors = [ (restarts "Dock") ];
  };
in
{
  automaticallyRearrangeSpacesBasedOnMostRecentUse =
    dockSwitchCheckbox "Automatically rearrange Spaces based on most recent use"
      (user "com.apple.dock" "mru-spaces")
      "auto-reorder-spaces";

  whenSwitchingToAnApplicationSwitchToAspaceWithOpenWindowsForTheApplication = switchCheckbox [
    "When switching to an application, switch to a Space with open windows for the application"
  ] (global "AppleSpacesSwitchOnActivate") "switch-space-on-active";

  groupWindowsByApplication =
    dockSwitchCheckbox "Group windows by application" (user "com.apple.dock" "expose-group-apps")
      "group-windows-by-application";

  displaysHaveSeparateSpaces = switch {
    ui = "Displays have separate Spaces";
    description = "Log out and back in to apply this change.";
    storage = user "com.apple.spaces" "spans-displays";
    value = inverted bool;
    control = "displays-have-separate-spaces";
  };

  dragWindowsToTopOfScreenToEnterMissionControl =
    dockSwitchCheckbox "Drag windows to top of screen to enter Mission Control"
      (user "com.apple.dock" "enterMissionControlByTopWindowDrag")
      "enter-mission-control-by-top-window-drag";

  shortcuts = {
    missionControl = shortcut {
      ui = "Mission Control";
      ids = {
        key = 32;
        keyShifted = 34;
        modifier = 44;
        modifierShifted = 46;
      };
    };

    # System Settings writes this one's Shift entries over Mission Control's
    # (34 and 46), so these are the ones macOS uses
    applicationWindows = shortcut {
      ui = "Application windows";
      ids = {
        key = 33;
        keyShifted = 35;
        modifier = 45;
        modifierShifted = 47;
      };
    };

    showDesktop = shortcut {
      ui = "Show Desktop";
      ids = {
        key = 36;
        keyShifted = 37;
        modifier = 48;
        modifierShifted = 49;
      };
    };
  };
}
