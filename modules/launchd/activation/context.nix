{
  config,
  lib,
  pkgs,
  installJob,
}:
let
  shell = lib.darwin.shell;
  command = lib.strings.escapeShellArgs;
in
# Nix selects ownership, destination, and command prefixes for the new jobs
# Account IDs and home directories belong to the machine being activated
item:
let
  agent = item.kind == "agents";
  account = lib.lists.findFirst (user: user.name == item.user) null (
    lib.attrsets.attrValues config.users.users
  );
  prefix = lib.lists.optionals agent [
    "/usr/bin/sudo"
    "--non-interactive"
    "--set-home"
    "--user=${item.user}"
    "--"
  ];
in
''
  ${lib.strings.toShellVars {
    inherit (item) source label;
    # sudo may replace PATH, so these commands must use store paths
    install = prefix ++ [ (lib.meta.getExe installJob) ];
    prepare =
      prefix
      ++ (
        if agent then
          [
            (lib.meta.getExe' pkgs.coreutils "mkdir")
            "--parents"
            "--"
          ]
        else
          [
            (lib.meta.getExe' pkgs.coreutils "install")
            "--directory"
            "--mode=755"
            "--"
          ]
      );
  }}
  ${
    if item.kind == "daemons" then
      ''
        ${lib.strings.toShellVars {
          directory = "/Library/LaunchDaemons";
          domain = "system";
          enableDomain = "system";
          owner = "0";
          launch = [ "/bin/launchctl" ];
        }}
      ''
    else
      ''
        uid=$(${
          command [
            "id"
            "--user"
            "--"
            item.user
          ]
        })
        ${lib.strings.optionalString (account != null && account.uid != null) (
          shell.failIf "[[ $uid != ${lib.toString account.uid} ]]" "unexpected UID for a launch agent owner"
        )}
        home=$(${
          command [
            "users_home"
            item.user
          ]
        })
        directory="$home/Library/LaunchAgents"
        owner=$uid
        domain=${lib.strings.escapeShellArg item.domain}/"$uid"
        # User and GUI domains share persistent enable state by UID,
        # so agents can be enabled without a graphical login
        enableDomain="user/$uid"
        launch=(/bin/launchctl asuser "$uid" ${
          command [
            "/usr/bin/sudo"
            "--non-interactive"
            "--set-home"
            "--user=${item.user}"
            "--"
            "/bin/launchctl"
          ]
        })
      ''
  }
  target="$directory"/${lib.strings.escapeShellArg "${item.label}.plist"}
  entry=$(launchd_previous ${
    command [
      item.kind
      item.user
      item.label
    ]
  } "$target")
  previous=$(jq --raw-output '.source // ""' <<< "$entry")
  if [[ -f $target ]] && { [[ -z $previous ]] || ! launchd_equal "$previous" "$target"; }; then
    :
    ${lib.strings.concatMapStringsSep "\n" (known: ''
      if launchd_equal ${command [ "${known}" ]} "$target"; then
        entry=${
          lib.strings.escapeShellArg (
            lib.strings.toJSON {
              source = "${known}";
              domain = if item.kind == "daemons" then "system" else item.domain;
            }
          )
        }
      fi
    '') item.known}
  fi
  previous=$(jq --raw-output '.source // ""' <<< "$entry")
''
