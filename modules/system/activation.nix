{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.system.activation;
  entries = lib.attrsets.mapAttrsToList (name: step: step // { inherit name; }) cfg.steps;
  missing = lib.lists.concatMap (
    step:
    lib.lists.map (dependency: "${step.name} -> ${dependency}") (
      lib.lists.filter (dependency: !lib.attrsets.hasAttr dependency cfg.steps) step.deps
    )
  ) entries;
  self = lib.lists.map (step: step.name) (
    lib.lists.filter (step: lib.lists.elem step.name step.deps) entries
  );
  sorted = lib.lists.toposort (a: b: lib.lists.elem a.name b.deps) entries;
  ordered =
    if missing != [ ] then
      throw "Unknown activation dependencies: ${lib.strings.concatStringsSep ", " missing}"
    else if self != [ ] then
      throw "Activation steps depend on themselves: ${lib.strings.concatStringsSep ", " self}"
    else
      sorted.result or (throw "Activation dependency cycle: ${
        lib.strings.concatMapStringsSep " -> " (step: step.name) sorted.cycle
      }");
  bootSteps = lib.lists.filter (step: step.on.boot) ordered;
  render =
    field: phase: steps:
    lib.strings.concatMapStringsSep "\n" (step: ''
      activation_stage=${lib.strings.escapeShellArg "${phase} step ${step.name}"}
      ${step.${field}}
    '') (lib.lists.filter (step: step.${field} != "") steps);
  history = import ./activation/history.nix { inherit lib; };
  preflight = steps: ''
    activation_stage='loading activation functions'
    ${lib.strings.concatMapStringsSep "\n" (step: step.functions) steps}
    ${history.render steps}
    ${render "checks" "checking" steps}
  '';
  legacyHooks = config.system.activationScripts;
  paths = import ./activation/paths.nix;
  runner =
    lib.strings.replaceStrings
      [ "# @boot-preflight@" "# @preflight@" "# @prepare@" "# @boot-apply@" "# @apply@" ]
      [
        (preflight bootSteps)
        (preflight ordered)
        (render "prepare" "probing" ordered)
        (render "text" "restoring" bootSteps)
        (
          lib.strings.optionalString
            (lib.lists.any (hook: hook.text != "") (lib.attrsets.attrValues legacyHooks))
            ''
              # shellcheck disable=SC2034
              systemConfig=$system
            ''
          + lib.strings.optionalString (legacyHooks.preActivation.text != "") ''
            activation_stage='running preActivation'
            ${legacyHooks.preActivation.text}
          ''
          + render "text" "applying" ordered
        )
      ]
      (lib.trivial.readFile ./activation/activate.sh);
in
{
  imports = [
    ./activation/run.nix
    (lib.modules.mkAliasOptionModule
      [ "system" "activationScripts" "postActivation" "text" ]
      [ "system" "activation" "content" ]
    )
  ];
  options.system.activationScripts = {
    preActivation.text =
      mkDefaultOption lib.types.lines ""
        "Legacy root hook between preflight checks and activation steps.";
    users.text =
      mkDefaultOption lib.types.lines ""
        "Legacy root hook between account creation and app installation.";
    applications.text =
      mkDefaultOption lib.types.lines ""
        "Legacy root hook between app installation and launchd job loading.";
  };
  options.system.activation = {
    runtimeInputs =
      mkDefaultOption (lib.types.listOf lib.types.package) [ ]
        "Packages to add to the activation shell’s `PATH`.";
    functions =
      mkDefaultOption lib.types.lines ""
        "Shell functions available during checks and activation.";
    checks = mkDefaultOption lib.types.lines "" "Read-only checks to run before activation.";
    content =
      mkDefaultOption lib.types.lines ""
        "Commands to run after the core steps, ordered with `lib.modules.mkOrder`.";
    steps = mkDefaultOption (lib.types.attrsOf (
      lib.types.submodule {
        options = {
          history = history.option;
          on.boot =
            mkDefaultOption lib.types.bool false
              "Replay this step and its boot-enabled dependencies during boot recovery.";
          runtimeInputs =
            mkDefaultOption (lib.types.listOf lib.types.package) [ ]
              "Packages this step needs for checks and activation.";
          deps = mkDefaultOption (lib.types.listOf lib.types.str) [ ] "Names of steps that must run first.";
          functions = mkDefaultOption lib.types.lines "" "Shell functions this step defines.";
          checks = mkDefaultOption lib.types.lines "" "Read-only checks to run before activation.";
          prepare =
            mkDefaultOption lib.types.lines ""
              "Nondestructive permission probes to run only during a switch.";
          text = mkDefaultOption lib.types.lines "" "Commands to apply this step safely on repeated runs.";
        };
      }
    )) { } "Named activation steps to run in dependency order.";
  };
  config = {
    assertions = lib.lists.map (step: {
      assertion = lib.lists.all (dependency: cfg.steps.${dependency}.on.boot) step.deps;
      message = "Boot activation step ${step.name} depends on a step that does not run at boot";
    }) bootSteps;
    system.activation.steps = {
      legacy-users = {
        deps = [ "users" ];
        inherit (legacyHooks.users) text;
      };
      applications.deps = [ "legacy-users" ];
      legacy-applications = {
        deps = [ "applications" ];
        inherit (legacyHooks.applications) text;
      };
      launchd.deps = [ "legacy-applications" ];
      extra = {
        deps = [ "launchd" ];
        inherit (cfg) functions checks;
        text = cfg.content;
      };
    };
    system.build.activation =
      (pkgs.writeShellApplication {
        name = "activate";
        runtimeInputs = lib.lists.unique (
          lib.attrsets.attrValues { inherit (pkgs) coreutils flock; }
          ++ cfg.runtimeInputs
          ++ lib.lists.concatMap (step: step.runtimeInputs) ordered
        );
        runtimeEnv = {
          PATH = "/nix/var/nix/profiles/default/bin:/usr/bin:/bin:/usr/sbin:/sbin";
          USER = "root";
          LOGNAME = "root";
          HOME = "/var/root";
          MAIL = "/var/mail/root";
          SHELL = lib.meta.getExe pkgs.bash;
          LANG = "C";
          LC_CTYPE = "UTF-8";
          NIX_REMOTE = "daemon";
        };
        excludeShellChecks = [
          "SC2016"
          "SC1112"
        ];
        text =
          lib.strings.toShellVars {
            activation_default_profile = config.system.profile;
            activation_state = paths.state;
            activation_lock = paths.lock;
          }
          + "\n"
          + ''
            activation_nix_path=${lib.darwin.shell.doubleQuote (lib.strings.makeBinPath config.environment.profiles)}
          ''
          + lib.trivial.readFile ./activation/profile.sh
          + lib.trivial.readFile ./activation/recovery.sh
          + runner;
      }).overrideAttrs
        (previous: {
          # Clear startup variables before Bash can read BASH_ENV or SHELLOPTS
          # Invoke this executable directly. Running it through another shell
          # bypasses the shebang and that shell's startup cannot be isolated
          # here
          text =
            lib.strings.replaceStrings
              [ "#!${pkgs.runtimeShell}" ]
              [ "#!/usr/bin/env -i ${pkgs.runtimeShell}\n# shellcheck shell=bash\n# shellcheck disable=SC2096" ]
              previous.text;
        });
  };
}
