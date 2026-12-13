{
  equal = ''
    launchd_equal() {
      local left=$1 right=$2 left_json right_json
      if cmp --silent -- "$left" "$right"; then
        return 0
      fi
      if [[ ! -f $left || ! -f $right ]]; then
        return 1
      fi
      # Dictionary order and XML formatting do not change plist behavior
      left_json=$(/usr/bin/plutil -convert json -o - -- "$left" 2>/dev/null |
        jq --sort-keys --compact-output .) || return 1
      right_json=$(/usr/bin/plutil -convert json -o - -- "$right" 2>/dev/null |
        jq --sort-keys --compact-output .) || return 1
      [[ $left_json == "$right_json" ]]
    }
  '';
  installed = ''
    launchd_installed() {
      local source=$1 target=$2 owner=$3
      if [[ ! -f $target || -L $target ]]; then return 1; fi
      if [[ $(stat --format=%u -- "$target") != "$owner" \
        || $(stat --format=%a -- "$target") != 644 ]]; then
        return 1
      fi
      launchd_equal "$source" "$target"
    }
  '';
}
