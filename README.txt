海南课程自动看板脚本

使用方法
1. 把整个文件夹复制到任意电脑。
2. 打开浏览器，进入课程页面，先手动开始播放视频。
3. 推荐双击 start-hainan-web-console.cmd：自动打开浏览器控制台。
   网页里有 Start、Stop、Check Once、静音、Refresh、Open Log File。
   勾选“自动切换下一门课程”后，当前门课程全部小节到 100% 时会自动回到课程表并选择下一门未通过课程。
4. 如果浏览器控制台端口被占用，脚本会自动换端口并写入 hainan-web-console.url。
5. 备用桌面窗口：双击 start-hainan-watchdog-gui.cmd。
   如果 .vbs 被系统拦截，请勿使用 start-hainan-watchdog-gui.vbs。
6. 推荐直接使用 EXE：双击 课程监听助手.exe。
   在 EXE 里可以填写 GitHub 仓库链接，点“打开/保存链接”会保存到 github-url.txt 并打开网页。
7. 如果不需要窗口，双击 run-hainan-watchdog-hidden.cmd：隐藏后台运行。
8. 双击 stop-hainan-watchdog.cmd：停止后台脚本。
9. 双击 stop-hainan-web-console.cmd：停止浏览器控制台服务。
10. 运行日志会生成在同目录的 hainan-course-watchdog-portable.log。

参数示例
powershell.exe -ExecutionPolicy Bypass -File hainan-course-watchdog-portable.ps1 -IntervalSeconds 5
powershell.exe -ExecutionPolicy Bypass -File hainan-course-watchdog-portable.ps1 -MaxHours 8
powershell.exe -ExecutionPolicy Bypass -File hainan-course-watchdog-portable.ps1 -Once

用途说明
仅供学习参考和技术测试，不可用于违法、代刷倒卖、盈利或规避平台规则。
请仅在本人有权使用的账号、课程和设备上运行。

关于 GitHub
本项目是开源版，可上传到 GitHub 供学习和协作。
软件内不会设置“点星验证后才能使用”；GitHub star 不是授权凭证。
软件内保留用途说明，不设置付费授权或防转售机制。
