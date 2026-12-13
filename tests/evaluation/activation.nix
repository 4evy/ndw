{
  evaluate,
  throws,
  rejects,
}:
let
  invalidSteps = steps: throws (evaluate { system.activation.steps = steps; }).system.drvPath;
in
{
  caseCollision = rejects {
    environment.files = {
      One.text = "a";
      one.text = "b";
    };
  } "unique target";
  backupCollision = rejects {
    environment.files = {
      one.text = "a";
      "ONE.orig".text = "b";
    };
  } "backups";
  fileParent = rejects {
    environment.files = {
      one.text = "a";
      "one/two".text = "b";
    };
  } "relative /etc";
  reservedTree = rejects {
    environment.files."STATIC/child".text = "reserved";
  } "relative /etc";
  disabledFile =
    (evaluate {
      environment.files = {
        "same".text = "enabled";
        "SAME".enable = false;
      };
    }).system.drvPath != "";
  traversal = rejects { environment.files."../etc/test".text = "x"; } "relative /etc";
  missingDependency = invalidSteps { a.deps = [ "missing" ]; };
  selfDependency = invalidSteps { a.deps = [ "a" ]; };
  cycle = invalidSteps {
    a.deps = [ "b" ];
    b.deps = [ "a" ];
  };
  bootDependencies = rejects {
    system.activation.steps.test = {
      on.boot = true;
      deps = [ "users" ];
    };
  } "does not run at boot";
}
