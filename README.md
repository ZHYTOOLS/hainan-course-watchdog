# hainan-course-watchdog

课程监听助手：Windows 桌面 EXE + 本地浏览器控制台 + PowerShell 后台脚本。

GitHub 仓库：https://github.com/ZHENGHAOYa/hainan-course-watchdog

## 用途

仅供学习参考和技术测试。不可用于违法、代刷倒卖、盈利或规避平台规则。请仅在本人有权使用的账号、课程和设备上运行。

GitHub star 只是支持项目的表达方式，不作为软件授权条件。
如果觉得项目有帮助，欢迎到 GitHub 仓库自愿点个 Star；这不是使用软件的必要条件。

## 免责声明

本软件仅供学习参考和技术测试。使用者应自行判断并承担使用风险。作者不对因使用、修改或传播本软件产生的任何损失、责任或后果负责。

## 使用方法

1. 打开浏览器，进入课程页面，并先手动开始播放视频。
2. 双击 `课程监听助手.exe`。
3. 在软件里点击 `启动`。
4. `静音` 按钮会向浏览器发送 Ctrl+M。
5. 勾选 `自动切换下一门课程` 后，当前课程全部小节完成后会自动回到课程表并选择下一门未通过课程。
6. 点击 `GitHub 仓库` 会打开仓库链接；链接保存在 `github-url.txt`，可以直接修改。

## 浏览器控制台

双击 `start-hainan-web-console.cmd`，会自动打开本地控制台。若端口被占用，脚本会自动换端口并写入 `hainan-web-console.url`。

## 文件说明

- `课程监听助手.exe`：中文桌面软件
- `HainanWatchdogLauncher.cs`：EXE 源码
- `hainan-course-watchdog-portable.ps1`：后台监听脚本
- `hainan-web-console.ps1`：本地浏览器控制台服务
- `start-hainan-web-console.cmd`：启动浏览器控制台
- `stop-hainan-web-console.cmd`：停止浏览器控制台
- `README.txt`：中文使用说明
- `usage-note.txt`：用途备注
