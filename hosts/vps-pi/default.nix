{
  imports = [
    ../../modules/nixos/profiles/vps-client.nix
    ../../modules/nixos/server/pi-web.nix # npm 安装的 pi-web 与 HTTPS 入口
    ./hardware-configuration.nix # 硬件
    ./disko-fs.nix # 磁盘分区
  ];

  services.tailscale.enable = true;
  system.stateVersion = "26.05";
}
