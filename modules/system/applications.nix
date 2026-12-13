{
  config,
  lib,
  pkgs,
  ...
}:
let
  plan = import ./applications/plan.nix { inherit lib; };
  deploy = import ./applications/deploy.nix { inherit lib pkgs plan; };
  q = lib.strings.escapeShellArg;
  build =
    name: paths:
    pkgs.buildEnv {
      inherit name paths;
      pathsToLink = [ "/Applications" ];
      # Keep the source available when the final application is removed
      postBuild = ''mkdir -p "$out/Applications"'';
    };
  userApplications = lib.attrsets.mapAttrs' (
    _: user: lib.attrsets.nameValuePair user.name (build "user-applications-${user.name}" user.packages)
  ) config.users.users;
  owners = [
    {
      user = "";
      uid = 0;
      gid = 0;
      source = "${config.system.build.applications}/Applications";
      home = null;
      managed = true;
      createHome = false;
    }
  ]
  ++ lib.attrsets.mapAttrsToList (_: user: {
    user = user.name;
    inherit (user) uid gid createHome;
    home = if user.home == null then null else lib.toString user.home;
    managed = lib.lists.elem user.name config.users.knownUsers;
    source = "${userApplications.${user.name}}/Applications";
  }) (lib.attrsets.filterAttrs (_: user: user.packages != [ ]) config.users.users);
  inventory =
    source: follow:
    lib.strings.removeSuffix "\n" ''
      find ${if follow then "-L" else "-P"} ${source} -mindepth 1 -maxdepth 1 -printf '%f\0%y\0%U\0' \
        | jq --raw-input --slurp ${q plan.inventory}
    '';
  manifests = lib.lists.map (
    owner:
    pkgs.runCommand "application-owner.json"
      {
        nativeBuildInputs = lib.attrsets.attrValues { inherit (pkgs) findutils jq; };
      }
      ''
        ${inventory (q owner.source) true} \
          | jq --argjson owner ${q (lib.strings.toJSON owner)} '$owner + {entries: .}' > "$out"
      ''
  ) owners;
  manifest =
    pkgs.runCommand "applications.json"
      {
        nativeBuildInputs = lib.attrsets.attrValues { inherit (pkgs) jq; };
      }
      ''
        jq --slurp . ${lib.strings.escapeShellArgs (lib.lists.map lib.toString manifests)} > "$out"
      '';
in
{
  config = {
    system.build = {
      applications = build "system-applications" config.environment.system.packages;
      inherit userApplications;
      applicationManifest = manifest;
    };
    system.activation.steps.applications = {
      deps = [ "users" ];
      runtimeInputs = lib.attrsets.attrValues { inherit (pkgs) findutils jq; };
      history.applications_previous = {
        path = "applications.json";
        legacy = ''
          if [[ -d $previous_system/Applications ]]; then
            ${inventory ''"$previous_system/Applications"'' true} \
              | jq --arg source "$previous_system/Applications" '[{user: "", uid: 0, gid: 0, source: $source, entries: .}]'
          fi
        '';
      };
      checks = ''
        if ${plan.legacyLink "'/Applications/Nix Apps'"}; then
          previous=$(${inventory "'/Applications/Nix Apps'" true} \
            | jq '[{user: "", uid: 0, gid: 0, entries: .}]')
          applications_previous=$(jq --argjson previous "$previous" '. + $previous' <<< "$applications_previous")
        fi
        # Resolve unpinned accounts before grouping generations by UID so
        # adding or removing an explicit UID preserves application ownership
        applications_unpinned=$(jq --argjson previous "$applications_previous" '
          [.[], $previous[]] | map(select(.uid == null) | .user) | unique[]
        ' --raw-output ${manifest})
        applications_uids='{}'
        while IFS= read -r user; do
          if [[ -n $user ]] && uid=$(id --user -- "$user" 2>/dev/null); then
            applications_uids=$(jq --arg user "$user" --argjson uid "$uid" '.[$user] = $uid' <<< "$applications_uids")
          fi
        done <<< "$applications_unpinned"
        applications_tasks=$(jq --argjson previous "$applications_previous" --argjson uids "$applications_uids" \
          --arg empty ${q (lib.toString pkgs.emptyDirectory)} ${q plan.tasks} ${manifest})
        applications_entries=()
        ${plan.readRecords plan.ownerFields "$applications_tasks" ''
          if [[ -z $user ]]; then
            target='/Applications/Nix Apps'
          else
            if actual_uid=$(id --user -- "$user" 2>/dev/null); then
              if [[ $actual_uid != "$uid" ]]; then
                if [[ $current == true ]]; then
                  ${lib.darwin.shell.fail "error: unexpected UID for an application owner"}
                fi
                printf >&2 'warning: keeping applications for replaced user %s\n' "$user"
                continue
              fi
              home=$(users_home "$user")
              if [[ $managed != true ]]; then gid=$(id --group -- "$user"); fi
            elif [[ $current == true && $managed == true && -n $home ]]; then
              ${lib.darwin.shell.failIf "[[ ! -d $home && $create_home != true ]]" "application owner needs an existing home or createHome"}
            elif [[ $current == true ]]; then
              ${lib.darwin.shell.fail "error: application owner needs an existing home or createHome with an explicit home"}
            else
              printf >&2 'warning: keeping applications for unavailable user %s\n' "$user"
              continue
            fi
            ${lib.darwin.shell.failIf ''[[ $home != /* || $home == *$'\n'* ]]'' "application owner needs an absolute home directory"}
            home=$(readlink --canonicalize-missing -- "$home")
            ${lib.darwin.shell.failIf "[[ $home == / || $home == /private/var/empty || $home == /var/empty ]]" "application owner needs a usable home directory"}
            target="$home/Applications/Nix Apps"
          fi
          parent=$(dirname -- "$target")
          legacy=false
          if ${plan.legacyLink ''"$parent"''} || ${plan.legacyLink ''"$target"''}; then
            legacy=true
            existing='[]'
          elif [[ -L $parent || -L $target || ( -e $parent && ! -d $parent ) || ( -e $target && ! -d $target ) ]]; then
            if [[ $empty == true ]]; then continue; fi
            ${lib.darwin.shell.fail "error: application directory was replaced or is an unrelated symlink"}
          elif [[ -d $target ]]; then
            owner_uid=$(stat --format=%u -- "$target")
            if [[ $owner_uid != "$uid" && $empty == true ]]; then continue; fi
            ${lib.darwin.shell.failIf ''[[ $owner_uid != "$uid" ]]'' "application directory has an unexpected owner"}
            existing=$(${inventory ''"$target"'' false})
          else
            existing='[]'
          fi
          entry=$(jq --compact-output --arg target "$target" --argjson gid "$gid" \
            --argjson existing "$existing" --argjson legacy "$legacy" ${q plan.reconcile} <<< "$entry")
          applications_entries+=("$entry")
        ''}
        applications_plan=$(jq --compact-output --slurp . <<<"''${applications_entries[*]}")
      '';
      inherit (deploy) prepare;
      text =
        deploy.text
        + lib.strings.optionalString (config.system.primary.user != null) ''
          # Retire historical user links after the system bundles are available
          applications_home=$(users_home ${q config.system.primary.user})
          if ${plan.legacyLink ''"$applications_home/Applications"''}; then
            rm -- "$applications_home/Applications"
          elif [[ ! -L $applications_home/Applications ]] \
            && ${plan.legacyLink ''"$applications_home/Applications/Nix Apps"''}; then
            rm -- "$applications_home/Applications/Nix Apps"
          fi
        '';
    };
    system.activation.steps.launchd.deps = [ "applications" ];
  };
}
