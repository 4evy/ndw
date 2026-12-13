{ lib }:
{
  # A name, or the name with its options. `names` is the option that says
  # which. `only` holds the options that apply to some names: their default
  # is filled in, and setting them elsewhere is an error
  choice =
    {
      name,
      names,
      options,
      only ? { },
      required ? true,
      examples,
    }:
    let
      given =
        value:
        lib.attrsets.filterAttrs (_: v: v != null) (
          if lib.attrsets.isAttrs value then value else { ${names} = value; }
        );
      applies =
        value:
        lib.attrsets.filterAttrs (
          _: option: given value ? ${names} && option.for (given value).${names}
        ) only;
      defaults =
        attrs:
        lib.attrsets.mapAttrs (_: option: option.default) (
          lib.attrsets.filterAttrs (_: option: option.default != null) attrs
        );
    in
    {
      kind = "wallpaper";
      normalize = value: defaults options // defaults (applies value) // given value;
      problems =
        value:
        if required && !(given value ? ${names}) then
          [ "set `${names}`" ]
        else
          lib.attrsets.mapAttrsToList (option: _: "`${option}` is only for ${only.${option}.forWhom}") (
            lib.attrsets.filterAttrs (option: _: given value ? ${option}) (
              lib.attrsets.removeAttrs only (lib.attrsets.attrNames (applies value))
            )
          );
      type = lib.types.coercedTo name (value: { ${names} = value; }) (
        lib.types.submodule {
          options =
            options
            // lib.attrsets.mapAttrs (
              _: option:
              lib.options.mkOption {
                type = lib.types.nullOr option.type;
                default = null;
                description = "${option.description} for ${option.forWhom}${
                  lib.strings.optionalString (option.default != null)
                    ", defaulting to `${lib.generators.mkValueStringDefault { } option.default}`"
                }.";
              }
            ) only;
        }
      );
      choices = [ ];
      inherit examples;
      encode = _: _: [ ];
      fromName = lib.strings.fromJSON;
    };
  onlyFor = forWhom: for: type: default: description: {
    inherit
      forWhom
      for
      type
      default
      description
      ;
  };
  oneOf = table: lib.types.enum (lib.attrsets.attrNames table);

  picker = id: { picker._0 = { inherit id; }; };
  toggle = on: { toggle._0.isOn = on; };
  shuffleFrequencies = {
    "On Login" = "shuffle_on_login";
    "On Wakeup" = "shuffle_on_wakeup";
    "Every 5 Seconds" = "shuffle_every_5_seconds";
    "Every Minute" = "shuffle_every_1_minute";
    "Every 5 Minutes" = "shuffle_every_5_minutes";
    "Every 15 Minutes" = "shuffle_every_15_minutes";
    "Every 30 Minutes" = "shuffle_every_30_minutes";
    "Every Hour" = "shuffle_every_1_hour";
    "Every Day" = "shuffle_every_1_day";
  };
}
