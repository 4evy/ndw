{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.modules) mkIf mkOrder;
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.programs.zsh;
  shell = lib.darwin.shell;
  variables =
    values: lib.strings.toShellVars (lib.attrsets.filterAttrs (_: value: value != null) values);
  strings = lib.types.listOf lib.types.str;
  values = lib.types.attrsOf lib.types.str;
  plugin = lib.types.submodule (
    { config, ... }: {
      imports = [ (lib.modules.mkRenamedOptionModule [ "completions" ] [ "functions" ]) ];
      options = {
        name = lib.options.mkOption {
          type = lib.types.str;
          description = "Plugin name used to derive the default script path.";
        };
        src = lib.options.mkOption {
          type = lib.types.path;
          description = "Root directory of the plugin.";
        };
        file =
          mkDefaultOption lib.types.str "${config.name}.plugin.zsh"
            "Plugin script path relative to `src`.";
        functions = mkDefaultOption strings [ ] "Extra directories to add to `fpath`, relative to `src`.";
      };
    }
  );
  # compinit checks the parent of each fpath entry. Put plugin roots under
  # an immutable directory, since /nix/store can be group-writable
  roots = pkgs.linkFarm "zsh-plugins" (
    lib.lists.imap0 (index: item: {
      name = lib.toString index;
      path = item.src;
    }) cfg.plugins
  );
  plugins = lib.lists.imap0 (
    index: item: item // { src = "${roots}/${lib.toString index}"; }
  ) cfg.plugins;
  # Discover packaged functions before compinit, even for completion-only plugins
  pluginPaths =
    item:
    let
      root = lib.strings.escapeShellArg "${item.src}";
      addFunctionDir =
        path:
        let
          dir = lib.strings.escapeShellArg "${item.src}/${path}";
        in
        "if [[ -d ${dir} ]]; then fpath+=(${dir}); fi";
    in
    ''
      path+=(${root})
      fpath+=(${root})
      ${addFunctionDir "share/zsh/plugins/${item.name}"}
      ${addFunctionDir "share/zsh/site-functions"}
      ${addFunctionDir "share/zsh/vendor-completions"}
    '';
  functions = lib.lists.concatMap (
    item: lib.lists.map (path: "${item.src}/${path}") item.functions
  ) plugins;
  highlighting = cfg.syntax.highlighting;
  fast = cfg.fast.syntax.highlighting;
  suggestions = cfg.autosuggestion;
  omz = cfg.oh.my.zsh;
  abbreviation = cfg.zsh.abbr;
  pairs =
    values:
    lib.lists.concatLists (
      lib.attrsets.mapAttrsToList (name: value: [
        name
        value
      ]) values
    );
