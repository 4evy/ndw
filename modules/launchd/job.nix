# Job interface adapted from Home Manager's launchd module
{
  lib,
  pkgs,
  labelPrefix,
  environmentType,
  normalizeEnvironment,
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  plist = pkgs.formats.plist { };
  native = import ./options.nix {
    inherit lib;
    plistType = plist.type;
  };
in
{ name, config, ... }:
let
  environment =
    normalizeEnvironment (lib.attrsets.removeAttrs config.environment [ "variables" ])
    // config.environment.variables;
  commandArgs = text: [
    "/bin/sh"
    "-c"
    "exec ${text}"
  ];
  commandPrefix = commandArgs config.command;
  forwardArguments =
    args:
    if
      config.command == ""
      || config.script != ""
      || args == null
      || !lib.lists.hasPrefix commandPrefix args
      || args == commandPrefix
    then
      # Preserve native overrides and commands with here-documents
      args
    else
      let
        text = lib.fixedPoints.converge (lib.strings.removeSuffix "\n") "${config.command}";
      in
      assert lib.asserts.assertMsg (
        lib.strings.trim text != "" && !lib.strings.hasInfix "\n" text
      ) "Use script for ${name} to pass ProgramArguments to a multiline command";
      # sh -c consumes the first argument as $0. Keep the rest out of
      # the shell source, including empty strings and quoted values
      commandArgs ''${text} "$@"''
      ++ [ "/bin/sh" ]
      ++ lib.lists.drop (lib.lists.length commandPrefix) args;
in
{
  imports = [
    (lib.modules.mkAliasOptionModule [ "serviceConfig" ] [ "config" ])
  ];
  options = {
    enable = mkDefaultOption lib.types.bool (
      config.config.Program != null
      || (config.config.ProgramArguments != null && config.config.ProgramArguments != [ ])
    ) "Install this job (enabled by default for jobs with a command).";
    load.on.activation =
      mkDefaultOption lib.types.bool true
        "Load the job during activation instead of waiting for boot or login.";
    domain = mkDefaultOption (lib.types.enum [
      "gui"
      "user"
    ]) "gui" "launchd domain for the user agent.";
    wait.for.store =
      mkDefaultOption lib.types.bool true
        "Wait for the Nix store to mount before starting the job.";
    launcher.name = lib.darwin.options.mkNullableOption lib.types.str "Launcher display name when `wait.for.store` is off.";
    launcher.enable =
      mkDefaultOption lib.types.bool true
        "Run the command through the launcher in the Nix store.";
    known.sources =
      mkDefaultOption (lib.types.listOf lib.types.path) [ ]
        "Equivalent plists ndw can adopt and restore if replacement fails.";
    on.remove.restore = lib.darwin.options.mkNullableOption lib.types.path "Plist with the same label to restore when ndw removes this job.";
    restart.triggers =
      mkDefaultOption (lib.types.listOf lib.types.path) [ ]
        "Store paths that trigger a restart when they change.";
    launcher.shell = mkDefaultOption lib.types.str "/bin/sh" "Shell that runs the launcher.";
    script = mkDefaultOption lib.types.lines "" ''
      Shell script that receives extra `config.ProgramArguments`
      as positional arguments.
    '';
    command =
      mkDefaultOption (lib.types.either lib.types.str lib.types.path) ""
        "Legacy shell command for the job.";
    path = mkDefaultOption (lib.types.listOf (
      lib.types.either lib.types.package (lib.types.either lib.types.path lib.types.str)
    )) [ ] "Packages and directories to add to the job’s `PATH`.";
    environment = mkDefaultOption (lib.types.submodule {
      config._module.freeformType = environmentType;
      options.variables =
        mkDefaultOption environmentType { } "Variables to export to the job, joining lists with colons."
        // {
          apply = normalizeEnvironment;
        };
    }) { } "Job environment, with named values under `variables`.";
    config =
      mkDefaultOption (lib.types.submodule native) { } "Job properties from `launchd.plist(5)`."
      // {
        apply = value: value // { ProgramArguments = forwardArguments value.ProgramArguments; };
      };
    extra.config = lib.options.mkOption {
      type =
        (lib.types.addCheck (lib.types.attrsOf plist.type) (
          extra: lib.lists.all (key: !lib.attrsets.hasAttr key native.options) (lib.attrsets.attrNames extra)
        ))
        // {
          description = "additional launchd keys without a declared config option";
        };
      default = { };
      description = "Native plist keys that `config` doesn’t declare.";
    };
  };
  config.environment.variables.PATH = lib.modules.mkIf (config.path != [ ]) (
    lib.modules.mkDefault (
      lib.strings.concatMapStringsSep ":" (
        value: if lib.attrsets.isDerivation value then "${value}/bin" else lib.toString value
      ) config.path
    )
  );
  config.environment.variables.DARWIN_RESTART_TRIGGERS = lib.modules.mkIf (
    config.restart.triggers != [ ]
  ) (lib.strings.concatMapStringsSep ":" (path: "${path}") config.restart.triggers);
  config.config = {
    Label = lib.modules.mkDefault "${labelPrefix}.${name}";
    LimitLoadToSessionType = lib.modules.mkIf (config.domain == "user") (
      lib.modules.mkDefault "Background"
    );
    ProgramArguments = lib.modules.mkIf (config.script != "" || config.command != "") (
      lib.modules.mkBefore (
        if config.script != "" then
          [
            (lib.meta.getExe (
              pkgs.writeShellApplication {
                name = "job";
                text = config.script;
              }
            ))
          ]
        else
          commandPrefix
      )
    );
    EnvironmentVariables = lib.modules.mkIf (environment != { }) (
      lib.attrsets.mapAttrs (_: lib.modules.mkDefault) environment
    );
  };
}
