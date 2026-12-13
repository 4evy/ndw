{
  lib,
  pkgs,
  darwinSystem,
  flakeModules,
  overlays,
  packages,
}:
let
  evaluate =
    module:
    lib.darwin.system {
      inherit pkgs;
      modules = [ module ];
    };
in
{
  evaluation = import ./evaluation {
    inherit
      lib
      pkgs
      evaluate
      darwinSystem
      flakeModules
      overlays
      packages
      ;
  };

  cli = import ./build/cli.nix {
    inherit lib pkgs;
    inherit (packages) darwin;
  };
  settings = import ./build/settings.nix {
    inherit lib pkgs;
    scripts = packages.darwin-settings-scripts;
  };
  system = import ./build/system.nix { inherit lib pkgs evaluate; };
  vm-driver = import ./build/vm-driver.nix {
    inherit lib pkgs;
    driver = packages.test-vm;
  };

  activation = import ./mock/activation.nix { inherit lib pkgs evaluate; };
  integration = import ./mock/integration.nix { inherit lib pkgs evaluate; };
  modules = import ./mock/modules.nix { inherit lib pkgs evaluate; };

  settings-tools = packages.darwin-settings;
  settings-scripts = packages.darwin-settings-scripts;
}
