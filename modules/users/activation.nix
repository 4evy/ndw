{
  lib,
  pkgs,
  cfg,
  users,
  groups,
}:
let
  lines = lib.strings.concatStringsSep "\n";
  inherit (import ./records.nix { inherit lib; })
    readUser
    createUser
    createGroup
    deleteUser
    deleteGroup
    ;
in
{
  groups = {
    deps = [ "files" ];
    # Force the ID maps to detect duplicate IDs before any mutations
    text = lib.trivial.deepSeq cfg.gids (lines (lib.lists.map createGroup groups.entries));
  };
  users = {
    deps = [ "groups" ];
    runtimeInputs = [ pkgs.jq ];
    functions = import ./home.nix;
    checks = lines (
      lib.lists.map (
        user:
        lib.strings.optionalString (user.home != null && user.name != "root") ''
          user_id=$(${readUser user.name} 2>/dev/null) || user_id=
          if [[ $user_id == ${lib.toString user.uid} ]]; then
            home_directory=$(users_home ${lib.strings.escapeShellArg user.name} .)
            if [[ $(readlink --canonicalize-missing -- "$home_directory") != $(readlink --canonicalize-missing -- ${lib.strings.escapeShellArg user.home}) ]]; then
              printf >&2 'error: refusing to change the home directory of existing user %s\n' ${lib.strings.escapeShellArg user.name}
              exit 2
            fi
          fi
        ''
      ) users.entries
    );
    prepare = lib.strings.optionalString (users.entries != [ ] || users.removed != [ ]) ''
      (
        users_permission_required=false
        ${lines (
          lib.lists.map (user: ''
            if ! ${readUser user.name} >/dev/null 2>&1; then
              users_permission_required=true
            fi
          '') users.entries
          ++ lib.lists.map (name: ''
            user_id=$(${readUser name} 2>/dev/null) || user_id=
            if [[ $user_id =~ ^[0-9]+$ ]] && (( user_id > 501 )); then
              users_permission_required=true
            fi
          '') users.removed
        )}
        if [[ $users_permission_required == true ]]; then
          # An unchanged-value write checks TCC before deployment starts
          # and stays out of the read-only activation checks
          permission_home=$(users_home nobody .)
          if ! /usr/bin/dscl . -change /Users/nobody NFSHomeDirectory \
            "$permission_home" "$permission_home"; then
            printf >&2 'error: account-management permission denied before activation\n'
            printf >&2 'Grant Full Disk Access to the terminal, or enable it for remote users in System Settings > General > Sharing > Remote Login\n'
            exit 2
          fi
        fi
      )
    '';
    text = lib.trivial.deepSeq cfg.uids (
      lines (
        lib.lists.map createUser users.entries
        ++ lib.lists.map deleteUser users.removed
        ++ lib.lists.map deleteGroup groups.removed
      )
    );
  };
  launchd.deps = [ "users" ];
}
