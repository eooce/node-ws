# node-ws

## Linux 无 root 一键部署

适用于允许部署个人代理的 Linux 主机。普通用户需预装 Bash、Node.js 22 或更高版本、npm、Git 和 curl。

```bash
curl -fsSL https://raw.githubusercontent.com/chenlee86/node-ws/codex/rootless-deploy/deploy-node-ws-rootless.sh -o deploy-node-ws-rootless.sh && bash deploy-node-ws-rootless.sh
```

默认安装到 `~/.local/share/node-ws`，监听 `8080`。首次运行会生成独立的连接凭据，并写入仅当前用户可读的 `settings.env`。请妥善保存该文件。已有 HTTPS 反代时，可在首次安装时指定公网域名和应用监听端口：

```bash
DOMAIN=你的域名 PORT=8080 bash deploy-node-ws-rootless.sh
```

宿主平台或反代负责公网入口和 TLS。脚本通过后台进程启动应用，系统重启后可运行 `bash deploy-node-ws-rootless.sh start`，也可用 `status`、`stop` 或 `restart` 管理进程。运行日志位于安装目录的 `server.log`。
