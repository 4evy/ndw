{
  lib,
  options,
  assets,
}:
let
  inherit (options)
    choice
    onlyFor
    oneOf
    picker
    ;
  inherit (assets) catalog aerialVideo;
  inherit (lib.darwin.options) mkDefaultOption;
  aerialShuffleFrequencies = {
    Continuously = "shuffle_continuously";
    "Every 12 Hours" = "shuffle_every_12_hours";
    "Every Day" = "shuffle_every_1_day";
    "Every 2 Days" = "shuffle_every_2_days";
    "Every Week" = "shuffle_every_1_week";
    "Every Month" = "shuffle_every_1_month";
  };
in
{
  ui = "Aerials";
  description = "Aerial or shuffle by name from System Settings.";
  value = choice {
    name = oneOf (catalog.aerials // catalog.shuffles);
    names = "name";
    examples = [
      "Tahoe Day"
      {
        name = "Shuffle Landscape";
        shuffle = "Every Week";
      }
    ];
    options = {
      name = mkDefaultOption (oneOf (catalog.aerials // catalog.shuffles)) null "Aerial or shuffle name.";
    };
    only.shuffle = onlyFor "the shuffles" (
      name: catalog.shuffles ? ${name}
    ) (oneOf aerialShuffleFrequencies) "Every Day" "Time between aerials";
  };
  choice =
    wallpaper:
    if catalog.shuffles ? ${wallpaper.name} then
      {
        provider = "com.apple.wallpaper.choice.aerials";
        configuration.assetID = catalog.shuffles.${wallpaper.name};
        options.aerialShuffleFrequency = picker aerialShuffleFrequencies.${wallpaper.shuffle};
      }
    else
      {
        provider = "com.apple.wallpaper.choice.aerials";
        configuration.assetID = catalog.aerials.${wallpaper.name}.id;
        downloads = [ (aerialVideo catalog.aerials.${wallpaper.name}) ];
      };
}
