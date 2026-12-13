{
  config,
  lib,
  pkgs,
  determinate,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.determinateNix;
  t = lib.types;
  json = pkgs.formats.json { };
  daemonConfig = json.generate "determinate-config.json" cfg.determinateNixd;
  runtime =
    let
      nixBin = "${cfg.package}/bin";
      # The mount service must execute before /nix/store is available
      # Its copied executable has only Apple system library dependencies
      bootstrap = "/usr/local/libexec/darwin/${lib.filesystem.baseNameOf cfg.daemon.package}/determinate-nixd";
      bootstrapPath = lib.strings.unsafeDiscardStringContext bootstrap;
    in
    {
      inherit nixBin bootstrapPath;
      nixd = "${cfg.daemon.package}/bin/determinate-nixd";
      initArguments = [
        bootstrapPath
        "--nix-bin"
        (lib.strings.unsafeDiscardStringContext nixBin)
        "init"
      ];
      # Match the Developer ID in the installer’s designated requirement
      verifyNixd = lib.strings.escapeShellArgs [
        "/usr/bin/codesign"
        "--verify"
        "--strict"
        ''-R=anchor apple generic and identifier "systems.determinate.determinate-nixd" and certificate leaf[subject.OU] = "X3JQ4VPJZ6"''
      ];
    };
in
{
  imports = [
    (lib.modules.mkRenamedOptionModule [ "determinate-nix" ] [ "determinateNix" ])
    ./settings.nix
    ./nixd.nix
    ./builders.nix
    ./vm.nix
  ];

  options.nix = {
    enable =
      mkDefaultOption lib.types.bool cfg.enable
        "Manage Nix through `determinateNix.enable` for nix-darwin compatibility.";
    package = lib.options.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = if cfg.enable then cfg.package else null;
      readOnly = true;
      description = "Nix runtime exposed to imported modules.";
    };
  };

  options.determinateNix = {
    enable = lib.options.mkEnableOption "declarative upgrades and services for an installed Determinate Nix runtime";
    package =
      mkDefaultOption t.package determinate.inputs.nix.packages.aarch64-darwin.default
        "Determinate Nix runtime for this generation."
      // {
        defaultText = lib.options.literalExpression "determinate.inputs.nix.packages.aarch64-darwin.default";
      };
    shellCompletions.enable =
      mkDefaultOption t.bool true
        "Link the Nixd package’s Bash, Fish and Zsh completions into the system profile.";
    daemon.package =
      mkDefaultOption t.package determinate.packages.aarch64-darwin.default
        "Self-contained, Determinate-signed Nixd package for early boot."
      // {
        defaultText = lib.options.literalExpression "determinate.packages.aarch64-darwin.default";
      };
  };

  config = lib.modules.mkMerge [
    {
      assertions = [
        {
          assertion = config.nix.enable == cfg.enable;
          message = "Omit nix.enable or set it to match determinateNix.enable";
        }
      ];
      system.activation.steps = import ./readiness.nix {
        inherit
          lib
          pkgs
          cfg
          runtime
          ;
      };
    }
    (lib.modules.mkIf cfg.enable {
      environment.system.packages = lib.attrsets.attrValues {
        inherit (cfg) package;
        daemon =
          if cfg.shellCompletions.enable then
            cfg.daemon.package
          else
            pkgs.buildEnv {
              name = "determinate-nixd-bin";
              paths = [ cfg.daemon.package ];
              pathsToLink = [ "/bin" ];
            };
      };
      environment.paths.link = lib.lists.optional cfg.shellCompletions.enable "/share/fish/vendor_completions.d";
      environment.files = {
        "determinate/config.json".source = daemonConfig;
      };

      launchd.daemons = import ./daemons.nix {
        inherit
          lib
          config
          runtime
          daemonConfig
          ;
      };
      system.activation.steps = import ./bootstrap.nix {
        inherit
          lib
          pkgs
          cfg
          runtime
          ;
      };
    })
  ];
}
