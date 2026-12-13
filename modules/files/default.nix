{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  enabled = lib.attrsets.filterAttrs (_: file: file.enable) config.environment.files;
  files = lib.attrsets.mapAttrs' (_: file: lib.attrsets.nameValuePair file.target file) enabled;
  backupSuffixes = [
    ".before darwin"
    ".before-nix-darwin"
    ".orig"
  ];
  # Reserve both current and legacy restore paths on case-insensitive volumes
  targets = lib.attrsets.mapAttrsToList (_: file: lib.strings.toLower file.target) enabled;
  backups = lib.lists.concatMap (name: lib.lists.map (suffix: name + suffix) backupSuffixes) targets;
  reserved = lib.attrsets.genAttrs ([ "static" ] ++ backups) (_: true);
  leaves = reserved // lib.attrsets.genAttrs targets (_: true);
  parents =
    directory:
    lib.lists.optionals (directory != "/etc" && directory != "/") (
      [ directory ] ++ parents (lib.filesystem.dirOf directory)
    );
in
{
  imports = [
    (lib.modules.mkAliasOptionModule [ "environment" "etc" ] [ "environment" "files" ])
  ];

  options.environment.files = lib.options.mkOption {
    default = { };
    description = "Files to link under `/etc`, with backups for recognized originals.";
    type = lib.types.attrsOf (
      lib.types.submodule (
        { config, name, ... }: {
          imports = [
            (lib.modules.mkAliasOptionModule [ "knownSha256Hashes" ] [ "known" "hashes" ])
          ];
          options = {
            enable = mkDefaultOption lib.types.bool true "Install this file under `/etc`.";
            text = mkDefaultOption lib.types.lines "" "File contents to use when `source` is absent.";
            target = mkDefaultOption lib.types.str name "Destination relative to `/etc`.";
            source =
              mkDefaultOption lib.types.path (pkgs.writeText "file" config.text)
                "File to install in place of `text`."
              // {
                defaultText = lib.options.literalExpression ''pkgs.writeText "file" config.text'';
              };
            known.hashes =
              mkDefaultOption (lib.types.listOf lib.types.str) [ ]
                "SHA-256 hashes of files ndw may back up and replace.";
            known.macOS =
              mkDefaultOption lib.types.bool false
                "Allow ndw to replace files that match the running macOS template.";
          };
        }
      )
    );
  };
  config = {
    assertions = [
      {
        assertion = lib.lists.allUnique targets;
        message = "Give each enabled environment.files entry a unique target ignoring ASCII case";
      }
    ]
    ++ lib.attrsets.mapAttrsToList (
      name: _:
      let
        target = lib.strings.toLower name;
        dirs = parents (lib.filesystem.dirOf "/etc/${target}");
      in
      {
        assertion =
          lib.darwin.paths.isRelativeFile name
          && !lib.attrsets.hasAttr target reserved
          && !lib.lists.any (dir: lib.attrsets.hasAttr (lib.strings.removePrefix "/etc/" dir) leaves) dirs;
        message = "Use a relative /etc path for ${name} without traversal or conflicts with static, managed files, or backups";
      }
    ) files;
    system.build.files = pkgs.linkFarm "etc" (lib.attrsets.mapAttrs (_: file: file.source) files);
    system.build.manifest = (pkgs.formats.json { }).generate "files.json" (
      lib.attrsets.mapAttrs (_: file: lib.toString file.source) files
    );
    system.activation.steps.files = import ./activation.nix {
      inherit
        lib
        pkgs
        files
        backupSuffixes
        parents
        ;
    };
  };
}
