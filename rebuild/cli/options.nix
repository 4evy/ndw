{
  lib,
  actions,
  nhMode,
}:
let
  buildActions = lib.attrsets.attrNames (lib.attrsets.filterAttrs (_: action: action.build) actions);
  flakeActions = buildActions ++ [ "repl" ] ++ lib.lists.optional (!nhMode) "option";
in
lib.attrsets.optionalAttrs (!nhMode) {
  json = {
    variable = "json";
    description = "print option or version information as JSON";
    actions = [
      "option"
      "version"
    ];
  };
}
// lib.attrsets.optionalAttrs nhMode {
  elevation-strategy = {
    variable = "elevation";
    short = "-e";
    argument = "auto|sudo|none";
    description = "use system sudo or disable elevation";
    actions = lib.attrsets.attrNames actions;
  };
}
// {
  hostname = {
    variable = "hostname";
    short = "-H";
    argument = "NAME";
    description = "select a host instead of using LocalHostName";
    actions = flakeActions;
  };
  ask = {
    variable = "ask";
    short = "-a";
    description = "confirm before activating a switch or rollback";
    actions = [
      "switch"
      "rollback"
    ];
  };
  diff = {
    variable = "diff";
    short = "-d";
    argument = "auto|always|never";
    description = "compare closures before activation";
    actions = buildActions ++ [ "rollback" ];
  };
  dry = {
    variable = "preview";
    short = "-n";
    description = "build and show changes without activating";
    actions = buildActions ++ [ "rollback" ];
  };
  flake = {
    variable = "flake";
    argument = "URI#NAME";
    description = "configuration flake and name";
    actions = flakeActions;
  };
  store-path = {
    variable = "store_path";
    argument = "PATH";
    description = "check or switch to a trusted local system (e.g. ./result) without rebuilding";
    actions = lib.attrsets.attrNames (
      lib.attrsets.filterAttrs (_: action: action.rooted or false) actions
    );
  };
  profile = {
    variable = "profile_path";
    argument = "PATH";
    description = "system profile for generations, repair, rollback, or switch";
    actions = [
      "generations"
      "repair"
      "rollback"
      "switch"
    ];
  };
  profile-name = {
    variable = "profile_name";
    argument = "NAME";
    short = "-p";
    description = "named system profile";
    actions = [
      "generations"
      "rollback"
      "switch"
    ];
  };
  generation = {
    variable = "generation";
    argument = "N";
    description = "generation to select with rollback";
    actions = [ "rollback" ];
  };
  dry-run = {
    variable = "dry";
    description = "show a build without activating";
    actions = buildActions;
  };
}
