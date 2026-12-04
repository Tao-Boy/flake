{
  imports = [
    ../../modules/nixos/profiles/vps-client.nix
    ./hardware-configuration.nix
    ./disko-fs.nix
  ];

  programs.nix-ld.enable = true;
  home-manager.users.tau.imports = [ ../../home/cli/development.nix ];
  system.stateVersion = "26.05";
}
