# Applied to the selected option by nix eval, including for external flakes
option:
if option._type or null != "option" then
  { children = builtins.attrNames (builtins.removeAttrs option [ "_module" ]); }
else
  {
    inherit (option) declarations files;
    type = option.type.description or "unspecified";
    description = option.description.text or option.description or "";
  }
  // (if option.isDefined then { inherit (option) value; } else { })
  // (
    if option ? defaultText then
      { defaultText = option.defaultText.text or option.defaultText; }
    else if option ? default then
      { inherit (option) default; }
    else
      { }
  )
