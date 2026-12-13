# Interface adapted from Home Manager
# https://redirect.github.com/nix-community/home-manager/commit/e07373d2912055ee814b53067971ab098ac153d6
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
  cfg = config.programs.zsh.prezto;
  toggle = description: mkNullableOption lib.types.bool description // { example = true; };
in
{
  options.programs.zsh.prezto = {
    enable = lib.options.mkEnableOption "Prezto";

    package = lib.options.mkPackageOption pkgs "prezto" { default = "zsh-prezto"; };

    case.sensitive = lib.options.mkOption {
      type = lib.types.nullOr lib.types.bool;
      # See <https://github.com/nix-community/home-manager/issues/2255>
      default = true;
      example = true;
      description = "Match case in completions and history searches.";
    };

    color =
      mkDefaultOption (lib.types.nullOr lib.types.bool) true "Use color on terminals that support it."
      // {
        example = false;
      };

    pmodule.dirs =
      mkDefaultOption (lib.types.listOf lib.types.path) [ ]
        "Extra directories to search for Prezto modules.";

    extra.config = mkDefaultOption lib.types.lines "" "Commands to run before Prezto starts.";

    extra.modules =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ] "Zsh modules to load from `zshmodules(1)`."
      // {
        example = [
          "attr"
          "stat"
        ];
      };

    extra.functions =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ] "Zsh functions to load from `zshcontrib(1)`."
      // {
        example = [
          "zargs"
          "zmv"
        ];
      };

    pmodules = mkDefaultOption (lib.types.listOf lib.types.str) [
      "environment"
      "terminal"
      "editor"
      "history"
      "directory"
      "spectrum"
      "utility"
      "completion"
      "prompt"
    ] "Prezto modules in load order.";

    autosuggestions.color = mkNullableOption lib.types.str "Color for suggested commands." // {
      example = "fg=blue";
    };

    completions.ignored.hosts =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ]
        "Hosts in `/etc/hosts` to exclude from completion."
      // {
        example = [
          "0.0.0.0"
          "127.0.0.1"
        ];
      };

    editor = {
      keymap =
        mkDefaultOption (lib.types.nullOr (
          lib.types.enum [
            "emacs"
            "vi"
          ]
        )) "emacs" "Key bindings for the line editor."
        // {
          example = "vi";
        };

      dot.expansion = toggle "Expand `....` to `../..`.";

      prompt.context = toggle "Show the Zsh context in the prompt.";
    };

    git.submodule.ignore =
      mkNullableOption (lib.types.enum [
        "dirty"
        "untracked"
        "all"
        "none"
      ]) "Git submodule changes to ignore."
      // {
        example = "all";
      };

    gnu.utility.prefix =
      mkNullableOption lib.types.str "Prefix for GNU commands on non-GNU systems."
      // {
        example = "g";
      };

    history.substring = {
      found.color = mkNullableOption lib.types.str "Color for a matching history query." // {
        example = "fg=blue";
      };

      not.found.color = mkNullableOption lib.types.str "Color for an unmatched history query." // {
        example = "fg=red";
      };

      globbing.flags = mkNullableOption lib.types.str "Globbing flags for history searches.";
    };

    mac.os.dash.keyword =
      mkNullableOption lib.types.str "Keyword for `mand` to open manual pages in Dash."
      // {
        example = "manpages";
      };

    prompt = {
      theme =
        mkDefaultOption (lib.types.nullOr lib.types.str) "sorin"
          "Prompt theme, or `random` to choose one on terminals that support themes."
        // {
          example = "pure";
        };

      pwd.length =
        mkNullableOption (lib.types.enum [
          "short"
          "long"
          "full"
        ]) "Length of the working directory path in the prompt."
        // {
          example = "short";
        };

      show.return.val = toggle "Show exit codes and flag failures in prompts that support them.";
    };

    python = {
      virtualenv.auto.switch = toggle "Switch Python virtual environments when changing directories.";

      virtualenv.initialize = toggle "Start virtualenvwrapper when its dependencies are available.";
    };

    ruby.chruby.auto.switch = toggle "Switch Ruby versions when changing directories.";

    screen = {
      auto.start.local = toggle "Start a session automatically in local terminals.";

      auto.start.remote = toggle "Start a session automatically over SSH.";
    };

    ssh.identities =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ] "Identities to load into the SSH agent."
      // {
        example = [
          "id_rsa"
          "id_rsa2"
          "id_github"
        ];
      };

    syntax.highlighting = {
      highlighters =
        mkDefaultOption (lib.types.listOf lib.types.str) [ ]
          "Syntax highlighters to load alongside the main highlighter."
        // {
          example = [
            "main"
            "brackets"
            "pattern"
            "line"
            "cursor"
            "root"
          ];
        };

      styles = mkDefaultOption (lib.types.attrsOf lib.types.str) { } "Syntax styles by token type." // {
        example = {
          builtin = "bg=blue";
          command = "bg=blue";
          function = "bg=blue";
        };
      };

      pattern =
        mkDefaultOption (lib.types.attrsOf lib.types.str) { } "Highlighting styles by pattern."
        // {
          example = {
            "rm*-rf*" = "fg=white,bold,bg=red";
          };
        };
    };

    terminal = {
      auto.title = toggle "Set tab and window titles automatically.";

      window.title.format = mkNullableOption lib.types.str "Terminal window title format." // {
        example = "%n@%m: %s";
      };

      tab.title.format = mkNullableOption lib.types.str "Terminal tab title format." // {
        example = "%m: %s";
      };

      multiplexer.title.format =
        mkNullableOption lib.types.str "Title format for terminal multiplexers."
        // {
          example = "%s";
        };
    };

    tmux = {
      auto.start.local = toggle "Start a session automatically in local terminals.";

      auto.start.remote = toggle "Start a session automatically over SSH.";

      iterm.integration = toggle "Enable iTerm2 integration.";

      default.session.name = mkNullableOption lib.types.str "Name for new sessions." // {
        example = "YOUR DEFAULT SESSION NAME";
      };
    };

    utility.safe.ops = toggle ''
      Make `cp`, `ln`, `mv`, and `rm` prompt before overwriting or
      deleting files.
    '';
  };
  config = lib.modules.mkIf (config.programs.zsh.enable && cfg.enable) {
    programs.zsh = {
      profile.extra = lib.modules.mkBefore "source ${cfg.package}/share/zsh-prezto/runcoms/zprofile";
      login.extra = lib.modules.mkBefore "source ${cfg.package}/share/zsh-prezto/runcoms/zlogin";
      logout.extra = lib.modules.mkBefore "source ${cfg.package}/share/zsh-prezto/runcoms/zlogout";
      env.extra = lib.modules.mkAfter "source ${cfg.package}/share/zsh-prezto/runcoms/zshenv";
      init.content = lib.modules.mkOrder 850 (
        (lib.strings.concatStringsSep "\n") [
          (lib.darwin.zsh.mkZstyles {
            ":prezto:*:*" = {
              inherit (cfg) color;
              case-sensitive = cfg.case.sensitive;
            };
            ":prezto:load" = {
              pmodule-dirs = cfg.pmodule.dirs;
              zmodule = cfg.extra.modules;
              zfunction = cfg.extra.functions;
              pmodule = cfg.pmodules;
            };
            ":prezto:module:autosuggestions:color".found = cfg.autosuggestions.color;
            ":prezto:module:completion:*:hosts".etc-host-ignores = cfg.completions.ignored.hosts;
            ":prezto:module:editor" = {
              key-bindings = cfg.editor.keymap;
              dot-expansion = cfg.editor.dot.expansion;
              ps-context = cfg.editor.prompt.context;
            };
            ":prezto:module:git:status:ignore".submodules = cfg.git.submodule.ignore;
            ":prezto:module:gnu-utility".prefix = cfg.gnu.utility.prefix;
            ":prezto:module:history-substring-search:color" = {
              found = cfg.history.substring.found.color;
              not-found = cfg.history.substring.not.found.color;
              globbing-flags = cfg.history.substring.globbing.flags;
            };
            ":prezto:module:osx:man".dash-keyword = cfg.mac.os.dash.keyword;
            ":prezto:module:prompt" = {
              theme = cfg.prompt.theme;
              pwd-length = cfg.prompt.pwd.length;
              show-return-val = cfg.prompt.show.return.val;
            };
            ":prezto:module:python:virtualenv" = {
              auto-switch = cfg.python.virtualenv.auto.switch;
              initialize = cfg.python.virtualenv.initialize;
            };
            ":prezto:module:ruby:chruby".auto-switch = cfg.ruby.chruby.auto.switch;
            ":prezto:module:screen:auto-start" = {
              local = cfg.screen.auto.start.local;
              remote = cfg.screen.auto.start.remote;
            };
            ":prezto:module:ssh:load".identities = cfg.ssh.identities;
            ":prezto:module:syntax-highlighting" = {
              inherit (cfg.syntax.highlighting) highlighters styles pattern;
            };
            ":prezto:module:terminal".auto-title = cfg.terminal.auto.title;
            ":prezto:module:terminal:window-title".format = cfg.terminal.window.title.format;
            ":prezto:module:terminal:tab-title".format = cfg.terminal.tab.title.format;
            ":prezto:module:terminal:multiplexer-title".format = cfg.terminal.multiplexer.title.format;
            ":prezto:module:tmux:auto-start" = {
              local = cfg.tmux.auto.start.local;
              remote = cfg.tmux.auto.start.remote;
            };
            ":prezto:module:tmux:iterm".integrate = cfg.tmux.iterm.integration;
            ":prezto:module:tmux:session".name = cfg.tmux.default.session.name;
            ":prezto:module:utility".safe-ops = cfg.utility.safe.ops;
          })
          cfg.extra.config
          "source ${cfg.package}/share/zsh-prezto/init.zsh"
        ]
      );
    };
  };
}
