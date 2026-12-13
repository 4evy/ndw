{ lib, options }:
let
  inherit (options)
    choice
    onlyFor
    oneOf
    picker
    toggle
    shuffleFrequencies
    ;
  inherit (lib.darwin.options) mkDefaultOption;
  colors = {
    Black = "black";
    "Blue Violet" = "blueViolet";
    Cyan = "cyan";
    "Dusty Rose" = "dustyRose";
    "Electric Blue" = "electricBlue";
    "Gold 2" = "gold2";
    Gold = "gold";
    Ocher = "ocher";
    Plum = "plum";
    "Red Orange" = "redOrange";
    "Rose Gold" = "roseGold";
    Silver = "silver";
    "Soft Pink" = "softPink";
    "Space Gray Pro" = "spaceGrayPro";
    "Space Gray" = "spaceGray";
    Stone = "stone";
    Teal = "teal";
    "Turquoise Green" = "turquoiseGreen";
    Yellow = "yellow";
  };
  hexColor = lib.types.strMatching "#[0-9A-Fa-f]{6}";
  # sRGB, as the color picker stores it
  sRGB = "YnBsaXN0MDAQBwgAAAAAAAABAQAAAAAAAAABAAAAAAAAAAAAAAAAAAAACg==";
  components =
    hex:
    lib.lists.map
      (at: { _real = lib.trivial.fromHexString (lib.strings.substring (1 + 2 * at) 2 hex) / 255.0; })
      [
        0
        1
        2
      ]
    ++ [ { _real = 1.0; } ];

in
{
  ui = "Colors";
  description = ''
    Wallpaper color by name, hex code, or `"Random"`.
  '';
  value = choice {
    name = lib.types.either (oneOf (colors // { Random = null; })) hexColor;
    names = "name";
    examples = [
      "Plum"
      "#1E90FF"
      {
        name = "Random";
        shuffle = "Every Hour";
        gradient = true;
      }
    ];
    options = {
      name = mkDefaultOption (lib.types.nullOr (
        lib.types.either (oneOf (colors // { Random = null; })) hexColor
      )) null "Color name, `#RRGGBB` value, or `Random`.";
      gradient = mkDefaultOption lib.types.bool false "Show the color as a gradient.";
    };
    only = {
      shuffle = onlyFor "Random" (
        name: name == "Random"
      ) (oneOf shuffleFrequencies) "Every Day" "Color change interval";
      randomly = onlyFor "Random" (name: name == "Random") lib.types.bool true "Shuffle colors";
    };
  };
  choice =
    wallpaper:
    let
      gradient.shouldGenerateGradient = toggle wallpaper.gradient;
    in
    if wallpaper.name == "Random" then
      {
        provider = "com.apple.wallpaper.choice.color";
        configuration.type = "shuffle";
        options = gradient // {
          shuffleFrequency = picker shuffleFrequencies.${wallpaper.shuffle};
          shuffleRandomly = toggle wallpaper.randomly;
        };
      }
    else if colors ? ${wallpaper.name} then
      {
        provider = "com.apple.wallpaper.choice.color";
        configuration = {
          type = "systemColor";
          systemColor.${colors.${wallpaper.name}} = { };
        };
        options = gradient;
      }
    else
      {
        provider = "com.apple.wallpaper.choice.color";
        configuration.type = "customColor";
        options = gradient // {
          customColor.color._0.color = {
            components = components wallpaper.name;
            colorSpace._data = sRGB;
          };
        };
      };
}
