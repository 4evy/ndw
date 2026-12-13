{ lib, ... }:
{
  my.yabai = {
    # Override mkDefault 2 and keep the shared layout and gap
    spaces.reading.index = 3;
    # Append Mail after the shared rules, before signal registration
    rules = lib.modules.mkAfter [
      {
        label = "mail";
        app = "^Mail$";
        space = "reading";
      }
    ];
  };
}
