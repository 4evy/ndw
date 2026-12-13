{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.fonts) packages;
  # A content change gets a new name. Equal fonts from different packages
  # share one copy, even when their original names differ
  fonts =
    pkgs.runCommand "system-fonts"
      {
        nativeBuildInputs = [ pkgs.findutils ];
      }
      ''
        set -o pipefail
        mkdir "$out"
        find -L ${lib.strings.escapeShellArgs packages} -type f \
          -iregex '.*\.\(ttf\|otf\|ttc\|otc\|dfont\)' -print0 |
          while IFS= read -r -d "" file; do
            hash=$(sha256sum < "$file")
            extension=''${file##*.}
            ln -sfn -- "$file" "$out/''${hash%% *}.''${extension,,}"
          done
      '';
in
{
  options.fonts.packages =
    lib.darwin.options.mkDefaultOption (lib.types.listOf lib.types.package) [ ] ''
      Font packages to install for all users in `/Library/Fonts/ndw`.
      When a font is removed, ndw preserves locally modified copies.
    ''
    // {
      example = lib.options.literalExpression "[ pkgs.nerd-fonts.jetbrains-mono ]";
    };

  config = {
    system.build.fonts = if packages == [ ] then pkgs.emptyDirectory else fonts;
    system.activation.steps.fonts = {
      deps = [ "run" ];
      runtimeInputs = [ pkgs.diffutils ];
      functions = ''
        fonts_check_directory() {
          if [[ -L /Library/Fonts || -L $fonts_dir || ( -e $fonts_dir && ( ! -d $fonts_dir || ! -O $fonts_dir ) ) ]]; then
            activation_fail "unexpected font directory $fonts_dir"
          fi
        }
      '';
      checks = ''
        fonts_dir=/Library/Fonts/ndw
        # The store directories themselves are the per-generation inventories
        declare -A fonts_previous=()
        fonts_install=()
        for previous_system in "''${activation_previous_systems[@]}"; do
          for font in "$previous_system/Fonts/"*; do
            name=''${font##*/}
            if [[ $name =~ ^[0-9a-f]{64}\.(ttf|otf|ttc|otc|dfont)$ ]]; then
              fonts_previous[$name]=$font
            fi
          done
        done
        fonts_current=("$system/Fonts/"*)
        if [[ -f ''${fonts_current[0]:-} ]] || (( ''${#fonts_previous[@]} )); then
          fonts_check_directory
        fi
        for font in "''${fonts_current[@]}"; do
          if [[ ! -f $font ]]; then continue; fi
          name=''${font##*/}
          target="$fonts_dir/$name"
          if [[ -e $target || -L $target ]]; then
            if [[ ! -v 'fonts_previous[$name]' || -L $target || ! -f $target ]] || ! cmp -s -- "$font" "$target"; then
              activation_fail "refusing to overwrite unmanaged or changed font $target"
            fi
          else
            fonts_install+=("$font")
          fi
          unset 'fonts_previous[$name]'
        done
      '';
      text = ''
        (
          if (( ''${#fonts_install[@]} || ''${#fonts_previous[@]} )); then fonts_check_directory; fi
          if (( ''${#fonts_install[@]} )); then
            if [[ ! -d $fonts_dir ]]; then install -d -m755 -- "$fonts_dir"; fi
            temporary=$(mktemp --tmpdir="$fonts_dir" .ndw.XXXXXXXX)
            trap 'rm -f -- "$temporary"' EXIT
            for font in "''${fonts_install[@]}"; do
              install -m644 -- "$font" "$temporary"
              mv -T --update=none-fail -- "$temporary" "$fonts_dir/''${font##*/}"
            done
          fi
          for name in "''${!fonts_previous[@]}"; do
            target="$fonts_dir/$name"
            if [[ -f $target && ! -L $target ]] && cmp -s -- "''${fonts_previous[$name]}" "$target"; then
              rm -- "$target"
            fi
          done
        )
      '';
    };
    system.activation.steps.launchd.deps = [ "fonts" ];
  };
}
