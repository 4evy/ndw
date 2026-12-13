{
  lib,
  throws,
  rejects,
}:
let
  inherit (lib.darwin) defaults settings;
  sample = settings.setting {
    ui = [ "Test" ];
    storage = settings.user "org.ndw.test" "flag";
    value = settings.bool;
  };
  conflict = settings.module.standalone {
    tree = {
      a = sample;
      b = sample;
    };
    values = {
      a = true;
      b = false;
    };
  };
  snapshot = lib.importJSON ../../modules/system/settings/defaults/26A428.json;
  command = builtins.head (
    defaults.commands { currentHost = true; } {
      test = {
        skip = null;
        value = {
          nested = [
            true
            null
            "<&>"
          ];
          _module = "omit";
        };
      };
    }
  );
in
{
  defaultsArguments =
    lib.take 5 command == [
      "/usr/bin/defaults"
      "-currentHost"
      "write"
      "test"
      "value"
    ]
    && lib.hasInfix "&lt;&amp;&gt;" (lib.last command)
    && !lib.hasInfix "omit" (lib.last command);
  defaultsDomain = throws (defaults.commands { } { "-app".flag = true; });
  userDefaultsOwner = rejects {
    system.defaults.CustomUserPreferences.example.flag = true;
  } "configure user defaults";
  preferencesConflict = rejects {
    system.primary.user = "alice";
    system.defaults.CustomUserPreferences.NSGlobalDomain.AppleShowAllExtensions = false;
    system.settings.applications.finder.settings.advanced.showAllFilenameExtensions = true;
  } "either system.settings";
  settingsConflict = conflict.user.assertions != [ ] && conflict.system.plan == [ ];
  settingsUnset = lib.hasInfix "delete" (
    settings.commandFor "applications.finder.settings.advanced.showAllFilenameExtensions" "unset"
  );
  shortcuts =
    with settings.shortcuts;
    hotKeyParameters "⌘⇧S" == [
      115
      1
      1179648
    ]
    && fromHotKey (hotKeyParameters "⌘⇧S") == "⇧⌘S"
    && fromKeyEquivalent (keyEquivalent "⌘⇧S") == "⇧⌘S"
    && !isShortcut "⌘Unknown";
}
// lib.mapAttrs' (
  name: value:
  let
    entry = lib.getAttrFromPath (lib.splitString "." name) settings.catalog;
  in
  lib.nameValuePair "snapshot.${name}" (
    entry.option.type.check value && builtins.deepSeq (entry.plan value) true
  )
) snapshot
