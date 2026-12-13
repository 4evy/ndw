{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.system;
in
{
  options = {
    system = {
      build = lib.options.mkOption {
        type = lib.types.lazyAttrsOf lib.types.unspecified;
        default = { };
        internal = true;
      };
      label = mkDefaultOption lib.types.str "darwin" "Name of the system build in the Nix store.";
      revision = lib.darwin.options.mkNullableOption lib.types.str "Source revision of ndw.";
      configuration.revision = lib.darwin.options.mkNullableOption lib.types.str "Source revision of your configuration flake.";
      stateVersion =
        mkDefaultOption lib.types.ints.positive 7
          "Legacy state version for imported modules and system metadata.";
      primary.user =
        lib.darwin.options.mkNullableOption lib.darwin.types.accountName "Existing account for user preferences and launch agents."
        // {
          apply = _: cfg.primaryUser;
        };
      primaryUser = lib.options.mkOption {
        inherit (options.system.primary.user) type;
        description = "Alias of {option}`system.primary.user`.";
      };
      profile =
        mkDefaultOption lib.types.path "/nix/var/nix/profiles/system"
          "Profile path for storing system generations.";
    };
  };
  config = {
    # Merge at the legacy name so primary.user can override a module's
    # mkDefault (throw ...) before the alias forces that fallback
    system.primaryUser = lib.modules.mkAliasAndWrapDefsWithPriority lib.trivial.id options.system.primary.user;
    environment.system.packages = lib.attrsets.attrValues {
      darwin = pkgs.callPackage ../../rebuild {
        inherit lib;
        inherit (cfg) profile;
        nixPath = lib.strings.makeBinPath config.environment.profiles;
      };
    };
    system.build.toplevel = lib.asserts.checkAssertWarn config.assertions config.warnings (
      pkgs.linkFarm cfg.label {
        sw = cfg.build.environment;
        Applications = "${cfg.build.applications}/Applications";
        Fonts = cfg.build.fonts;
        "applications.json" = cfg.build.applicationManifest;
        etc = cfg.build.files;
        launchd = cfg.build.launchd;
        activate = lib.meta.getExe cfg.build.activation;
        "files.json" = cfg.build.manifest;
        "metadata.json" = (pkgs.formats.json { }).generate "metadata.json" {
          inherit (cfg) label revision stateVersion;
          configuration = cfg.configuration.revision;
          nixpkgs = config.nixpkgs.source.rev or null;
        };
      }
    );
  };
}
