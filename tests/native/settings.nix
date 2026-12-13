{
  lib,
  pkgs,
  tools,
}:
let
  inherit (lib.darwin) settings;
  temporary = settings.user "~/test preferences";
  nativeWrites = settings.render.script (
    with settings.ops;
    [
      (write (temporary "nested") {
        "-literal" = [
          true
          1
          "a<&"
        ];
        ratio = 0.123456789;
      })
      (writeFlags (temporary "flags") 3 2 8)
      (write (temporary "a.b") "new")
    ]
  );
  restore = settings.render.script [
    (settings.ops.restore (temporary "a.b") "backup.plist")
  ];
  collect = settings.collect {
    tree.example = settings.setting {
      ui = [ "Test" ];
      storage = temporary "flags";
      value = settings.number {
        min = 0;
        max = 255;
      };
    };
  };
in
# The Nix build sandbox cannot write preferences even under TMPDIR
pkgs.writeShellApplication {
  name = "test-darwin-settings";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.jq
    tools
  ];
  text = ''
    work=$(mktemp --directory --tmpdir ndw-preferences.XXXXXXXX)
    trap 'rm --recursive -- "$work"' EXIT
    cd "$work"
    key=applications.finder.settings.advanced.showAllFilenameExtensions
    printf '{ %s = true; }\n' "$key" > 'input file.nix'
    darwin-settings-apply --dry-run set "$key" true > set.sh
    darwin-settings-apply --dry-run config 'input file.nix' > config.sh
    cmp set.sh config.sh
    grep -F 'defaults write NSGlobalDomain AppleShowAllExtensions' set.sh
    /bin/bash -n set.sh
    if darwin-settings-capture "$key" invalid 2> error; then exit 1; fi
    grep -F "isn't a snapshot setting" error
    test ! -e invalid
    darwin-settings-current --only ndw.no-such-setting --all 'output file.nix' 2> summary
    grep -F '0 settings read' summary
    test "$(tr -d '[:space:]' < 'output file.nix')" = '{}'
    ln -s 'input file.nix' link
    if darwin-settings-current --only ndw.no-such-setting link 2> error; then exit 1; fi
    grep -F 'refusing to replace' error
    test -L link

    export HOME="$PWD"
    domain="$HOME/test preferences"
    /usr/bin/defaults write "$domain" keep -string untouched
    /usr/bin/defaults write "$domain" a.b -string old
    /usr/bin/defaults export "$domain" "$PWD/backup.plist"
    ${nativeWrites}
    test "$(/usr/bin/defaults read "$domain" a.b)" = new
    test "$(/usr/bin/defaults read "$domain" flags)" = 10
    ${restore}
    test "$(/usr/bin/defaults read "$domain" a.b)" = old
    /usr/bin/defaults export "$domain" - | /usr/bin/plutil -convert json -o - -- - | jq -e '
      .keep == "untouched" and .nested["-literal"] == [true,1,"a<&"]
      and .nested.ratio == 0.123456789 and .flags == 10
    '
    printf invalid > backup.plist
    if /bin/bash -eu ${pkgs.writeText "restore.sh" restore} 2> error; then exit 1; fi
    grep -F 'restore failed' error
    test "$(/usr/bin/defaults read "$domain" a.b)" = old

    /bin/bash ${pkgs.writeText "collect.sh" collect} |
      jq -e '.domains["~/test preferences|false|user"] == {flags:10}'
  '';
}
