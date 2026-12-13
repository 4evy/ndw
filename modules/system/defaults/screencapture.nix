{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) types;
  inherit (lib.modules) mkIf;
  inherit (lib.strings) hasPrefix;
  inherit (lib.darwin.options) mkNullableOption;
  location = config.system.defaults.screencapture.location;
  user = config.system.primary.user;
  prepareDirectory = pkgs.writeShellApplication {
    name = "prepare-screencapture-directory";
    runtimeInputs = lib.attrsets.attrValues { inherit (pkgs) coreutils; };
    excludeShellChecks = [ "SC2016" ];
    text = ''
      # Resolve the home shorthand after sudo sets HOME for the primary user
      # Other shell syntax stays literal, including dollar signs in filenames
      mkdir --parents -- ${
        if location == "~" then
          ''"$HOME"''
        else if hasPrefix "~/" location then
          ''"$HOME"/${lib.strings.escapeShellArg (lib.strings.removePrefix "~/" location)}''
        else
          lib.strings.escapeShellArg location
      }
    '';
  };
in

{
  options.system.defaults.screencapture = {
    location =
      mkNullableOption
        (
          types.addCheck types.str (value: hasPrefix "/" value || value == "~" || hasPrefix "~/" value)
          // {
            description = "absolute path or a home-relative path starting with ~/";
          }
        )
        ''
          Directory for new screenshots, absolute or relative to the
          primary user’s home with `~/`.
        '';

    type = mkNullableOption types.str "Image format for saved screenshots.";

    disable-shadow = mkNullableOption types.bool "Omit window shadows from screenshots.";

    include-date = mkNullableOption types.bool "Include the date and time in screenshot filenames.";

    save-selections = mkNullableOption types.bool "Reuse the last screenshot selection.";

    show-thumbnail = mkNullableOption types.bool "Show a thumbnail before saving each screenshot.";

    target = mkNullableOption (types.enum [
      "file"
      "clipboard"
      "preview"
      "mail"
      "messages"
    ]) "Screenshot destination, with `file` saving to `location`.";
  };

  config = mkIf (location != null && user != null) {
    system.activation.steps = {
      screencapture = {
        deps = [ "users" ];
        text = lib.darwin.shell.asUser user [ (lib.meta.getExe prepareDirectory) ];
      };
      userDefaults.deps = [ "screencapture" ];
    };
  };
}
