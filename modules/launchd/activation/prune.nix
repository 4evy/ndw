{
  lib,
  installJob,
  jobs,
}:
# Old owners and paths come from the previous generation, but job kinds are
# fixed by this module, so generate each cleanup loop with Nix
kind: ''
  while IFS= read -r -d "" entries \
    && IFS= read -r -d "" domain \
    && IFS= read -r -d "" user \
    && IFS= read -r -d "" label; do
    ${
      if kind == "daemons" then
        ''
          target="/Library/LaunchDaemons/$label.plist"
          enableDomain=system
        ''
      else
        ''
          if ! uid=$(id --user -- "$user") || ! home=$(users_home "$user"); then
            printf >&2 'warning: keeping old job %s for unavailable user %s\n' "$label" "$user"
            continue
          fi
          target="$home/Library/LaunchAgents/$label.plist"
          domain="$domain/$uid"
          enableDomain="user/$uid"
        ''
    }
    owned=false
    while IFS= read -r source; do
      if launchd_equal "$source" "$target"; then
        owned=true; break;
      fi
    done < <(jq --raw-output '.[].source' <<< "$entries")
    if [[ $owned == false ]]; then
      printf >&2 'warning: keeping modified or missing job %s\n' "$target"
      continue
    fi
    if launchd_launch "$user" print "$domain/$label" >/dev/null 2>&1; then
      launchd_bootout "$user" "$domain/$label"
      # A job can take minutes to stop. Keep edits made in the meantime
      if ! launchd_equal "$source" "$target"; then
        printf >&2 'warning: keeping job changed during bootout: %s\n' "$target"
        continue
      fi
    fi
    restore=$(jq --raw-output --arg source "$source" '
      first(.[] | select(.source == $source)) | .restore // ""
    ' <<< "$entries")
    if [[ -n $restore ]]; then
      ${lib.strings.optionalString (kind == "daemons") ''
        ${lib.meta.getExe installJob} "$restore" "$target"
      ''}
      ${lib.strings.optionalString (kind == "agents") ''
        /usr/bin/sudo --non-interactive --set-home --user="$user" -- \
          ${lib.meta.getExe installJob} "$restore" "$target"
      ''}
      launchd_restore "$user" "$domain" "$enableDomain" "$label" "$restore" "$target"
    else
      launchd_remove "$user" "$target"
    fi
  done < <(jq --join-output --arg kind ${lib.strings.escapeShellArg kind} \
    --argjson current ${
      lib.strings.escapeShellArg (
        lib.strings.toJSON (
          lib.lists.map (
            item:
            lib.attrsets.getAttrs [
              "kind"
              "user"
              "label"
              "domain"
            ] item
          ) jobs
        )
      )
    } '
    group_by([.kind, .user, .label, .domain])[]
    | select(.[0].kind == $kind) | .[0] as $old
    | select(any($current[];
        .kind == $old.kind and .user == $old.user
        and .label == $old.label and .domain == $old.domain) | not)
    | tojson, "\u0000", $old.domain, "\u0000",
      $old.user, "\u0000", $old.label, "\u0000"
  ' <<< "$launchd_previous_jobs")
''
