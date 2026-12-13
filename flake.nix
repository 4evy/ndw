{
  outputs =
    inputs:
    let
      lib = inputs.nixpkgs.lib.extend (
        self: _: {
          darwin =
            import ./lib {
              lib = self;
              inherit settingsScripts;
            }
            // {
              runTest = import ./lib/testing {
                lib = self;
                inherit pkgs;
              };
              system = import ./lib/system.nix {
                lib = self;
                inherit (inputs) determinate nixpkgs;
                revision = inputs.self.rev or inputs.self.dirtyRev or null;
              };
            };
        }
      );
      pkgs = import inputs.nixpkgs { system = "aarch64-darwin"; };
      settingsScripts = pkgs.callPackage ./lib/settings/scripts.nix { };
      darwin = pkgs.callPackage ./rebuild { inherit lib; };
      settingsTools = pkgs.callPackage ./lib/settings/tools.nix {
        inherit lib;
        settingsRoot = inputs.self;
      };
    in
    {
      lib = {
        inherit (lib) darwin;
        darwinSystem = import ./lib/darwin-system.nix { inherit lib; };
      };
      flakeModules.default = ./lib/flake-module.nix;
      templates.default = {
        path = ./docs/examples/flake;
        description = "Minimal ndw configuration for an Apple silicon Mac";
        welcomeText = ''
          Replace your-username in flake.nix with the output of id -un.
          Run nix run github:4evy/ndw -- check --flake .#mac before switching.
        '';
      };
      overlays.default = _: prev: {
        darwin-rebuild = prev.callPackage ./rebuild { inherit lib; };
      };
      packages.aarch64-darwin = {
        inherit darwin;
        default = darwin;
        test-vm = import ./tests/native/vm.nix { inherit lib; };
        test-settings = import ./tests/native/settings.nix {
          inherit lib pkgs;
          tools = settingsTools;
        };
        darwin-rebuild = darwin;
        darwin-settings = settingsTools;
        darwin-settings-scripts = settingsScripts;
      };
      checks.aarch64-darwin = import ./tests {
        inherit lib pkgs;
        inherit (inputs.self) flakeModules overlays;
        inherit (inputs.self.lib) darwinSystem;
        packages = inputs.self.packages.aarch64-darwin;
      };
      apps.aarch64-darwin =
        lib.attrsets.genAttrs [ "settings-current" "settings-capture" "settings-apply" ]
          (name: {
            type = "app";
            program = "${settingsTools}/bin/darwin-${name}";
          });
      formatter.aarch64-darwin = pkgs.nixfmt;
    };

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.determinate.url = "github:DeterminateSystems/determinate/v3.25.0";

  description = "Darwin activation, shells, and launchd";
}
