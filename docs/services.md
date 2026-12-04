# 可选服务

| 主机 | 角色 |
| --- | --- |
| `vps-pi` | pi-web、Nginx/ACME、Tailscale 和按需启动的 Xray 客户端 |
| `vps-dev` | 开发环境和按需启动的 Xray 客户端 |
| `oracle-arm` | Xray Reality 服务端，监听 TCP 2333 |

Xray 的加密配置与客户端开关见[代理说明](proxy.md)。

## pi-web

`modules/nixos/server/pi-web.nix` 定义系统级 `pi-web.service`。它以 `tau` 身份运行，工作目录和 `HOME` 均为 `/home/tau`，agent 数据位于 `/home/tau/.pi/agent`。服务只监听 `127.0.0.1:30141`，由 Nginx 在 `pi.nullcode.cc` 提供 HTTPS 与 WebSocket。

在 `vps-pi` 以 `tau` 登录后安装 npm 包。首次部署时，如果 `~/.npm/bin/pi-web` 尚不存在，systemd 会跳过启动。安装或更新包后重启服务：

```bash
npm install -g @agegr/pi-web
sudo systemctl restart pi-web.service
systemctl status pi-web.service
sudo journalctl -u pi-web.service -n 100 --no-pager
```

在管理机用 `sops edit secrets/server.env` 编辑登录密码等环境变量。重建时，sops-nix 将 dotenv 解密至 `/run/secrets/pi-web.env`（root，`0400`）。systemd 读取该文件，密文内容变更后服务会重启。允许的域名由服务模块指定。

## Nginx 与 HTTPS

`hosts/vps-pi/default.nix` 已在 imports 中加入：

```nix
../../modules/nixos/server/pi-web.nix
```

该模块导入 `modules/nixos/server/nginx.nix`，启用 Nginx、TCP 80/443 和 ACME。为其他应用增加 HTTPS 入口时，可导入同一模块并声明虚拟主机：

```nix
services.nginx.virtualHosts."example.com" = {
  enableACME = true;
  forceSSL = true;
  locations."/" = {
    proxyPass = "http://127.0.0.1:3000";
    proxyWebsockets = true;
  };
};
```

替换域名和后端；需要更换 ACME 邮箱时修改共用 Nginx 模块。确保 DNS 指向服务器且服务商防火墙开放 80/443。ACME 密钥由系统在运行时生成，不进入 Git。按仓库 ext4 根布局安装后，`/var/lib/acme` 重启后仍然存在；当前本机旧 tmpfs 布局的迁移见[部署说明](deployment.md#旧布局迁移到-ext4-根分区)。

## 凭据

不要把密码、API token、私钥或环境文件写成 Nix 字符串，也不要用 `builtins.readFile` 将秘密复制进 Nix store。运行时文件放在受控目录中，例如：

```nix
systemd.services.app.serviceConfig.EnvironmentFile = "/home/tau/.config/app/runtime.env";
```

文件权限设为仅用户或服务可读（例如 `0600`）。按仓库布局安装后，家目录和 `/var` 都在持久化的 ext4 根文件系统中；运行时路径仍需由管理员或相应服务创建。
