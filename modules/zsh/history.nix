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
  isShellPath = path: lib.strings.hasPrefix "/" path || lib.strings.hasInfix "$" path;
  historyDir =
    if cfg.dot.dir != null && isShellPath cfg.dot.dir then
      lib.strings.removeSuffix "/" cfg.dot.dir
    else
      "$HOME";
  bindSearch =
    direction: keys:
    lib.strings.concatMapStringsSep "\n" (
      key: "bindkey ${shell.doubleQuote key} history-substring-search-${direction}"
    ) (lib.lists.toList keys);
  history = {
    APPEND_HISTORY = cfg.history.append;
    HIST_IGNORE_DUPS = cfg.history.ignore.dups;
    HIST_IGNORE_ALL_DUPS = cfg.history.ignore.all.dups;
    HIST_SAVE_NO_DUPS = cfg.history.duplicates.save.ignore;
    HIST_FIND_NO_DUPS = cfg.history.duplicates.find.ignore;
    HIST_IGNORE_SPACE = cfg.history.ignore.space;
    HIST_EXPIRE_DUPS_FIRST = cfg.history.expire.duplicates.first;
    SHARE_HISTORY = cfg.history.share;
    EXTENDED_HISTORY = cfg.history.extended;
  }
  // lib.attrsets.optionalAttrs (cfg.autocd != null) { AUTO_CD = cfg.autocd; };
in
{
  options.programs.zsh.history = {
    append = mkDefaultOption lib.types.bool false "Append to the history file when Zsh exits.";
    size = mkDefaultOption lib.types.int 10000 "Maximum history entries to keep in memory.";
    save = mkDefaultOption lib.types.int cfg.history.size "Maximum history entries to save to disk.";
    path =
      mkDefaultOption lib.types.str "${historyDir}/.zsh_history"
        "Zsh history file, with shell variables expanded at startup.";
    ignore.patterns =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ]
        "Command patterns to exclude from Zsh history.";
    ignore.dups = mkDefaultOption lib.types.bool true "Skip consecutive repeats of the same command.";
    ignore.all.dups =
      mkDefaultOption lib.types.bool false
        "Keep only the latest occurrence of a repeated command.";
    duplicates.save.ignore =
      mkDefaultOption lib.types.bool false
        "Save only one copy of each command to the history file.";
    duplicates.find.ignore =
      mkDefaultOption lib.types.bool false
        "Skip duplicates in history searches.";
    ignore.space = mkDefaultOption lib.types.bool true "Skip commands that start with a space.";
    expire.duplicates.first =
      mkDefaultOption lib.types.bool false
        "Discard duplicates before other history entries.";
    extended = mkDefaultOption lib.types.bool false "Include timestamps in the history file.";
    share = mkDefaultOption lib.types.bool true "Share command history across Zsh sessions.";
  };
  options.programs.zsh.history.substring.search = {
    enable = lib.options.mkEnableOption "Zsh history substring search";
    up.keys = mkDefaultOption (lib.types.either lib.types.str (lib.types.listOf lib.types.str)) [
      "^[[A"
    ] "Keys to search toward older history entries.";
    down.keys = mkDefaultOption (lib.types.either lib.types.str (lib.types.listOf lib.types.str)) [
      "^[[B"
    ] "Keys to search toward newer history entries.";
  };
  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = isShellPath cfg.history.path;
        message = "programs.zsh.history.path must be absolute or contain a shell variable";
      }
    ];
    programs.zsh.set.options = [
      "HIST_FCNTL_LOCK"
    ]
    ++ lib.attrsets.mapAttrsToList (name: enabled: if enabled then name else "NO_${name}") history;
    programs.zsh.init.content = lib.modules.mkMerge [
      (mkOrder 910 ''
        ${lib.strings.toShellVars (
          {
            HISTSIZE = cfg.history.size;
            SAVEHIST = cfg.history.save;
          }
          // lib.attrsets.optionalAttrs (cfg.history.ignore.patterns != [ ]) {
            HISTORY_IGNORE = "(${lib.strings.concatStringsSep "|" cfg.history.ignore.patterns})";
          }
        )}
        HISTFILE=${shell.doubleQuote cfg.history.path}
        [[ -d ''${HISTFILE:h} ]] || ${pkgs.coreutils}/bin/mkdir --parents -- "''${HISTFILE:h}"
      '')
      (mkIf cfg.history.substring.search.enable (
        mkOrder 1250 ''
          source ${pkgs.zsh-history-substring-search}/share/zsh-history-substring-search/zsh-history-substring-search.zsh
          ${bindSearch "up" cfg.history.substring.search.up.keys}
          ${bindSearch "down" cfg.history.substring.search.down.keys}
        ''
      ))
    ];
  };
}
