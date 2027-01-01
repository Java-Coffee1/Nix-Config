{inputs, ...}:

{
  imports = [
    inputs.mangowm.nixosModules.mango
  ];

  programs.mango.enable = true;

  hjem.users.javi.files = {
    ".config/mango".source = ../conf; # symlinks the whole dir into ~/.config/mango
  };
}