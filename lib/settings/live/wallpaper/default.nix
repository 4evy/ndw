{ lib, settingsScripts }:
let
  q = lib.strings.escapeShellArg;
in
{
  # Stage assets alongside their destination. Concurrent downloads must
  # never share temporary files or overwrite an existing destination
  downloadWallpaper =
    {
      url,
      to,
      member ? null,
    }:
    assert lib.asserts.assertMsg (lib.darwin.paths.isRelativeFile to)
      "Wallpaper assets need a relative path below the home directory";
    ''
      (
        set -e
        dest="$HOME"/${q to}
        if [[ -f $dest && -s $dest ]]; then exit 0; fi
        directory=''${dest%/*}
        /bin/mkdir -p -- "$directory"
        work=$(/usr/bin/mktemp -d -- "$directory/.darwin-download.XXXXXXXX")
        trap '/bin/rm -rf -- "$work"' EXIT
        /usr/bin/curl --disable --fail --silent --show-error --location \
          --proto '=https' --proto-redir '=https' --globoff \
          --output "$work/download" -- ${q url}
        ${
          if member == null then
            ''asset="$work/download"''
          else
            ''
              asset="$work/asset"
              /usr/bin/env -u UNZIP -u UNZIPOPT /usr/bin/unzip -p "$work/download" ${q member} > "$asset"
            ''
        }
        if [[ ! -s $asset ]]; then
          printf >&2 'error: empty wallpaper asset for %s\n' "$dest"
          exit 1
        fi
        ${settingsScripts}/bin/mv --update=none-fail --no-target-directory -- "$asset" "$dest"
      )
    '';

  /**
    Generate a command updating WallpaperAgent's plist store

    Accept `all` for one choice on every display and Space, or `spaces` mapping
    Mission Control Desktop numbers to choices. Each choice supplies `provider`,
    `configuration` (a dictionary or null), and `options` (a dictionary), with
    an optional Photos `album` name or UUID. Desktop numbering starts at 1 on
    each display. A choice for a missing Desktop produces a runtime warning

    An `all` choice resets per-display and per-Space overrides. A `spaces`
    choice preserves unspecified Desktops' previous choices or the existing
    fallback. Replace the store file atomically. This helper does not download
    wallpaper assets or restart WallpaperAgent. The catalog composes those
    operations

    Evaluation generates shell source and store files. Run the command in the
    intended user's macOS session. Resolving a Photos album name requires access
    to that user's Photos library

    # Inputs

    `wanted`
    : Attribute set with optional `all` and `spaces` choices

    # Type

    ```
    wallpaper :: AttrSet -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.live.wallpaper` usage example

    ```nix
    s.live.wallpaper {
      all = {
        provider = "com.apple.wallpaper.choice.color";
        configuration = {
          type = "systemColor";
          systemColor.plum = {};
        };
        options = {};
      };
    }
    ```

    :::
  */
  wallpaper = import ./store.nix { inherit lib settingsScripts; };
}
