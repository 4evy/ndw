{
  config,
  lib,
  pkgs,
  specialArgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.nixpkgs;
  # Match NixOS and Home Manager's Nixpkgs configuration merge semantics
  callConfig = value: if lib.trivial.isFunction value then value { inherit lib pkgs; } else value;
  mergeConfig =
    lhs: rhs:
    lib.attrsets.recursiveUpdate lhs rhs
    // lib.attrsets.optionalAttrs (lhs ? allowUnfreePackages) {
      allowUnfreePackages = lhs.allowUnfreePackages ++ (rhs.allowUnfreePackages or [ ]);
    }
    //
      lib.attrsets.genAttrs
        (lib.lists.filter (name: lib.attrsets.hasAttr name lhs) [
          "packageOverrides"
          "perlPackageOverrides"
        ])
        (
          name: packages:
          let
            call = value: if lib.trivial.isFunction value then value packages else value;
          in
          call lhs.${name} // call (rhs.${name} or { })
        );
  configType = lib.types.mkOptionType {
    name = "nixpkgs-config";
    description = "Nixpkgs configuration";
    check = value: lib.attrsets.isAttrs value || lib.trivial.isFunction value;
    merge = _: lib.lists.foldr (definition: mergeConfig (callConfig definition.value)) { };
  };
  created = import cfg.source {
    inherit (cfg) config overlays;
    localSystem = cfg.hostPlatform;
  };
in
{
  options.nixpkgs = {
    source = lib.options.mkOption {
      type = lib.types.path;
      description = "Nixpkgs source from the flake input.";
    };
    pkgs = lib.darwin.options.mkNullableOption lib.types.pkgs "Preconfigured `aarch64-darwin` package set to reuse.";
    system =
      mkDefaultOption lib.types.str "aarch64-darwin"
        "Fallback for `nixpkgs.hostPlatform` in older configurations.";
    hostPlatform =
      mkDefaultOption (lib.types.either lib.types.str lib.types.attrs) cfg.system
        "Target platform for Nixpkgs imports, limited to `aarch64-darwin`."
      // {
        apply =
          value:
          let
            platform = lib.systems.elaborate value;
          in
          assert lib.asserts.assertMsg (
            platform.system == "aarch64-darwin"
          ) "nixpkgs.hostPlatform must target aarch64-darwin";
          platform;
      };
    config = mkDefaultOption configType { } ''
      Settings to pass to Nixpkgs as an attribute set or a
      function of `lib` and `pkgs`.
    '';
    overlays = mkDefaultOption (lib.types.listOf (
      lib.types.functionTo (lib.types.functionTo lib.types.attrs)
    )) [ ] "Overlays to apply when importing Nixpkgs.";
  };
  config = {
    # Set the priority before forcing the package set so overrides stay lazy
    _module.args.pkgs = lib.modules.mkOverride lib.modules.defaultOverridePriority (
      if cfg.pkgs == null then created else cfg.pkgs
    );
    assertions = [
      {
        assertion = !(specialArgs ? pkgs);
        message = "Move special.args.pkgs to nixpkgs.pkgs or the system function’s pkgs argument";
      }
      {
        assertion = cfg.pkgs == null || (cfg.config == { } && cfg.overlays == [ ]);
        message = "Pass nixpkgs.config and overlays when creating an external package set";
      }
      {
        assertion = pkgs.stdenv.hostPlatform.system == "aarch64-darwin";
        message = "The Darwin package set must target aarch64-darwin";
      }
    ];
  };
}
