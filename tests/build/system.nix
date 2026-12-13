{
  lib,
  pkgs,
  evaluate,
}:
let
  shell = {
    enable = true;
    package = null;
    completion.enable = false;
  };
  machine = evaluate {
    system.label = "test-system";
    system.primary.user = "alice";
    system.configuration.revision = "fixture";
    environment = {
      variables = {
        SHARED = "a b";
        OMIT = null;
      };
      etc."nested/with space".text = "contents";
      files.unused = {
        enable = false;
        text = "disabled";
      };
      system.packages = [
        (pkgs.writeTextFile {
          name = "fixture";
          destination = "/Applications/Sample App.app/Contents/marker";
          text = "bundle";
        })
      ];
    };
    programs = {
      bash = shell // {
        session.variables.LOCAL = "bash";
      };
      zsh = shell // {
        session.variables.LOCAL = "zsh";
        dot.dir = "$HOME/config";
      };
      nh = {
        enable = true;
        package = pkgs.writeShellScriptBin "nh" ''printf '%s\n' "$@"'';
      };
    };
    security.pam.enableSudoTouchIdAuth = true;
    homebrew = {
      enable = true;
      brews = [
        {
          name = "hello";
          restart_service = "changed";
        }
      ];
      masApps."Alice's App" = 123;
    };
    system.settings.applications.finder.settings.advanced.showAllFilenameExtensions = true;
    launchd = {
      agents.example.command = "/bin/echo hello";
      daemons.test = {
        command = "/usr/bin/printf '<%s>'";
        config.ProgramArguments = [
          "a b"
          ""
          "$HOME"
        ];
        environment.variables.EXAMPLE = [
          "first"
          "second"
        ];
        wait.for.store = false;
      };
    };
  };
  inherit (machine) system;
  launchd = import ../../modules/launchd/functions.nix;
  installJob = pkgs.callPackage ../../modules/launchd/install.nix { };
  plan = import ../../modules/system/applications/plan.nix { inherit lib; };
in
pkgs.runCommand "darwin-system-test"
  {
    nativeBuildInputs = [ pkgs.jq ];
  }
  ''
    set -euo pipefail
    trap 'echo "Failed at $BASH_COMMAND" >&2' ERR
    ln -s ${system}/* .
    test -x activate
    test -x sw/bin/darwin-rebuild
    jq -e '.label == "test-system" and .stateVersion == 7 and .configuration == "fixture"' metadata.json
    jq -e 'has("nested/with space") and (has("unused") | not)' files.json
    test "$(cat 'etc/nested/with space')" = contents
    test ! -e etc/unused
    grep -F 'pam_tid.so' etc/pam.d/sudo_local
    jq -e '.[0].entries[0] | .name == "Sample App.app" and .kind == "d"' applications.json
    test "$(cat 'Applications/Sample App.app/Contents/marker')" = bundle

    # Only a previously owned bundle may be updated or removed
    existing=$(jq -c '.[0].entries' applications.json)
    jq '.[0] | .previous = .entries' applications.json > owned
    reconcile() {
      jq --arg target /Apps --argjson gid 0 --argjson legacy false \
        --argjson existing "$1" ${lib.escapeShellArg plan.reconcile}
    }
    reconcile "$existing" < owned | jq -e '
      .names == ["Sample App.app"] and .probes == ["/Apps/Sample App.app"]
    '
    if jq '.previous = []' owned | reconcile "$existing" 2> error; then exit 1; fi
    grep -F 'unmanaged or replaced' error
    replaced=$(jq -c '.[0].entries | .[0].kind = "l"' applications.json)
    if reconcile "$replaced" < owned 2> error; then exit 1; fi
    grep -F 'unmanaged or replaced' error
    jq '.entries = []' owned | reconcile "$replaced" > removed
    test ! -s removed
    grep -F "'restart_service': :changed" ${machine.config.system.build.brewfile}
    grep -F "Alice\\'s App" ${machine.config.system.build.brewfile}

    jq -e 'any(.[]; .user == "alice" and .domain == "gui" and .label == "org.nixos.example")' launchd/jobs.json
    for job in launchd/{agents,daemons}/*.plist; do /usr/bin/plutil -lint -- "$job"; done
    job=launchd/daemons/org.nixos.test.plist
    ${launchd.equal}
    ${launchd.installed}
    mkdir jobs
    ln -s "$PWD/$job" jobs/test.plist
    ${lib.getExe installJob} "$job" jobs/test.plist
    launchd_installed "$job" jobs/test.plist "$(id -u)"
    /usr/bin/plutil -convert binary1 -- jobs/test.plist
    launchd_equal "$job" jobs/test.plist
    chmod 600 jobs/test.plist
    if launchd_installed "$job" jobs/test.plist "$(id -u)"; then exit 1; fi
    /usr/bin/plutil -replace Label -string changed -- jobs/test.plist
    if launchd_equal "$job" jobs/test.plist; then exit 1; fi
    test "$(/usr/bin/plutil -extract EnvironmentVariables.EXAMPLE raw -o - -- "$job")" = first:second
    /usr/bin/plutil -extract ProgramArguments json -o - -- "$job" | jq --raw-output0 '.[]' > args
    mapfile -d "" -t argv < args
    test "$("''${argv[@]}")" = '<a b><><$HOME>'

    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    unset DARWIN_SESSION DARWIN_BASHRC OMIT
    ${pkgs.bash}/bin/bash --noprofile --norc -ec '
      source etc/bashrc
      source etc/bashrc
      [[ $SHARED == "a b" && $LOCAL == bash && -z ''${OMIT+x} && $DARWIN_SESSION == 1 ]]
    '
    for file in etc/zsh* etc/zprofile; do /bin/zsh -fn "$file"; done
    /bin/zsh -fec '
      setopt rcs globalrcs
      source etc/zshenv
      [[ $SHARED == "a b" && $LOCAL == zsh && $ZDOTDIR == "$HOME/config" ]]
    '
    sw/bin/nh help darwin > help
    grep -F 'darwin {' help
    test "$(sw/bin/nh --verbose search 'two words')" = $'--verbose\nsearch\ntwo words'
    touch "$out"
  ''
