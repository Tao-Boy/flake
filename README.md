# flake

面向 x86_64 和 aarch64 Linux 主机的 NixOS 配置，使用锁定的 NixOS 26.05、Home Manager 和 disko。系统中只有一个用户 `tau`，通过 SSH 公钥登录。

| 主机 | 角色 | 目标磁盘 |
| --- | --- | --- |
| `vps-pi` | x86_64：Home Manager、Xray 客户端、pi-web、Nginx/ACME 和 Tailscale | `/dev/vda`（当前本机 `lsblk` 确认为 60 GiB） |
| `vps-dev` | x86_64：开发服务器，Home Manager、Xray 客户端及开发工具 | `/dev/sda` |
| `oracle-arm` | aarch64：Xray Reality 服务端 | `/dev/sda` |

原 `hosts/vps` 配置改名为 `hosts/vps-pi`，flake 输出和系统 hostname 均为 `vps-pi`；修改仓库配置后，必须在目标机重建并激活才会生效。主机改名本身无需擦盘；当前本机仍是根 `/` 为 tmpfs 的旧布局，必须按[旧布局迁移说明](docs/deployment.md#旧布局迁移到-ext4-根分区)备份重装，不能用 `nixos-rebuild` 原地转换为新 ext4 布局。

## 目录

```text
flake.nix                 依赖入口
outputs/default.nix       NixOS 主机、检查、开发环境和格式化器
hosts/                    每台主机的入口、硬件和磁盘配置
modules/nixos/
  base/                   系统功能与共享磁盘布局
  server/                 服务器底座、SSH、Xray、Nginx 和 pi-web
  profiles/vps-client.nix  两台 x86 VPS 的共用系统与用户配置
home/server-cli.nix       两台 VPS 共用的命令行环境
home/cli/development.nix  vps-dev 的额外开发工具
secrets/                  加密的 Xray、SSH 与 pi-web 凭据
.sops.yaml                加密所用的 age 公钥
```

`outputs/default.nix` 的 `hosts` 表生成三台主机的 flake 输出和对应架构的检查。每台机器的入口为 `hosts/<name>/default.nix`。两台 x86 VPS 通过 `vps-client.nix` 导入服务器底座、维护工具、Home Manager 和按需启动的 Xray 客户端。Oracle ARM 直接选择服务器底座、系统 CLI 和 Xray 服务端。

| 想修改什么 | 修改位置 |
| --- | --- |
| SSH 公钥、用户名 | `modules/nixos/base/users.nix` |
| SSH 私钥（SOPS 密文） | `secrets/id_ed25519`，更新方式见[安装说明](docs/deployment.md#准备) |
| 主机名、架构 | `outputs/default.nix` 中的 `hosts` 表，与 `hosts/<name>/` 目录同名 |
| 默认时区、共用系统底座 | `modules/nixos/server/default.nix` |
| 主机时区、启用哪些功能 | `hosts/<name>/default.nix` |
| Oracle ARM 的系统 CLI 工具 | `modules/nixos/base/cli.nix` |
| 安装哪些用户软件 | 共用软件在 `home/server-cli.nix`，主机专用软件通过该机的 `home-manager.users.tau.imports` 添加 |
| 软件的具体设置 | `home/` |
| 目标磁盘、启动差异 | `hosts/<name>/disko-fs.nix` |
| 共用分区布局、GRUB 与日志上限 | `modules/nixos/base/disko.nix` |
| Xray 客户端和代理开关 | `modules/nixos/server/xray-client.nix` |
| Xray Reality 服务端 | `modules/nixos/server/xray-server.nix`（unstable） |
| 共用 Nginx 与 ACME 设置 | `modules/nixos/server/nginx.nix` |
| vps-pi 的 pi-web 系统服务与反向代理 | `modules/nixos/server/pi-web.nix` |
| pi-web 环境变量（SOPS 密文） | `sops edit secrets/server.env` |
| Xray 客户端配置 | `sops edit secrets/client.json` |
| Xray 服务端配置 | `sops edit secrets/server.json` |
| 依赖版本 | `nix flake update`，结果写入 `flake.lock` |

## 文件系统

仓库定义的安装布局是同一块磁盘上的 GPT、EFI `/boot` 分区和占满剩余空间的 ext4 `/` 分区。按此布局安装后，根目录直接使用硬盘，`/nix`、`/home`、`/var` 和日志都在这个 ext4 文件系统中持久保存，不使用根 tmpfs、`/nix/persist` 或 impermanence 清单。当前本机根 `/` 仍为 tmpfs，旧磁盘布局中仍有 `/nix/persist`；这不代表仓库新版布局已经部署。

`vps-pi` 上的 `pi-web.service` 以 `tau` 运行，工作目录为 `/home/tau`，agent 数据位于 `/home/tau/.pi/agent`。

`vps-pi`、`vps-dev` 和 `oracle-arm` 共用同一对用户 SSH 密钥：公钥直接写在 `modules/nixos/base/users.nix`，私钥以 SOPS 密文保存在 `secrets/id_ed25519`，激活时解密到 `/run/secrets/id_ed25519`（所有者 `tau`，权限 `0600`），并用于 `tau` 的出站 SSH。根目录的明文 `id_ed25519` 已被 Git 忽略，只用于本机导入。

SOPS 的 age admin 私钥位于 `/home/tau/.config/sops/age/keys.txt`，可在三台主机共用；SSH 主机密钥位于 `/etc/ssh/`，**不同服务器不能复制使用同一 SSH 主机私钥**。安装文件分别放在 `work/vps-pi/extra-files`、`work/vps-dev/extra-files` 和 `work/oracle-arm/extra-files`。按新布局安装后，这两类密钥都随根文件系统保留，仍然需要备份。

## 首次使用

```bash
git clone https://github.com/Tao-Boy/flake.git
cd flake
nix develop
```

安装前准备四项：

1. 核对 `modules/nixos/base/users.nix` 中的统一 SSH 公钥；更换密钥时按[安装说明](docs/deployment.md#准备)同时更新加密私钥。
2. 核对目标主机的磁盘文件：`vps-pi` 使用 `hosts/vps-pi/disko-fs.nix`（`/dev/vda`），`vps-dev` 使用 `hosts/vps-dev/disko-fs.nix`（`/dev/sda`），Oracle ARM 使用 `hosts/oracle-arm/disko-fs.nix`（默认 `/dev/sda`）。
3. 保留硬件配置，或按[安装说明](docs/deployment.md)让 nixos-anywhere 生成。
4. 按[安装说明](docs/deployment.md#准备)生成管理密钥和服务器 SSH 主机密钥，再按[代理说明](docs/proxy.md)检查 `secrets/client.json` 和 `secrets/server.json`。

```bash
git add hosts modules home outputs .sops.yaml secrets/
nix flake check --no-build --no-write-lock-file
```

**首次安装会清空指定磁盘。** 核对磁盘并备份后，按[安装与远程更新](docs/deployment.md)执行完整命令。

## 日常修改

以下命令适用于已经采用仓库 ext4 根布局的主机；当前 tmpfs 根布局先按迁移说明备份重装。

```bash
nix develop
nix fmt
nixos-rebuild test --flake .#vps-pi --target-host tau@YOUR_PI_SERVER --sudo
# 验证网络与第二个 SSH 会话后保存为启动默认配置。
nixos-rebuild switch --flake .#vps-pi --target-host tau@YOUR_PI_SERVER --sudo
```

`.#vps-pi`、`.#vps-dev` 和 `.#oracle-arm` 分别选择 pi-web VPS、开发 VPS 与 Oracle ARM 服务端。更新开发机时使用 `.#vps-dev` 并指定开发机地址，完整示例见[部署说明](docs/deployment.md#日常更新)。两台 x86_64 主机的 Xray 客户端与 Oracle 服务端均使用 `nixpkgs-unstable`；客户端需要在各自服务器上用 `proxy-on` / `proxy-off` 开关。`vps-pi` 的 pi-web 通过 `pi.nullcode.cc` 提供 HTTPS。首次安装 npm 包和检查 systemd 服务的步骤见[服务说明](docs/services.md#pi-web)。

CI 默认构建两个 x86_64 配置 `vps-pi`、`vps-dev`；ARM 主机的系统和 disko 脚本可在 ARM builder 上用 `--system aarch64-linux` 验证。

- [配置结构与基本语法](docs/architecture.md)
- [定制配置与新增机器](docs/customization.md)
- [安装与远程更新](docs/deployment.md)
- [用户软件与软件源](docs/home-manager.md)
- [可选服务](docs/services.md)
- [Xray、加密凭据与 LiveCD](docs/proxy.md)
- [检查、回滚与备份](docs/operations.md)
