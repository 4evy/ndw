{ lib }:
let
  inherit (lib.darwin.options) mkDefaultOption;
  q = lib.strings.escapeShellArg;
  # Each step names the variable that receives its merged JSON history
  manifest = lib.types.submodule {
    options = {
      path = lib.options.mkOption {
        type = lib.types.addCheck lib.types.str lib.darwin.paths.isRelativeFile;
        description = "Manifest path relative to an earlier system generation.";
      };
      legacy =
        mkDefaultOption lib.types.lines ""
          "Read-only fallback that prints JSON for generations without a manifest.";
      merge =
        mkDefaultOption lib.types.str "add // []"
          "`jq` filter that combines manifest values across generations.";
    };
  };
in
{
  option = lib.options.mkOption {
    internal = true;
    default = { };
    type = lib.types.attrsOf manifest;
  };
  render =
    steps:
    let
      entries = lib.lists.concatMap (
        step:
        lib.attrsets.mapAttrsToList (
          name: value:
          assert lib.strings.isValidPosixName name;
          value // { inherit name; }
        ) step.history
      ) steps;
      each = f: lib.strings.concatMapStringsSep "\n" f entries;
    in
    lib.strings.optionalString (entries != [ ]) ''
      activation_stage='collecting previous manifests'
      ${each (item: ''
        ${item.name}_files=()
        ${item.name}_legacy=()
      '')}
      for previous_system in "''${activation_previous_systems[@]}"; do
        ${each (item: ''
          manifest="$previous_system"/${q item.path}
          if [[ -f $manifest ]]; then
            ${item.name}_files+=("$manifest")
          ${lib.strings.optionalString (item.legacy != "") ''
            else
              # Bash normally clears errexit inside a command substitution
              legacy=$(set -e
                ${item.legacy}
              )
              ${item.name}_legacy+=("$legacy")
          ''}
          fi
        '')}
      done
      ${each (item: ''
        activation_stage=${q "reading previous ${item.path}"}
        ${item.name}=$(jq --slurp --compact-output ${q item.merge} \
          "''${${item.name}_files[@]}" - <<<"''${${item.name}_legacy[*]}")
      '')}
    '';
}
