{ lib, pkgs }:
/**
  Build a test executable for one disposable Apple silicon Mac

  Pass a Darwin module as machine and a Bash script or a function receiving
  { machine, lib, pkgs } as testScript. The script runs with root privileges
  in the guest. Use $system and $darwin for the built system and rebuild CLI.
  Use machine.extendModules for additional generations. Store references in
  the script are included in the guest closure.

  Run with --github-actions inside a fresh GitHub-hosted macOS 27+ runner.
  For --tart NAME, provide Tart on PATH and a stopped local macOS 27+ image
  with the guest agent, passwordless sudo and multi-user Nix installed.
  See ../../tests/native/vm.nix for a complete example
*/
{
  name,
  machine,
  testScript,
}:
let
  node = lib.darwin.system { modules = [ machine ]; };
  script =
    if lib.trivial.isFunction testScript then
      testScript {
        machine = node;
        inherit lib pkgs;
      }
    else
      testScript;
  guest = pkgs.writeShellApplication {
    name = "darwin-test-${name}";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
    ];
    runtimeEnv = {
      system = node.system;
      darwin = "${node.system}/sw/bin/darwin";
    };
    text = lib.trivial.readFile ./guest.sh + "\n" + script;
  };
in
pkgs.writeShellApplication {
  name = "run-darwin-test-${name}";
  runtimeInputs = [ pkgs.coreutils ];
  runtimeEnv = {
    guestPath = guest;
    guestProgram = lib.meta.getExe guest;
  };
  text = lib.trivial.readFile ./driver.sh;
}
