{ lib, moduleLocation, ... }:
let
  configurations = lib.options.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
    description = "Darwin system configurations.";
  };
  modules =
    output:
    lib.options.mkOption {
      type = lib.types.lazyAttrsOf lib.types.deferredModule;
      default = { };
      description = "Reusable modules for Darwin configurations.";
      apply = lib.attrsets.mapAttrs (
        name: value: {
          _class = "darwin";
          _file = "${lib.toString moduleLocation}#${output}.${name}";
          imports = [ value ];
        }
      );
    };
in
{
  options.flake = {
    darwin = lib.options.mkOption {
      type = lib.types.submodule {
        # Preserve other outputs that flakes already keep under darwin
        freeformType = lib.types.lazyAttrsOf lib.types.raw;
        options = {
          inherit configurations;
          modules = modules "darwin.modules";
        };
      };
      default = { };
      description = "Darwin configurations and reusable modules.";
    };
    darwinConfigurations = configurations;
    darwinModules = modules "darwinModules";
  };
}
