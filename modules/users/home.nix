''
  users_home() {
    local user=$1 node=''${2:-/Search} record homes home candidate canonical
    record=''${user//\\/\\\\}
    record=''${record//\//\\/}
    # dscl's text format changes when a value contains spaces
    if ! homes=$(/usr/bin/dscl -plist "$node" -read "/Users/$record" NFSHomeDirectory |
      /usr/bin/plutil -convert json -o - -- - |
      jq --exit-status --raw-output '
        .["dsAttrTypeStandard:NFSHomeDirectory"]
        | arrays | select(length > 0)
        | select(all(.[]; type == "string" and startswith("/")
            and length > 1 and (split("/") | index("..") == null)
            and (test("[[:cntrl:]]") | not)))
        | .[]
      '); then
      printf >&2 'error: cannot read an absolute home directory for user %s\n' "$user"
      return 2
    fi
    # Directory Services can return equivalent aliases such as /var/root
    # and /private/var/root for the same account
    local first=
    home=
    while IFS= read -r candidate; do
      canonical=$(readlink --canonicalize-missing -- "$candidate") || return
      if [[ $canonical == / || ( -n $home && $canonical != "$first" ) ]]; then
        printf >&2 'error: unusable or conflicting home directories for user %s\n' "$user"
        return 2
      fi
      if [[ -z $home ]]; then
        home=$candidate
        first=$canonical
      fi
    done <<<"$homes"
    printf '%s\n' "$home"
  }
''