in
{
  imports = [ ./prezto.nix ];
  options.programs.zsh = {
    plugins =
      mkDefaultOption (lib.types.listOf plugin) [ ]
        "Plugins to load in interactive shells, including completion-only plugins.";
    syntax.highlighting = {
      enable = lib.options.mkEnableOption "Zsh syntax highlighting";
      package = lib.options.mkPackageOption pkgs "zsh-syntax-highlighting" { };
      highlighters = mkDefaultOption strings [ ] "Highlighters to load alongside the main highlighter.";
      styles = mkDefaultOption values { } "Highlighting styles by token type.";
      patterns = mkDefaultOption values { } "Patterns to highlight on the command line.";
    };
    fast.syntax.highlighting = {
      enable = lib.options.mkEnableOption "fast Zsh syntax highlighting";
      package = lib.options.mkPackageOption pkgs "zsh-fast-syntax-highlighting" { };
      theme = lib.darwin.options.mkNullableOption lib.types.str "Theme to load with `fast-theme`.";
      settings = mkDefaultOption values { } "Extra entries for `FAST_HIGHLIGHT`.";
    };
    autosuggestion = {
      enable = lib.options.mkEnableOption "Zsh autosuggestions";
      highlight = lib.darwin.options.mkNullableOption lib.types.str "Style for suggested text.";
      strategy = mkDefaultOption (lib.types.listOf (
        lib.types.enum [
          "history"
          "completion"
          "match_prev_cmd"
        ]
      )) [ "history" ] "Suggestion sources in search order.";
    };
    oh.my.zsh = {
      enable = lib.options.mkEnableOption "Oh My Zsh";
      package = lib.options.mkPackageOption pkgs "oh-my-zsh" { };
      plugins = mkDefaultOption strings [ ] "Oh My Zsh plugins in load order.";
      custom = mkDefaultOption lib.types.str "" "Directory for custom Oh My Zsh plugins and themes.";
      theme = mkDefaultOption lib.types.str "" "Prompt theme for Oh My Zsh.";
      extra.config = mkDefaultOption lib.types.lines "" "Settings to apply before loading Oh My Zsh.";
    };
    zsh.abbr = {
      enable = lib.options.mkEnableOption "Zsh abbreviations";
      package = lib.options.mkPackageOption pkgs "zsh-abbr" { };
      abbreviations = mkDefaultOption values { } "Abbreviations to expand in command position.";
      global.abbreviations =
        mkDefaultOption values { }
          "Global abbreviations that expand anywhere on the command line.";
    };
  };
  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = !(highlighting.enable && fast.enable);
        message = "Enable only one Zsh syntax highlighter";
      }
      {
        assertion = !(omz.enable && cfg.prezto.enable);
        message = "Enable only one of Oh My Zsh and Prezto";
      }
    ];
    programs.zsh.syntax.highlighting.highlighters = mkIf highlighting.enable [ "main" ];
    programs.zsh.init.content = lib.modules.mkMerge [
      (mkIf (plugins != [ ]) (
        mkOrder 560 ''
          ${lib.strings.concatMapStringsSep "\n" pluginPaths plugins}
          ${lib.strings.optionalString (functions != [ ]) "fpath+=(${lib.strings.escapeShellArgs functions})"}
        ''
      ))
      (mkIf suggestions.enable (
        mkOrder 700 ''
          source ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh
          ${variables {
            ZSH_AUTOSUGGEST_STRATEGY = if suggestions.strategy == [ ] then null else suggestions.strategy;
            ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE = suggestions.highlight;
          }}
        ''
      ))
      (mkIf omz.enable (
        mkOrder 800 ''
          ${lib.strings.toShellVars { ZSH = "${omz.package}/share/oh-my-zsh"; }}
          ZSH_CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/oh-my-zsh"
          [[ -d $ZSH_CACHE_DIR ]] || ${pkgs.coreutils}/bin/mkdir --parents -- "$ZSH_CACHE_DIR"
          ${omz.extra.config}
          ${variables {
            plugins = if omz.plugins == [ ] then null else omz.plugins;
            ZSH_THEME = if omz.theme == "" then null else omz.theme;
          }}
          ${lib.strings.optionalString (omz.custom != "") "ZSH_CUSTOM=${shell.doubleQuote omz.custom}"}
          source "$ZSH/oh-my-zsh.sh"
        ''
      ))
      (mkOrder 900 (
        lib.strings.concatMapStringsSep "\n" (
          item:
          let
            file = lib.strings.escapeShellArg "${item.src}/${item.file}";
          in
          "if [[ -f ${file} ]]; then source ${file}; fi"
        ) plugins
      ))
      (mkIf abbreviation.enable (
        mkOrder 920 ''
          source ${abbreviation.package}/share/zsh/zsh-abbr/zsh-abbr.plugin.zsh
          ${lib.strings.concatMapAttrsStringSep "\n" (
            name: value:
            lib.strings.escapeShellArgs [
              "abbr"
              "${name}=${value}"
            ]
          ) abbreviation.abbreviations}
          ${lib.strings.concatMapAttrsStringSep "\n" (
            name: value:
            lib.strings.escapeShellArgs [
              "abbr"
              "-g"
              "${name}=${value}"
            ]
          ) abbreviation.global.abbreviations}
        ''
      ))
      (mkIf highlighting.enable (
        mkOrder 1200 ''
          source ${highlighting.package}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
          ${variables {
            ZSH_HIGHLIGHT_HIGHLIGHTERS = highlighting.highlighters;
          }}
          ${lib.strings.concatMapAttrsStringSep "\n" (
            name: value:
            "ZSH_HIGHLIGHT_STYLES[${lib.strings.escapeShellArg name}]=${lib.strings.escapeShellArg value}"
          ) highlighting.styles}
          ZSH_HIGHLIGHT_PATTERNS+=(${lib.strings.escapeShellArgs (pairs highlighting.patterns)})
        ''
      ))
      (mkIf fast.enable (
        mkOrder 1200 ''
          source ${fast.package}/share/zsh/plugins/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh
          ${lib.strings.optionalString (fast.theme != null) (
            lib.strings.escapeShellArgs [
              "fast-theme"
              "-q"
              fast.theme
            ]
          )}
          FAST_HIGHLIGHT+=(${lib.strings.escapeShellArgs (pairs fast.settings)})
        ''
      ))
    ];
  };
}
