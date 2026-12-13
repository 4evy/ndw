{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
  cfg = config.programs.nh;
  paths = import ../system/activation/paths.nix;
  wrapped = pkgs.callPackage ./wrapper.nix {
    inherit lib;
    inherit (cfg) package;
    inherit (config.system) profile;
    nixPath = lib.strings.makeBinPath config.environment.profiles;
  };
  launchdOptions = import ../launchd/options.nix {
    inherit lib;
    plistType = (pkgs.formats.plist { }).type;
  };
  nixBin =
    if config.determinateNix.enable then
      "${config.determinateNix.package}/bin"
    else
      "/nix/var/nix/profiles/default/bin";
in
{
  options.programs.nh = {
    enable = lib.options.mkEnableOption "the nh command-line helper for Nix";
    package = lib.options.mkPackageOption pkgs "nh" { };
    flake = mkNullableOption lib.types.nonEmptyStr "Fallback flake for nh commands, exported as `NH_FLAKE`.";
    darwinFlake = mkNullableOption lib.types.nonEmptyStr "Default flake for `nh darwin`, overriding `NH_FLAKE`.";
    clean = {
      enable = lib.options.mkEnableOption "scheduled system generation cleanup and Nix garbage collection";
      interval = mkDefaultOption launchdOptions.options.StartCalendarInterval.type [
        {
          Weekday = 7;
          Hour = 3;
          Minute = 15;
        }
      ] "Calendar schedule for system profile cleanup.";
      keep.count =
        mkDefaultOption lib.types.ints.positive 5
          "Minimum number of recent generations to keep alongside the selected one.";
      keep.since =
        mkDefaultOption lib.types.nonEmptyStr "7d"
          "Keep all generations within this age even if they exceed `keep.count`.";
    };
  };

  config = lib.modules.mkMerge [
    (lib.modules.mkIf cfg.enable {
      environment.system.packages = [ wrapped ];
      # User profiles precede the system in PATH and may contain a stock nh
      environment.shell.aliases.nh = lib.modules.mkDefault "/run/current-system/sw/bin/nh";
      environment.variables = {
        NH_FLAKE = lib.modules.mkIf (cfg.flake != null) cfg.flake;
        NH_DARWIN_FLAKE = lib.modules.mkIf (cfg.darwinFlake != null) cfg.darwinFlake;
      };
    })
    (lib.modules.mkIf cfg.clean.enable {
      assertions = [
        {
          assertion = lib.strings.versionAtLeast (lib.strings.getVersion cfg.package) "4.5.0";
          message = "programs.nh.clean requires nh 4.5.0 or newer to preserve the selected generation.";
        }
      ];
      launchd.daemons.nh-clean = {
        enable = true;
        environment.variables = {
          HOME = "/var/root";
          NH_ASK = "0";
          PATH = "${nixBin}:/usr/bin:/bin:/usr/sbin:/sbin";
        };
        script = ''
          # Serialize generation pruning with ndw activation, not store GC
          ${lib.meta.getExe pkgs.flock} --exclusive ${lib.strings.escapeShellArg paths.lock} \
            ${lib.strings.escapeShellArgs [
              (lib.meta.getExe cfg.package)
              "clean"
              "profile"
              "--no-gc"
              "--keep"
              (lib.toString cfg.clean.keep.count)
              "--keep-since"
              cfg.clean.keep.since
              "--"
              (lib.toString config.system.profile)
            ]}
          exec nix --extra-experimental-features nix-command store gc
        '';
        config = {
          StartCalendarInterval = lib.modules.mkDefault cfg.clean.interval;
          StandardErrorPath = "/var/log/nh-clean.log";
        };
      };
    })
  ];
}
