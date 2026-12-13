{ lib }:
lib.darwin.runTest {
  name = "activation";
  machine = { pkgs, ... }: {
    environment = {
      files."ndw-test".text = "first";
      system.packages = [
        (pkgs.writeTextFile {
          name = "test-application";
          destination = "/Applications/NDW Test.app/Contents/marker";
          text = "installed";
        })
      ];
    };
    launchd.daemons.ndw-test = {
      config.RunAtLoad = true;
      script = "echo started >> /var/tmp/ndw-service";
    };
    system.defaults.CustomSystemPreferences."/Library/Preferences/org.ndw.test".Generation = 1;
    system.activation.content = "echo switched >> /var/tmp/ndw-hook";
  };
  testScript =
    { machine, ... }:
    let
      broken = machine.extendModules {
        modules = [
          {
            environment.files."ndw-pending".text = "partial";
            system.activation.steps.failure = {
              deps = [ "extra" ];
              text = "exit 42";
            };
          }
        ];
      };
      second = lib.darwin.system {
        modules = [
          {
            environment.files."ndw-test".text = "second";
            system.defaults.CustomSystemPreferences."/Library/Preferences/org.ndw.test".Generation = 2;
          }
        ];
      };
    in
    ''
      profile=/nix/var/nix/profiles/system
      state=/nix/var/nix/gcroots/darwin
      bundle='/Applications/Nix Apps/NDW Test.app'
      marker="$bundle/Contents/marker"
      neighbor='/Applications/Nix Apps/ndw-unrelated'
      job=/Library/LaunchDaemons/org.nixos.ndw-test.plist
      service=system/org.nixos.ndw-test
      boot=/Library/LaunchDaemons/org.nixos.activate-system.plist
      pending=${broken.system}
      next=${second.system}

      absent() {
        local path
        for path in "$@"; do
          if [[ -e $path || -L $path ]]; then
            echo "Unexpected path: $path" >&2
            return 1
          fi
        done
      }

      echo 'Confirm that checks, previews and refused switches do not deploy'
      absent /etc/ndw-test /etc/ndw-pending "$job" "$boot" "$bundle" "$neighbor" \
        /var/tmp/ndw-hook /var/tmp/ndw-service
      "$darwin" check --store-path "$system"
      test "$("$darwin" switch --dry --store-path "$system")" = "$system"
      expect_failure 'activation cancelled' "$darwin" switch --ask --store-path "$system" </dev/null
      printf foreign > /etc/ndw-test
      expect_failure 'unmanaged file' "$darwin" switch --store-path "$system"
      test "$(cat /etc/ndw-test)" = foreign
      rm /etc/ndw-test
      absent "$job" "$boot" "$bundle" "$profile" "$state/incoming" "$state/current" \
        "$state/pending/''${system##*/}" /run/current-system /var/tmp/ndw-hook /var/tmp/ndw-service

      echo 'Switch and verify the installed system'
      "$darwin" switch --store-path "$system"
      test "$profile" -ef "$system"
      test "$state/current" -ef "$system"
      test /nix/var/nix/gcroots/current-system -ef "$system"
      test /run/current-system -ef "$system"
      test "$(readlink -f /run)" = /private/var/run
      test -L /etc/ndw-test
      test "$(cat /etc/ndw-test)" = first
      test ! -L "$bundle"
      test "$(cat "$marker")" = installed
      test "$(stat -c '%u' "$marker")" = 0
      test "$(stat -c '%u:%a' "$job")" = 0:644
      /bin/launchctl print "$service" >/dev/null
      wait_until_succeeds test -s /var/tmp/ndw-service
      test "$(cat /var/tmp/ndw-service)" = started
      test "$(/usr/bin/defaults read /Library/Preferences/org.ndw.test Generation)" = 1
      printf keep > "$neighbor"

      echo 'Run the installed boot job through launchd after losing runtime state'
      rm /run/current-system /etc/ndw-test
      /bin/launchctl bootstrap system "$boot"
      wait_until_succeeds test /run/current-system -ef "$system"
      /bin/launchctl print system/org.nixos.activate-system >/dev/null
      test "$(cat /etc/ndw-test)" = first
      test "$(cat /var/tmp/ndw-hook)" = switched
      test "$(cat /var/tmp/ndw-service)" = started

      echo 'Recover from a failed generation without replaying switch hooks'
      chmod 600 "$job"
      expect_failure 'applying step failure (exit 42)' "$darwin" switch --store-path "$pending"
      test "$(stat -c '%u:%a' "$job")" = 0:644
      test "$(cat /var/tmp/ndw-service)" = started
      test "$profile" -ef "$system"
      test "$state/current" -ef "$system"
      test "$state/pending/''${pending##*/}" -ef "$pending"
      test "$(cat /etc/ndw-pending)" = partial
      rm /run/current-system /etc/ndw-test
      "$darwin" repair
      test /run/current-system -ef "$system"
      test "$(cat /etc/ndw-test)" = first
      absent /etc/ndw-pending "$state/incoming"
      test "$state/pending/''${pending##*/}" -ef "$pending"
      test "$(cat /var/tmp/ndw-hook)" = $'switched\nswitched'

      echo 'Remove owned jobs and applications, then roll back'
      "$darwin" switch --store-path "$next"
      test "$profile" -ef "$next"
      absent "$state/pending/''${pending##*/}" "$job" "$bundle"
      test "$(cat /etc/ndw-test)" = second
      test "$(cat "$neighbor")" = keep
      /bin/launchctl print system >/dev/null
      if /bin/launchctl print "$service" >/dev/null 2>&1; then
        echo "Service still registered after removal" >&2
        exit 1
      fi
      test "$(/usr/bin/defaults read /Library/Preferences/org.ndw.test Generation)" = 2
      "$darwin" generations | grep -E '^[[:space:]]*2 .*\(current\)'
      expect_failure 'cannot resolve generation' "$darwin" rollback --generation 99
      test "$profile" -ef "$next"
      rm /var/tmp/ndw-service
      "$darwin" rollback
      test "$profile" -ef "$system"
      test "$state/current" -ef "$system"
      test /run/current-system -ef "$system"
      test "$(cat /etc/ndw-test)" = first
      test "$(cat "$marker")" = installed
      test "$(cat "$neighbor")" = keep
      test "$(/usr/bin/defaults read /Library/Preferences/org.ndw.test Generation)" = 1
      /bin/launchctl print "$service" >/dev/null
      wait_until_succeeds test -s /var/tmp/ndw-service
      test "$(cat /var/tmp/ndw-service)" = started
      "$darwin" generations | grep -E '^[[:space:]]*1 .*\(current\)'
    '';
}
