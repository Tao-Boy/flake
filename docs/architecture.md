# 配置结构与基本语法

## 读配置的顺序

1. `flake.nix`：声明依赖，并把输出委托给 `outputs/default.nix`。
2. `outputs/default.nix`：在 `hosts` 表中登记主机名和架构，自动生成 `nixosConfigurations` 与对应架构的 `checks`，并提供开发环境和格式化器。
3. `hosts/<name>/default.nix`：导入共用服务器底座，再显式选择这台机器的硬件、额外基础功能和服务。
4. `hosts/<name>/disko-fs.nix`：导入共用磁盘布局，声明目标磁盘和 BIOS / UEFI 等主机差异。
5. `home/server-cli.nix` 组合两台 VPS 的共用用户软件。`vps-dev` 在自己的系统入口追加开发工具。

`modules/nixos/server/default.nix` 组合用户、Nix、网络、安全、SOPS 与 SSH，并将默认时区设为 UTC。`modules/nixos/profiles/vps-client.nix` 在此基础上组合维护服务、Home Manager、用户 CLI 和 Xray 客户端。`vps-pi` 在主机入口启用 pi-web 与 Tailscale，`vps-dev` 追加开发工具与 nix-ld。`oracle-arm` 直接导入服务器底座、系统 CLI 和 Xray 服务端。

| 文件 | 内容 |
| --- | --- |
| `hosts/vps-pi/` | x86_64 pi-web VPS，原 VPS 配置改名 |
| `hosts/vps-dev/` | x86_64 开发服务器，独立硬件、磁盘和用户模块选择 |
| `hosts/oracle-arm/` | Oracle Cloud Ampere aarch64 主机 |
| `modules/nixos/server/default.nix` | 组合服务器共用底座、默认 UTC 时区 |
| `modules/nixos/profiles/vps-client.nix` | 两台 VPS 共用的系统模块和用户 CLI 配置 |
| `home/server-cli.nix` | 共用 Shell、CLI 工具与程序模块 |
| `modules/nixos/base/disko.nix` | GPT、EFI `/boot`、ext4 `/`、共用 GRUB 和日志上限 |
| `modules/nixos/base/users.nix` | 用户 `tau`、SSH 公钥、sudo |
| `modules/nixos/base/cli.nix` | Git、Neovim、tmux、下载归档、诊断和 SOPS 工具，Oracle ARM 导入 |
| `modules/nixos/base/core.nix` | Nix 设置、每周清理旧版本 |
| `modules/nixos/base/networking.nix` | DHCP 网络、BBR 拥塞控制 |
| `modules/nixos/base/security.nix` | nftables 防火墙、内核网络与安全参数 |
| `modules/nixos/base/maintenance.nix` | 时间同步、fstrim、zram |
| `modules/nixos/base/home-manager.nix` | 接入 Home Manager |
| `modules/nixos/server/sops.nix` | 接入 sops-nix 和 age 密钥 |
| `modules/nixos/server/ssh.nix` | SSH、加密的用户 SSH 私钥、fail2ban |
| `modules/nixos/server/xray-client.nix` | Xray 客户端、sops 配置和 `proxy-on` / `proxy-off` |
| `modules/nixos/server/xray-server.nix` | Xray Reality 服务端与 TCP 2333 |
| `modules/nixos/server/nginx.nix` | 共用 Nginx 推荐参数、防火墙和 ACME 设置 |
| `modules/nixos/server/pi-web.nix` | pi-web 系统服务、SOPS 环境文件与 HTTPS 代理 |
| `home/cli/development.nix` | vps-dev 额外使用的 Python 3、pkg-config、GDB |
| `hosts/vps-pi/disko-fs.nix` | `/dev/vda`、BIOS boot 分区和串口参数 |
| `hosts/vps-dev/disko-fs.nix` | 开发机独立的 `/dev/sda` 磁盘与启动设置 |
| `hosts/oracle-arm/disko-fs.nix` | Oracle ARM 目标磁盘和 UEFI 启动设置 |

外部项目的模块（disko、sops-nix、Home Manager）在实际使用它的文件里通过 `inputs.xxx.nixosModules.xxx` 导入。

`outputs/default.nix` 的主机表登记 `vps-pi`、`vps-dev`、`oracle-arm`，名称同时决定主机目录、flake 输出和 `networking.hostName`。原 VPS 配置改名本身无需擦盘，新的 hostname 需要重建并激活才生效。当前本机仍是根 tmpfs 的旧布局，转为表中描述的 ext4 根布局必须按[部署说明](deployment.md#旧布局迁移到-ext4-根分区)备份重装。

## 看懂常见写法

| 写法 | 含义 |
| --- | --- |
| `{ enable = true; }` | 属性集合；每项以分号结尾 |
| `[ ./base.nix ./ssh.nix ]` | 列表；元素用空格或换行分隔 |
| `services.openssh.enable = true;` | 等同于 `services = { openssh = { enable = true; }; };` |
| `{ config, lib, ... }: { ... }` | 模块写成函数时，可以使用 NixOS 提供的参数 |
| `imports = [ ./base.nix ];` | 把其他模块加入当前配置 |
| `let http = "..."; in { ... }` | 定义局部变量，在后面用 `${http}` 引用 |
| `inherit inputs;` | 等同于 `inputs = inputs;` |
| `lib.mkIf cond { ... }` | 条件成立时才加入设置 |

例如，在 `hosts/vps-pi/default.nix`、`hosts/vps-dev/default.nix` 或 `hosts/oracle-arm/default.nix` 添加 `time.timeZone = "Asia/Shanghai";` 可以覆盖共用底座的 UTC 默认值。编辑 `home/server-cli.nix` 中的程序列表会同时影响两台 x86 VPS。软件源中，`pkgs` 是稳定版，`pkgsUnstable` 是单独锁定的 unstable 版。

`system.stateVersion` 和 `home.stateVersion` 表示首次安装时的兼容版本，升级软件时保持原值。

继续学习可参考[Nix 语言基础](https://nix.dev/tutorials/nix-language)和[NixOS 模块](https://nix.dev/tutorials/module-system/module-system)。
