darwin:
let
  system = darwin.system { modules = [ ]; };
  inherit (system) lib;
  options = lib.options.optionAttrSetToDocList system.options;
  settings = lib.attrsets.genAttrs' darwin.settings.optionIndex (
    setting: lib.attrsets.nameValuePair "system.settings.${setting.option}" setting.example
  );

  document =
    option:
    let
      # Some submodule defaults require values supplied by the user
      result = lib.tryEval (option.default.text or null);
    in
    {
      inherit (option)
        name
        description
        type
        readOnly
        ;
      default = if result.success then result.value else null;
      example = option.example.text or settings.${option.name} or null;
    };
in
lib.lists.map document (
  lib.lists.filter (
    option: option.visible && !option.internal && option.name != "_module.args"
  ) options
)
