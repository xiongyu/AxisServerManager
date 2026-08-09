# tools

本目录只存放开发和维护入口脚本。脚本必须从自身路径定位仓库根目录，因此可以从任意当前目录运行；不得在这里放业务代码、凭据、数据库或真实资产数据。

PowerShell 脚本面向 Windows，`.sh` 脚本保持 POSIX shell 兼容，面向 Linux/macOS。

## 脚本

| 脚本 | 作用 |
| --- | --- |
| `bootstrap.ps1` / `.sh` | 创建 `server/.venv`、安装后端开发依赖、安装前端依赖，并首次复制 `.env.example` |
| `server.ps1` / `.sh` | 在当前终端启动 Python 后端 |
| `client.ps1` / `.sh` | 在当前终端启动 Vite 前端 |
| `dev.ps1` / `.sh` | 启动后端，等待 `/health/ready`，再启动前端；任一退出时清理另一个进程树 |
| `test.ps1` / `.sh` | 运行后端与前端测试；两端都未初始化时失败 |
| `check.ps1` / `.sh` | 检查仓库结构；代码初始化后同时执行格式、静态检查、测试和前端构建 |
| `_dev.py` | `dev` 的跨平台子进程监管器，不作为用户直接入口 |

## 使用

Windows：

```powershell
.\tools\bootstrap.ps1
.\tools\dev.ps1
.\tools\check.ps1
```

Linux/macOS：

```bash
./tools/bootstrap.sh
./tools/dev.sh
./tools/check.sh
```

单独调试某一端时使用 `server` 或 `client`。额外的 Uvicorn/Vite 参数可以安全地追加到对应单端脚本。

## 当前初始化阶段

- `check` 会执行文档与目录结构检查并成功退出。
- `bootstrap` 会提示 `server/pyproject.toml`、`client/package.json` 尚未创建并跳过安装。
- `server`、`client`、`dev` 和 `test` 会失败并说明下一步，避免产生空测试绿灯或伪运行状态。

## 安全和行为约束

- 默认只绑定 `127.0.0.1`；只有显式设置环境变量才会改变地址。
- 不使用 `sudo`、管理员权限或全局安装，不修改 PowerShell ExecutionPolicy。
- 不自动终止端口占用者，不覆盖已有 `.env`、数据库或密钥。
- 不打印完整环境变量、认证信息或秘密。
- `dev` 只终止自己记录的子进程树，不扫描或清理无关进程。

默认环境变量见根目录 [`.env.example`](../.env.example)。
