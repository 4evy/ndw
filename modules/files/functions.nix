{
  lib,
  files,
  backupSuffixes,
}:
let
  command = lib.strings.escapeShellArgs;
in
''
  files_no_backup() {
    local destination=$1 backup
    ${lib.strings.concatMapStringsSep "\n" (suffix: ''
      backup=$destination${lib.strings.escapeShellArg suffix}
      if [[ -e $backup || -L $backup ]]; then
        printf >&2 'error: cannot change managed file layout while its backup exists: %s\n' "$backup"
        return 2
      fi
    '') backupSuffixes}
  }
  files_check_directory() {
    local destination=$1 entries entry target
    # Capture the inventory first so traversal failures abort preflight
    entries=$(find "$destination" -print0 \
      | jq --raw-input --slurp --compact-output 'split("\u0000")[:-1]') || return
    while IFS= read -r -d "" entry; do
      target=''${entry#/etc/}
      if [[ -d $entry && ! -L $entry ]]; then
        if jq --exit-status --arg prefix "$target/" \
          'any(.[]; startswith($prefix))' <<< "$files_previous_targets" >/dev/null; then
          continue
        fi
      elif [[ $(readlink -- "$entry") == "/etc/static/$target" ]] \
        && jq --exit-status --arg target "$target" \
          'index($target) != null' <<< "$files_previous_targets" >/dev/null; then
        files_no_backup "$entry" || return
        continue
      fi
      printf >&2 'error: refusing to replace directory containing unmanaged content: %s\n' "$entry"
      return 2
    done < <(jq --join-output '.[] | ., "\u0000"' <<< "$entries")
  }
  files_install() {
    local destination=$1 directory=$2 link=$3 backup=$4
    mkdir --parents -- "$directory"
    if [[ $(readlink -- "$destination") == "$link" ]]; then return; fi
    if [[ -d $destination && ! -L $destination ]]; then
      # Pruning removed owned leaves. rmdir preserves unexpected content
      find "$destination" -depth -type d -exec rmdir -- {} +
    fi
    if [[ -e $destination || -L $destination ]]; then
      mv --backup=numbered --no-target-directory -- "$destination" "$backup"
    fi
    ln --symbolic --no-target-directory -- "$link" "$destination"
  }
  files_prune() {
    local target destination
    while IFS= read -r -d "" target; do
      destination=/etc/$target
      files_restore "$destination" "/etc/static/$target"
    done < <(jq --null-input --join-output --argjson previous "$files_previous_targets" \
      --argjson current ${command [ (lib.strings.toJSON (lib.attrsets.attrNames files)) ]} '
        $previous - $current | .[] | ., "\u0000"
      ')
  }
  files_restore() {
    local destination=$1 link=$2 backup directory
    directory=$(dirname -- "$destination")
    while [[ $directory != /etc && $directory != / ]]; do
      # A replaced parent must not redirect cleanup into another tree
      if [[ -L $directory ]]; then return; fi
      directory=$(dirname -- "$directory")
    done
    if [[ $(readlink -- "$destination") != "$link" ]]; then return; fi
    # A retained upstream link may outlive the first fork generation
    # Prefer this fork's backup, then current and older upstream names
    ${lib.strings.concatMapStringsSep "\n" (suffix: ''
      backup=$destination${lib.strings.escapeShellArg suffix}
      if [[ -f $backup || -L $backup ]]; then
        mv --no-target-directory -- "$backup" "$destination"
        return
      elif [[ -e $backup ]]; then
        printf >&2 'error: cannot restore a non-file backup: %s\n' "$backup"
        return 2
      fi
    '') backupSuffixes}
    rm -- "$destination"
  }
''
