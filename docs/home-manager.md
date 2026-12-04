# Home Manager

用户软件和 dotfiles 放在 `home/`，由 Home Manager 随 NixOS 重建激活，`vps-pi` 和 `vps-dev` 均启用。Oracle ARM 保持通过 `modules/nixos/base/cli.nix` 直接安装系统维护所需的 Git、Neovim、tmux、下载归档、诊断和 SOPS 工具，所有用户都能使用。两台 VPS 的共用用户软件集中在 `home/server-cli.nix`。系统配置 `modules/nixos/profiles/vps-client.nix` 把这组软件分配给 `tau`。`vps-dev` 在自己的入口追加 Python 3、pkg-config 和 GDB：

```nix
# hosts/vps-dev/default.nix
home-manager.users.tau.imports = [ ../../home/cli/development.nix ];
```

`modules/nixos/base/home-manager.nix` 通过共享模块 `home/default.nix` 设置兼容版本。

| 内容 | 位置 |
| --- | --- |
| 公共兼容版本 | `home/default.nix` |
| Bash、fzf、bat、eza | `home/shell.nix` |
| 文件、下载、归档工具及 GCC、GNU Make、uv | `home/cli/utilities.nix` |
| vps-dev 的 Python 3、pkg-config、GDB | `home/cli/development.nix` |
| 进程、磁盘、硬件诊断工具 | `home/cli/diagnostics.nix` |
| 网络诊断工具 | `home/cli/network.nix` |
| Git、Neovim、tmux、npm | `home/programs/` |
| 两台 VPS 的共用软件 | `home/server-cli.nix` |
| 主机专用软件 | `hosts/<name>/default.nix` 的 `home-manager.users.tau.imports` |
| Home Manager 接入 | `modules/nixos/base/home-manager.nix` |

新增软件时，先在 `home/` 编写配置，例如：

```nix
# home/programs/sqlite.nix
{ pkgs, ... }:
{
  home.packages = [ pkgs.sqlite ];
}
```

两台 VPS 都需要 SQLite 时，将 `./programs/sqlite.nix` 加入 `home/server-cli.nix` 的 `imports`。只有开发机需要时，在 `hosts/vps-dev/default.nix` 的 `home-manager.users.tau.imports` 追加 `../../home/programs/sqlite.nix`。

Git 作者信息统一写入 `home/programs/git.nix` 的 `programs.git.settings.user`，其他程序的选项也放在对应软件文件。

Home Manager 为 `tau` 配置 Node.js 和 npm，npm 的全局程序安装在 `~/.npm/bin`。`vps-pi` 的 pi-web 使用这里的可执行文件，由系统级 `pi-web.service` 启动。安装及更新见[服务说明](services.md#pi-web)。
