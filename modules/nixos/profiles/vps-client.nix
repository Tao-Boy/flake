{
  imports = [
    ../server
    ../base/maintenance.nix
    ../base/home-manager.nix
    ../server/xray-client.nix
  ];

  home-manager.users.tau.imports = [ ../../../home/server-cli.nix ];
}
