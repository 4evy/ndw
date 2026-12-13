{ lib }:
let
  inherit (lib.darwin.shell) failIf;
in
''
  ${failIf "[[ -n $profile_path && -n $profile_name ]]" "choose either --profile PATH or --profile-name NAME"}
  if [[ -n $profile_name ]]; then
    ${failIf "[[ $profile_name == . || $profile_name == .. || $profile_name == */* ]]" "profile name must be a single path component"}
    if [[ $profile_name != system ]]; then
      ${failIf "[[ -L $system_profiles ]]" "system-profiles must not be a symlink"}
      profile=$system_profiles/$profile_name
    fi
  elif [[ -n $profile_path ]]; then
    profile=$profile_path
  fi
  # Resolve relative paths before sudo, without following the profile itself
  profile_base=''${profile##*/}
  profile_dir=$(dirname -- "$profile")
  profile_dir=$(readlink --canonicalize-missing -- "$profile_dir")
  profile=$profile_dir/$profile_base
  current=$(profile_generation "$profile")
  if [[ $action == switch && ! -d $profile_dir && ( -z $profile_name || $profile_name == system ) ]]; then
    ${lib.darwin.shell.fail "error: profile parent must be an existing directory"}
  fi
''
