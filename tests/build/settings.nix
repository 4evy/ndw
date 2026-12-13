{
  lib,
  pkgs,
  scripts,
}:
let
  inherit (lib.darwin) settings;
  mismatches = settings.read.readsBack settings.catalog;
  leaves = settings.module.settingsIn settings.catalog;
  renderExamples =
    { path, entry, ... }:
    let
      name = lib.concatStringsSep "." path;
    in
    assert lib.assertMsg (entry.codec.examples != [ ]) "Missing setting examples for ${name}";
    lib.concatMapStringsSep "\n" (
      value:
      assert lib.assertMsg (entry.option.type.check value) "Invalid setting example for ${name}";
      ''
        # ${name}
        (
          :
          ${settings.render.script (entry.plan value)}
        )
      ''
    ) entry.codec.examples;
  # Parsing the scripts needs no live preferences or snapshot dependencies
  examples = pkgs.writeText "settings-examples.sh" (
    builtins.unsafeDiscardStringContext (lib.concatMapStringsSep "\n" renderExamples leaves)
  );
  key = settings.user "org.ndw.test" "flags";
  rendered = settings.render.script (
    with settings.ops;
    [
      (restart "test-process")
      (writeFlags key 3 2 0)
      (notify "updated")
      (restartDiscarding "test-process")
      (notify "updated")
      (afterwards "echo finished")
    ]
  );
  # Render against named commands in this shell, without touching preferences
  run = pkgs.writeShellScript "mock-preferences" (
    ''
      set -eu
      defaults() {
        case "$1" in
          read) echo 0009 ;;
          write) echo "$*"; return "$status" ;;
          *) exit 99 ;;
        esac
      }
      notifyutil() { echo "notify $*"; }
      killall() { echo "restart $*"; }
    ''
    +
      lib.replaceStrings
        [ "/usr/bin/defaults" "/usr/bin/notifyutil" "/usr/bin/killall" ]
        [ "defaults" "notifyutil" "killall" ]
        rendered
  );
  plist = import ../../lib/plist {
    inherit lib;
    tagged = true;
  };
  sample = pkgs.writeText "sample.plist" (
    plist.document {
      ignored = "no";
      number = 9007199254740993;
      real = {
        _real = 1;
      };
      nested = [
        true
        false
        "a<&"
        { _data = "AQID"; }
      ];
    }
  );
in
assert lib.assertMsg (mismatches == [ ]) (lib.concatLines mismatches);
pkgs.runCommand "darwin-settings-test" { nativeBuildInputs = [ pkgs.jq ]; } ''
  set -euo pipefail
  echo "Parsing ${toString (lib.length leaves)} settings with the macOS and Nix Bash parsers"
  /bin/bash -n ${examples}
  bash -n ${examples}

  status=0 ${run} > actual
  diff -u - actual <<'EOF'
  write org.ndw.test flags -int 10
  notify -p updated
  restart -KILL -- test-process
  finished
  EOF
  if status=1 ${run} > actual 2> error; then exit 1; fi
  grep -F 'writeFlags failed for org.ndw.test.flags' error
  test "$(cat actual)" = "write org.ndw.test flags -int 10"

  # Exercise the native JXA reader on a synthetic collection directory
  /usr/bin/plutil -convert binary1 -o - -- ${sample} > sample.plist
  printf ' [1,2]\n' > reader
  printf ' plain text\n' > raw
  cat > manifest.json <<'EOF'
  {
    "domains":[
      {"id":"test","file":"sample.plist","keys":["number","real","nested","missing"]},
      {"id":"missing","file":"absent.plist","keys":["missing"]}
    ],
    "reads":[{"option":"example","file":"reader"},{"option":"text","file":"raw"}],
    "snapshots":[{"option":"backup","directory":"snapshot"}]
  }
  EOF
  /usr/bin/osascript -l JavaScript ${scripts}/preferences.js "$PWD" > state
  grep -F '"number":9007199254740993' state
  grep -F '"real":1.0' state
  jq -e '
    (.domains.test | keys == ["nested","number","real"]) and
    .domains.missing == {} and
    .domains.test.nested == [true,false,"a<&","AQID"] and
    .reads.text == {raw:"plain text"} and
    .reads.example == {raw:"[1,2]",json:[1,2]} and
    .snapshots.backup == "snapshot"
  ' state
  touch "$out"
''
