{ lib }:
# defaults consumes another operand after -app, even when shell-quoted
domain:
assert lib.asserts.assertMsg (
  domain != ""
  && (
    !lib.strings.hasPrefix "-" domain
    || lib.lists.elem domain [
      "-g"
      "-globalDomain"
    ]
  )
) "Invalid defaults domain: ${lib.strings.escapeNixString domain}";
domain
