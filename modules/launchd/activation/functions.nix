{
  lib,
  pkgs,
  functions,
  timeout,
}:
''
  ${functions.equal}
  ${functions.installed}
  launchd_legacy_jobs() {
    local system=$1 kind=$2 user=$3 directory=$4 source label definition
    local entries='[]'
    for source in "$system/$directory/"*.plist; do
      if [[ ! -f $source ]]; then
        continue;
      fi
      definition=$(/usr/bin/plutil -convert json -o - -- "$source") || return
      label=$(jq --exit-status --raw-output '.Label | strings | select(length > 0 and (contains("/") | not))' <<< "$definition") || return
      if [[ ''${source##*/} != "$label.plist" ]]; then
        printf >&2 'error: legacy job filename does not match its label: %s\n' "$source"
        return 2
      fi
      entries=$(jq --arg kind "$kind" --arg user "$user" --arg label "$label" --arg source "$source" '
        . + [{kind: $kind, user: $user, label: $label, source: $source,
              domain: (if $kind == "daemons" then "system" else "gui" end)}]
      ' <<< "$entries") || return
    done
    printf '%s\n' "$entries"
  }
  launchd_previous() {
    local matches entry source target=$4
    matches=$(jq --compact-output --arg kind "$1" --arg user "$2" --arg label "$3" '
      [.[] | select(.kind == $kind and .user == $user and .label == $label)]
    ' <<< "$launchd_previous_jobs")
    # Prefer the installed version, including one left by a failed attempt
    while IFS= read -r entry; do
      source=$(jq --raw-output '.source' <<< "$entry")
      if launchd_equal "$source" "$target"; then
        printf '%s\n' "$entry"
        return
      fi
    done < <(jq --compact-output '.[]' <<< "$matches")
    jq --compact-output '.[0] // {}' <<< "$matches"
  }
  launchd_launch() {
    local user=$1
    shift
    local launch=(/bin/launchctl)
    if [[ ''${1:-} == bootout ]]; then
      launch=(${lib.meta.getExe' pkgs.coreutils "timeout"} --foreground \
        --kill-after=5 ${lib.toString timeout} "''${launch[@]}")
    fi
    if [[ -z $user ]]; then
      "''${launch[@]}" "$@"
    else
      local uid
      uid=$(id --user -- "$user") || return
      /bin/launchctl asuser "$uid" /usr/bin/sudo --non-interactive \
        --set-home --user="$user" -- "''${launch[@]}" "$@"
    fi
  }
  launchd_remove() {
    local user=$1 target=$2
    # Match installation privileges even if a home directory changes
    if [[ -n $user ]]; then
      /usr/bin/sudo --non-interactive --set-home --user="$user" -- \
        ${lib.meta.getExe' pkgs.coreutils "rm"} -- "$target"
    else
      rm -- "$target"
    fi
  }
  launchd_restore() {
    local user=$1 domain=$2 enable_domain=$3 label=$4 source=$5 target=$6 disabled
    # Previous generations and adopted plists may predate our manifest
    disabled=$(/usr/bin/plutil -convert json -o - -- "$source" |
      jq --raw-output '.Disabled == true') || return
    if [[ $disabled == true ]]; then
      /bin/launchctl disable "$enable_domain/$label"
      return
    fi
    /bin/launchctl enable "$enable_domain/$label" || return
    if [[ -n $user ]] && ! /bin/launchctl print "$domain" >/dev/null 2>&1; then
      return 0
    fi
    launchd_launch "$user" bootstrap "$domain" "$target"
  }
  launchd_bootout() {
    local user=$1 target=$2
    if ! launchd_launch "$user" bootout --wait "$target"; then
      # Logging out can remove the entire GUI domain during bootout
      if [[ $target == gui/* ]] \
        && ! /bin/launchctl print "''${target%/*}" >/dev/null 2>&1; then
        return 0
      fi
      # The service may have disappeared since the caller checked it
      launchd_launch "$user" print "''${target%/*}" >/dev/null || return
      if launchd_launch "$user" print "$target" >/dev/null 2>&1; then
        return 1
      fi
    fi
  }
''
