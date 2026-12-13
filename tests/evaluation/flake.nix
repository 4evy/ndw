{
  lib,
  pkgs,
  evaluate,
  darwinSystem,
  flakeModules,
  overlays,
  packages,
  throws,
  rejects,
}:
let
  starter = (import ../../docs/examples/flake/flake.nix).outputs {
    ndw.lib = lib;
    self.dirtyRev = "fixture-dirty";
  };
  inspect = import ../../rebuild/option.nix;
  outputs =
    (lib.evalModules {
      specialArgs.moduleLocation = "fixture";
      modules = [
        flakeModules.default
        {
          flake = {
            darwin = {
              configurations.current = "new";
              configurations.unused = throw "forced unrelated configuration";
              custom = 42;
              modules.example.system.label = "modern";
            };
            darwinConfigurations.legacy = "old";
            darwinModules.example.system.label = "legacy";
          };
        }
      ];
    }).config.flake;
  legacy = darwinSystem {
    inherit pkgs;
    modules = [
      {
        system.primaryUser = "alice";
        programs.zsh.histSize = 421;
      }
    ];
  };
  extended = legacy.extend.modules {
    specialArgs.testLabel = "extended";
    modules = [ ({ testLabel, ... }: { system.label = testLabel; }) ];
  };
in
{
  inspectOptions =
    let
      inherit (starter.darwin.configurations.mac.options.programs) zsh;
      enabled = inspect zsh.enable;
      package = inspect zsh.package;
    in
    lib.lists.elem "enable" (inspect zsh).children
    && enabled.value
    && !enabled.default
    && enabled.declarations != [ ]
    && package.defaultText == "pkgs.zsh"
    && lib.attrsets.isDerivation package.value;
  starterFlake =
    let
      mac = starter.darwin.configurations.mac;
    in
    mac.config.system.primary.user == "your-username"
    && mac.config.system.configuration.revision == "fixture-dirty"
    && mac.config.programs.zsh.enable
    && mac.system.drvPath != "";
  flakeOutputs =
    outputs.darwin.configurations.current == "new"
    && outputs.darwinConfigurations.legacy == "old"
    && outputs.darwin.custom == 42;
  flakeImports =
    outputs.darwin.modules.example._file == "fixture#darwin.modules.example"
    && outputs.darwin.modules.example._class == "darwin"
    && (evaluate outputs.darwin.modules.example).config.system.label == "modern"
    && (evaluate outputs.darwinModules.example).config.system.label == "legacy";
  overlay = (pkgs.extend overlays.default).darwin-rebuild.drvPath == packages.darwin.drvPath;
  legacyShells =
    legacy.config.programs.bash.enable
    && legacy.config.programs.zsh.enable
    && legacy.config.programs.zsh.history.size == 421
    && legacy.config.system.primary.user == "alice";
  extension =
    extended.config.system.label == "extended"
    && extended.pkgs.path == pkgs.path
    && legacy.config.system.label == "darwin";
  reservedArguments = throws (legacy.extendModules { specialArgs.pkgs = pkgs; }).config.system.label;
  platform =
    throws
      (darwinSystem {
        modules = [ ];
        system = "x86_64-darwin";
      }).config.system.label;
  externalPackages = rejects { nixpkgs.config.allowUnfree = true; } "external package set";
}
