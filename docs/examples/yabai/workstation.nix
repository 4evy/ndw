{ lib, pkgs, ... }:
{
  imports = [
    ./spaces.nix
    ./rules.nix
    ./signals.nix
  ];

  my.yabai = {
    spaces = {
      # Inherit the global layout and gap on the first desktop
      code.index = 1;
      reading = {
        # Let another Mac move this Space without repeating its settings
        index = lib.modules.mkDefault 2;
        layout = "stack";
        windowGap = 0;
      };
    };

    rules = [
      {
        label = "editors";
        app = "^(Code|Xcode)$";
        space = "code";
      }
      {
        label = "browser";
        app = "^Safari$";
        space = "reading";
      }
      {
        # The later match overrides Safari's usual destination
        label = "local-preview";
        app = "^Safari$";
        title = "^Local Preview";
        space = "code";
      }
      {
        label = "utilities";
        # Match either full app name and let those windows float
        app = "^(Calculator|System Settings)$";
        manage = false;
      }
    ];

    hooks = {
      padding = {
        events = [
          "display_added"
          "display_removed"
          "system_woke"
        ];
        # Set the padding at login, even if the displays never change
        runAtStart = true;
        runtimeInputs = [ pkgs.jq ];
        # Two single quotes before ${edge} leave the expansion to Bash
        text = ''
          count=$(yabai -m query --displays id | jq 'length')
          padding=4
          if (( count > 1 )); then
            padding=16
          fi
          for edge in top bottom left right; do
            yabai -m config "''${edge}_padding" "$padding"
          done
        '';
      };

      space = {
        # Only the event supplies YABAI_SPACE_INDEX, so skip the login run
        events = [ "space_changed" ];
        runtimeInputs = [ pkgs.jq ];
        text = ''
          yabai -m query --spaces index,label,type --space "$YABAI_SPACE_INDEX" |
            jq -r '[.index, .label, .type] | @tsv' > "$HOME/Library/Caches/yabai-space"
        '';
      };
    };
  };
}
