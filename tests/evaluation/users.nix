{
  evaluate,
  throws,
  rejects,
}:
let
  shellConfig = shells: (evaluate { environment.shells = shells; }).config.environment;
  inherit (evaluate { }) lib pkgs;
  external = "/opt/homebrew/bin/zsh";
  mixed = shellConfig [
    external
    pkgs.zsh
    "/bin/bash"
    external
  ];
in
{
  loginShells =
    !(shellConfig [ ]).files ? shells
    && lib.lists.elem pkgs.zsh mixed.system.packages
    && lib.lists.all lib.attrsets.isDerivation mixed.system.packages
    &&
      mixed.files.shells.text == ''
        /bin/bash
        /bin/csh
        /bin/dash
        /bin/ksh
        /bin/sh
        /bin/tcsh
        /bin/zsh
        ${external}
        /run/current-system/sw/bin/zsh
      '';
  invalidLoginShells = lib.lists.all (s: throws (shellConfig [ s ]).files.shells.text) [
    "relative/zsh"
    "/bin/sh\n/bin/other"
    pkgs.hello
  ];
  preserveRoot = rejects { users.knownUsers = [ "root" ]; } "root account";
  preservePrimary = rejects {
    system.primary.user = "alice";
    users.knownUsers = [ "alice" ];
  } "primary account";
  managedUid = rejects {
    users.knownUsers = [ "alice" ];
    users.users.alice = { };
  } "numeric UID";
  duplicateUid =
    throws
      (evaluate {
        users = {
          knownUsers = [
            "alice"
            "bob"
          ];
          users.alice.uid = 801;
          users.bob.uid = 801;
        };
      }).system.drvPath;
  duplicateGid =
    throws
      (evaluate {
        users = {
          knownGroups = [
            "foo"
            "bar"
          ];
          groups.foo.gid = 810;
          groups.bar.gid = 810;
        };
      }).system.drvPath;
  rootHome = rejects { users.users.root.home = "/Users/root"; } "root user's home";
  groupName = rejects { users.knownGroups = [ "bad/name" ]; } "single record names";
  homebrewOwner = rejects {
    homebrew.enable = true;
    homebrew.user = "root";
  } "non-root";
}
