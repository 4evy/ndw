# Home Manager option names for the system-wide shell modules
# https://redirect.github.com/nix-community/home-manager/commit/e07373d2912055ee814b53067971ab098ac153d6
{ lib, options, ... }:
let
  # mkAliasOptionModule forwards override priorities but loses mkOrder when
  # merging startup fragments with completion, plugins and other ndw hooks
  aliases =
    prefix:
    lib.attrsets.mapAttrsToList (
      from: to:
      let
        path = name: lib.strings.splitString "." "programs.${prefix}.${name}";
        source = lib.attrsets.getAttrFromPath (path from) options;
        target = lib.attrsets.getAttrFromPath (path to) options;
        forward =
          def:
          lib.modules.mkDefinition {
            inherit (def) file;
            value = lib.modules.mkOverride source.highestPrio (
              if def ? priority then lib.modules.mkOrder def.priority def.value else def.value
            );
          };
      in
      {
        options = lib.attrsets.setAttrByPath (path from) (
          lib.options.mkOption {
            inherit (target) type;
            description = "Alias of {option}`programs.${prefix}.${to}`.";
            apply = _: target.value;
          }
        );
        config = lib.attrsets.setAttrByPath (path to) (
          lib.modules.mkMerge (lib.lists.map forward source.definitionsWithLocations)
        );
      }
    );
  common = {
    enableCompletion = "completion.enable";
    sessionVariables = "session.variables";
    shellAliases = "shell.aliases";
    profileExtra = "profile.extra";
    logoutExtra = "logout.extra";
  };
in
{
  imports =
    aliases "bash" (
      common
      // {
        historySize = "history.size";
        historyFile = "history.file.path";
        historyFileSize = "history.file.size";
        historyControl = "history.control";
        historyIgnore = "history.ignore";
        shellOptions = "shell.options";
        initExtra = "init.extra";
        bashrcExtra = "bashrc.extra";
      }
    )
    ++ aliases "zsh" (
      common
      // {
        dotDir = "dot.dir";
        shellGlobalAliases = "shell.global.aliases";
        dirHashes = "dir.hashes";
        completionInit = "completion.init";
        defaultKeymap = "default.keymap";
        initContent = "init.content";
        envExtra = "env.extra";
        loginExtra = "login.extra";
        localVariables = "local.variables";
        setOptions = "set.options";
        siteFunctions = "site.functions";

        "history.ignorePatterns" = "history.ignore.patterns";
        "history.ignoreDups" = "history.ignore.dups";
        "history.ignoreAllDups" = "history.ignore.all.dups";
        "history.saveNoDups" = "history.duplicates.save.ignore";
        "history.findNoDups" = "history.duplicates.find.ignore";
        "history.ignoreSpace" = "history.ignore.space";
        "history.expireDuplicatesFirst" = "history.expire.duplicates.first";
        "historySubstringSearch.enable" = "history.substring.search.enable";
        "historySubstringSearch.searchUpKey" = "history.substring.search.up.keys";
        "historySubstringSearch.searchDownKey" = "history.substring.search.down.keys";

        "syntaxHighlighting.enable" = "syntax.highlighting.enable";
        "syntaxHighlighting.package" = "syntax.highlighting.package";
        "syntaxHighlighting.highlighters" = "syntax.highlighting.highlighters";
        "syntaxHighlighting.patterns" = "syntax.highlighting.patterns";
        "syntaxHighlighting.styles" = "syntax.highlighting.styles";
        "fastSyntaxHighlighting.enable" = "fast.syntax.highlighting.enable";
        "fastSyntaxHighlighting.package" = "fast.syntax.highlighting.package";
        "fastSyntaxHighlighting.theme" = "fast.syntax.highlighting.theme";
        "fastSyntaxHighlighting.settings" = "fast.syntax.highlighting.settings";
        "oh-my-zsh.enable" = "oh.my.zsh.enable";
        "oh-my-zsh.package" = "oh.my.zsh.package";
        "oh-my-zsh.plugins" = "oh.my.zsh.plugins";
        "oh-my-zsh.custom" = "oh.my.zsh.custom";
        "oh-my-zsh.theme" = "oh.my.zsh.theme";
        "oh-my-zsh.extraConfig" = "oh.my.zsh.extra.config";
        "zsh-abbr.enable" = "zsh.abbr.enable";
        "zsh-abbr.package" = "zsh.abbr.package";
        "zsh-abbr.abbreviations" = "zsh.abbr.abbreviations";
        "zsh-abbr.globalAbbreviations" = "zsh.abbr.global.abbreviations";
      }
    )
    ++ aliases "zsh.prezto" {
      caseSensitive = "case.sensitive";
      pmoduleDirs = "pmodule.dirs";
      extraConfig = "extra.config";
      extraModules = "extra.modules";
      extraFunctions = "extra.functions";
      "completions.ignoredHosts" = "completions.ignored.hosts";
      "editor.dotExpansion" = "editor.dot.expansion";
      "editor.promptContext" = "editor.prompt.context";
      "git.submoduleIgnore" = "git.submodule.ignore";
      "gnuUtility.prefix" = "gnu.utility.prefix";
      "historySubstring.foundColor" = "history.substring.found.color";
      "historySubstring.notFoundColor" = "history.substring.not.found.color";
      "historySubstring.globbingFlags" = "history.substring.globbing.flags";
      "macOS.dashKeyword" = "mac.os.dash.keyword";
      "prompt.pwdLength" = "prompt.pwd.length";
      "prompt.showReturnVal" = "prompt.show.return.val";
      "python.virtualenvAutoSwitch" = "python.virtualenv.auto.switch";
      "python.virtualenvInitialize" = "python.virtualenv.initialize";
      "ruby.chrubyAutoSwitch" = "ruby.chruby.auto.switch";
      "screen.autoStartLocal" = "screen.auto.start.local";
      "screen.autoStartRemote" = "screen.auto.start.remote";
      "syntaxHighlighting.highlighters" = "syntax.highlighting.highlighters";
      "syntaxHighlighting.styles" = "syntax.highlighting.styles";
      "syntaxHighlighting.pattern" = "syntax.highlighting.pattern";
      "terminal.autoTitle" = "terminal.auto.title";
      "terminal.windowTitleFormat" = "terminal.window.title.format";
      "terminal.tabTitleFormat" = "terminal.tab.title.format";
      "terminal.multiplexerTitleFormat" = "terminal.multiplexer.title.format";
      "tmux.autoStartLocal" = "tmux.auto.start.local";
      "tmux.autoStartRemote" = "tmux.auto.start.remote";
      "tmux.itermIntegration" = "tmux.iterm.integration";
      "tmux.defaultSessionName" = "tmux.default.session.name";
      "utility.safeOps" = "utility.safe.ops";
    };
}
