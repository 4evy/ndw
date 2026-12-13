{
  lib,
  pkgs,
  evaluate,
  darwinSystem,
  flakeModules,
  overlays,
  packages,
}:
let
  throws = value: !(builtins.tryEval (builtins.deepSeq value true)).success;
  rejects =
    module: fragment:
    let
      machine = evaluate module;
    in
    lib.any (check: !check.assertion && lib.hasInfix fragment check.message) machine.config.assertions
    && throws machine.system.drvPath;
  cases = lib.foldl' lib.attrsets.unionOfDisjoint { } [
    (import ./types.nix { inherit lib; })
    (import ./flake.nix {
      inherit
        lib
        pkgs
        evaluate
        darwinSystem
        flakeModules
        overlays
        packages
        throws
        rejects
        ;
    })
    (import ./activation.nix { inherit evaluate throws rejects; })
    (import ./users.nix { inherit evaluate throws rejects; })
    (import ./launchd.nix { inherit lib evaluate rejects; })
    (import ./determinate.nix { inherit evaluate throws rejects; })
    (import ./networking.nix { inherit evaluate throws rejects; })
    (import ./settings.nix { inherit lib throws rejects; })
  ];
  failed = builtins.attrNames (lib.filterAttrs (_: passed: !passed) cases);
in
assert lib.assertMsg (failed == [ ]) "Failed Darwin tests: ${lib.concatStringsSep ", " failed}";
pkgs.writeText "darwin-evaluation" (lib.concatLines (builtins.attrNames cases))
