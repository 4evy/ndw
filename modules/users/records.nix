{ lib }:
let
  command = lib.strings.escapeShellArgs;
  record = kind: name: "/${kind}/${lib.strings.escape [ "\\" ] name}";
  dscl =
    action: path: args:
    command (
      [
        "/usr/bin/dscl"
        "."
        action
        path
      ]
      ++ args
    );
  shellPath =
    value:
    if lib.types.shellPackage.check value then
      "/run/current-system/sw${value.shellPath}"
    else
      lib.toString value;
  readGroup = name: dscl "-read" (record "Groups" name) [ "PrimaryGroupID" ];
  readUser =
    name:
    command [
      "id"
      "--user"
      "--"
      name
    ];
  writeUser =
    user: field: value:
    dscl "-create" (record "Users" user.name) [
      field
      value
    ];
  deleteRecord = kind: read: name: ''
    record_id=$(${read name} 2>/dev/null) || record_id=
    record_id=''${record_id#PrimaryGroupID: }
    if [[ -n $record_id ]]; then
      if [[ $record_id =~ ^[0-9]+$ ]] && (( record_id > 501 )); then
        ${dscl "-delete" (record kind name) [ ]}
      else
        printf >&2 'warning: keeping %s with protected or unexpected ID %s\n' ${lib.strings.escapeShellArg "${kind}/${name}"} "$record_id"
      fi
    fi
  '';
in
{
  inherit readUser;
  deleteUser = deleteRecord "Users" readUser;
  deleteGroup = deleteRecord "Groups" readGroup;
  createGroup = group: ''
    group_id=$(${readGroup group.name} 2>/dev/null) || group_id=
    group_id=''${group_id#PrimaryGroupID: }
    if [[ -z $group_id ]]; then
      ${dscl "-create" (record "Groups" group.name) [
        "PrimaryGroupID"
        group.gid
      ]}
      ${dscl "-create" (record "Groups" group.name) [
        "RealName"
        group.description
      ]}
      group_id=${lib.toString group.gid}
    fi
    if [[ $group_id == ${lib.toString group.gid} ]]; then
      group_members=$(${
        dscl "-read" (record "Groups" group.name) [ "GroupMembership" ]
      } 2>/dev/null) || group_members=
      if [[ $group_members != ${
        lib.strings.escapeShellArg (
          "GroupMembership:"
          + lib.strings.optionalString (group.members != [ ]) (
            " " + lib.strings.concatStringsSep " " group.members
          )
        )
      } ]]; then
        ${dscl "-create" (record "Groups" group.name) ([ "GroupMembership" ] ++ group.members)}
      fi
    else
      printf >&2 'warning: skipping group %s with unexpected GID %s\n' ${lib.strings.escapeShellArg group.name} "$group_id"
    fi
  '';
  createUser = user: ''
    user_id=$(${readUser user.name} 2>/dev/null) || user_id=
    if [[ -n $user_id && $user_id != ${lib.toString user.uid} ]]; then
      printf >&2 'warning: skipping user %s with unexpected UID %s\n' ${lib.strings.escapeShellArg user.name} "$user_id"
    else
      if [[ -z $user_id ]]; then
        ${command (
          [
            "/usr/sbin/sysadminctl"
            "-addUser"
            user.name
            "-UID"
            user.uid
            "-GID"
            user.gid
          ]
          ++ lib.lists.optionals (user.description != null) [
            "-fullName"
            user.description
          ]
          ++ [
            "-home"
            (if user.home == null then "/var/empty" else user.home)
            "-shell"
            (if user.shell == null then "/usr/bin/false" else shellPath user.shell)
          ]
        )}
        # sysadminctl can return success after failing to create the account
        user_id=$(${readUser user.name} 2>/dev/null) || user_id=
        if [[ $user_id != ${lib.toString user.uid} ]]; then
          printf >&2 'error: check Directory Services permissions and Full Disk Access to create user %s\n' ${lib.strings.escapeShellArg user.name}
          exit 2
        fi
        ${lib.strings.optionalString (user.home != null && user.createHome) (command [
          "/usr/sbin/createhomedir"
          "-c"
          "-n"
          "/Local/Default"
          "-u"
          user.name
        ])}
      fi
      ${writeUser user "IsHidden" (if user.isHidden then "1" else "0")}
      ${writeUser user "PrimaryGroupID" user.gid}
      ${lib.strings.optionalString (user.description != null) (
        writeUser user "RealName" user.description
      )}
      ${lib.strings.optionalString (user.shell != null) (
        writeUser user "UserShell" (shellPath user.shell)
      )}
    fi
  '';
}
