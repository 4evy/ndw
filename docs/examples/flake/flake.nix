{
  inputs.ndw.url = "github:4evy/ndw";

  outputs = inputs: {
    darwin.configurations.mac = inputs.ndw.lib.darwin.system {
      modules = [
        {
          # Replace your-username with the output of id -un
          system.primary.user = "your-username";
          system.configuration.revision = inputs.self.rev or inputs.self.dirtyRev or null;
          programs.zsh.enable = true;
        }
      ];
    };
  };
}
