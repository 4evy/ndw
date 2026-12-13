{
  lib,
  pkgs,
  files,
  backupSuffixes,
  parents,
}:
let
  lines = lib.strings.concatStringsSep "\n";
  command = lib.strings.escapeShellArgs;
  # Keep the deployment layout and replacement policy in the evaluated plan
  plan = lib.attrsets.mapAttrsToList (name: file: {
    destination = "/etc/${name}";
    directory = lib.filesystem.dirOf "/etc/${name}";
    link = "/etc/static/${name}";
    backup = "/etc/${name}.before darwin";
    hashes = file.known.hashes;
    template = "/System/Library/Templates/Data/private/etc/${name}";
    inherit (file.known) macOS;
  }) files;
  check = file: ''
    (
      ${lib.strings.toShellVars {
        inherit (file) destination link backup;
      }}
      ${lib.strings.concatMapStringsSep "\n" (directory: ''
        if [[ -L ${command [ directory ]} ]]; then
          if [[ $(readlink -- ${command [ directory ]}) == ${
            command [ "/etc/static/${lib.strings.removePrefix "/etc/" directory}" ]
          } ]] \
            && jq --exit-status --arg target ${command [ (lib.strings.removePrefix "/etc/" directory) ]} \
              'index($target) != null' <<< "$files_previous_targets" >/dev/null; then
            files_no_backup ${command [ directory ]}
            # Pruning removes this owned parent before installing children
            exit 0
          fi
          printf >&2 'error: parent of managed file is an unmanaged symlink: %s\n' ${command [ directory ]}
          exit 2
        fi
        if [[ ( -e ${command [ directory ]} || -L ${command [ directory ]} ) && ! -d ${command [ directory ]} ]]; then
          printf >&2 'error: parent of managed file is not a directory: %s\n' ${command [ directory ]}
          exit 2
        fi
      '') (lib.lists.reverseList (parents file.directory))}
      if [[ ! -e $destination && ! -L $destination ]]; then exit 0; fi
      if [[ $(readlink -- "$destination") == "$link" ]]; then exit 0; fi
      if [[ ( -e $backup || -L $backup ) && ! -f $backup && ! -L $backup ]]; then
        printf >&2 'error: backup of managed file is not a file: %s\n' "$backup"
        exit 2
      fi
      if [[ -d $destination && ! -L $destination ]]; then
        files_check_directory "$destination"
        exit 0
      fi
      ${lib.strings.optionalString file.macOS ''
        # Compare with the running OS, including versions newer than this build
        if [[ -f $destination && ! -L $destination && -f ${command [ file.template ]} ]] \
          && cmp --silent -- "$destination" ${command [ file.template ]}; then
          exit 0
        fi
      ''}
      ${lib.strings.optionalString (file.hashes != [ ]) ''
        if [[ -f $destination && ! -L $destination ]]; then
          hash=$(sha256sum < "$destination")
          case ''${hash%% *} in
          ${lib.strings.concatMapStringsSep " | " lib.strings.escapeShellArg file.hashes}) exit 0 ;;
          esac
        fi
      ''}
      printf >&2 'error: refusing to overwrite unmanaged file %s\n' "$destination"
      exit 2
    )
  '';
  install =
    file:
    command [
      "files_install"
      file.destination
      file.directory
      file.link
      file.backup
    ];
in
{
  deps = [ "run" ];
  on.boot = true;
  runtimeInputs = lib.attrsets.attrValues {
    inherit (pkgs) diffutils findutils jq;
  };
  history.files_previous_targets = {
    path = "files.json";
    merge = "map(keys) | add // [] | unique";
    legacy = ''
      if [[ -d $previous_system/etc ]]; then
        # Follow the immutable tree root, but not directory entries
        find -H "$previous_system/etc" -type l -printf '%P\0' \
          | jq --raw-input --slurp 'split("\u0000")[:-1] | INDEX(.[]; .)'
      fi
    '';
  };
  checks = ''
    if [[ ( -e /etc/static || -L /etc/static ) && ! -L /etc/static ]]; then
      printf >&2 'error: /etc/static must be a symlink\n'
      exit 2
    fi
  ''
  + lines (lib.lists.map check plan);
  functions = import ./functions.nix { inherit lib files backupSuffixes; };
  text = lines (
    [
      "files_prune"
      ''ln --symbolic --force --no-target-directory -- "$system/etc" /etc/static''
    ]
    ++ lib.lists.map install plan
  );
}
