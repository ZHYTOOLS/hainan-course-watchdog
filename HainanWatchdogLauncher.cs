using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Management;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

namespace HainanWatchdog
{
    internal static class Program
    {
        [STAThread]
        private static void Main(string[] args)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            string baseDir = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            if (args.Length > 0 && args[0] == "--selftest")
            {
                string result = Path.Combine(baseDir, "exe-selftest.txt");
                string worker = Path.Combine(baseDir, "hainan-course-watchdog-portable.ps1");
                File.WriteAllText(result,
                    "EXE selftest OK" + Environment.NewLine +
                    "Worker exists: " + File.Exists(worker) + Environment.NewLine +
                    "BaseDir: " + baseDir,
                    Encoding.UTF8);
                return;
            }

            Application.Run(new MainForm(baseDir));
        }
    }

    internal class MainForm : Form
    {
        private const string DefaultRepoUrl = "https://github.com/ZHENGHAOYa/hainan-course-watchdog";
        private readonly string _repoUrlPath;

        private readonly string _baseDir;
        private readonly string _workerScript;
        private readonly string _logPath;
        private readonly string _workerLeaf;
        private readonly Label _statusLabel;
        private readonly Label _courseLabel;
        private readonly Label _progressLabel;
        private readonly TextBox _logBox;
        private readonly NumericUpDown _intervalBox;
        private readonly CheckBox _autoNextBox;
        private readonly TextBox _repoUrlBox;
        private readonly Button _startButton;
        private readonly Button _stopButton;
        private readonly Timer _timer;

        public MainForm(string baseDir)
        {
            _baseDir = baseDir;
            _workerScript = Path.Combine(baseDir, "hainan-course-watchdog-portable.ps1");
            _logPath = Path.Combine(baseDir, "hainan-course-watchdog-portable.log");
            _workerLeaf = Path.GetFileName(_workerScript);
            _repoUrlPath = Path.Combine(baseDir, "github-url.txt");

            BackColor = Color.FromArgb(246, 248, 252);
            Text = "课程监听助手";
            Size = new Size(1020, 700);
            MinimumSize = new Size(920, 620);
            StartPosition = FormStartPosition.CenterScreen;
            Font = new Font("Microsoft YaHei UI", 9F);

            Label title = new Label
            {
                Text = "课程监听助手",
                Font = new Font("Microsoft YaHei UI", 20F, FontStyle.Bold),
                ForeColor = Color.FromArgb(31, 41, 55),
                Location = new Point(32, 24),
                Size = new Size(520, 42)
            };
            Controls.Add(title);

            Label subtitle = new Label
            {
                Text = "本地桌面控制台  |  开源学习参考工具",
                Font = new Font("Microsoft YaHei UI", 9F),
                ForeColor = Color.FromArgb(107, 114, 128),
                Location = new Point(34, 66),
                Size = new Size(520, 24)
            };
            Controls.Add(subtitle);

            Label repoLabel = new Label
            {
                Text = "GitHub 链接：",
                Font = new Font("Microsoft YaHei UI", 9F),
                ForeColor = Color.FromArgb(75, 85, 99),
                Location = new Point(594, 26),
                Size = new Size(100, 26)
            };
            Controls.Add(repoLabel);

            _repoUrlBox = new TextBox
            {
                Text = LoadRepoUrl(),
                Location = new Point(694, 22),
                Size = new Size(286, 30),
                BorderStyle = BorderStyle.FixedSingle
            };
            Controls.Add(_repoUrlBox);

            Button repoButton = new Button
            {
                Text = "打开/保存链接",
                Location = new Point(694, 60),
                Size = new Size(286, 34)
            };
            repoButton.Click += RepoButton_Click;
            Controls.Add(repoButton);

            _statusLabel = new Label
            {
                Text = "状态：已停止",
                Font = new Font("Microsoft YaHei UI", 11F, FontStyle.Bold),
                ForeColor = Color.FromArgb(180, 35, 24),
                Location = new Point(34, 106),
                Size = new Size(420, 30)
            };
            Controls.Add(_statusLabel);

            _startButton = new Button
            {
                Text = "启动",
                Location = new Point(34, 150),
                Size = new Size(112, 40),
                BackColor = Color.FromArgb(37, 99, 235),
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat
            };
            _startButton.Click += StartButton_Click;
            Controls.Add(_startButton);

            _stopButton = new Button
            {
                Text = "停止",
                Location = new Point(158, 150),
                Size = new Size(112, 40),
                BackColor = Color.FromArgb(217, 45, 32),
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat
            };
            _stopButton.Click += StopButton_Click;
            Controls.Add(_stopButton);

            Button checkButton = new Button
            {
                Text = "单次检测",
                Location = new Point(282, 150),
                Size = new Size(122, 40),
                BackColor = Color.FromArgb(71, 85, 105),
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat
            };
            checkButton.Click += CheckButton_Click;
            Controls.Add(checkButton);

            Button muteButton = new Button
            {
                Text = "静音",
                Location = new Point(416, 150),
                Size = new Size(112, 40),
                BackColor = Color.FromArgb(71, 85, 105),
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat
            };
            muteButton.Click += MuteButton_Click;
            Controls.Add(muteButton);

            Button logButton = new Button
            {
                Text = "打开日志",
                Location = new Point(540, 150),
                Size = new Size(122, 40),
                BackColor = Color.FromArgb(71, 85, 105),
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat
            };
            logButton.Click += LogButton_Click;
            Controls.Add(logButton);

            Label intervalLabel = new Label
            {
                Text = "检测间隔秒：",
                Location = new Point(34, 212),
                Size = new Size(110, 26)
            };
            Controls.Add(intervalLabel);

            _intervalBox = new NumericUpDown
            {
                Minimum = 2,
                Maximum = 60,
                Value = 5,
                Location = new Point(144, 208),
                Size = new Size(90, 30)
            };
            Controls.Add(_intervalBox);

            _autoNextBox = new CheckBox
            {
                Text = "自动切换下一门课程",
                Checked = true,
                Location = new Point(262, 210),
                Size = new Size(260, 30)
            };
            Controls.Add(_autoNextBox);

            _courseLabel = new Label
            {
                Text = "当前课程：-",
                Font = new Font("Microsoft YaHei UI", 10F, FontStyle.Bold),
                Location = new Point(34, 260),
                Size = new Size(940, 30)
            };
            Controls.Add(_courseLabel);

            _progressLabel = new Label
            {
                Text = "总进度：-",
                Font = new Font("Microsoft YaHei UI", 10F),
                Location = new Point(34, 294),
                Size = new Size(940, 30)
            };
            Controls.Add(_progressLabel);

            Label note = new Label
            {
                Text = "支持项目：如果觉得这个开源工具对你有帮助，欢迎到 GitHub 仓库自愿点个 Star。Star 只是支持，不是授权条件。",
                ForeColor = Color.DimGray,
                Font = new Font("Microsoft YaHei UI", 9F),
                Location = new Point(34, 336),
                Size = new Size(940, 28)
            };
            Controls.Add(note);

            Label disclaimer = new Label
            {
                Text = "免责声明：仅供学习参考和技术测试，请勿用于违法、代刷倒卖、盈利或规避平台规则。使用者自行承担使用风险，作者不承担任何法律责任。",
                ForeColor = Color.FromArgb(107, 114, 128),
                Font = new Font("Microsoft YaHei UI", 9F),
                Location = new Point(34, 366),
                Size = new Size(940, 42)
            };
            Controls.Add(disclaimer);

            _logBox = new TextBox
            {
                Multiline = true,
                ReadOnly = true,
                ScrollBars = ScrollBars.Vertical,
                BackColor = Color.White,
                Location = new Point(34, 420),
                Size = new Size(940, 230),
                Font = new Font("Consolas", 9F),
                Anchor = AnchorStyles.Top | AnchorStyles.Bottom | AnchorStyles.Left | AnchorStyles.Right
            };
            Controls.Add(_logBox);

            _timer = new Timer { Interval = 3000 };
            _timer.Tick += (s, e) => RefreshStatus();
            _timer.Start();

            FormClosing += (s, e) => _timer.Stop();
            RefreshStatus();
        }

        private bool IsWorkerRunning()
        {
            int pid = Process.GetCurrentProcess().Id;
            using (ManagementObjectSearcher searcher = new ManagementObjectSearcher(
                "SELECT ProcessId,CommandLine FROM Win32_Process WHERE Name='powershell.exe' OR Name='pwsh.exe'"))
            {
                foreach (ManagementObject obj in searcher.Get())
                {
                    string commandLine = Convert.ToString(obj["CommandLine"]);
                    int processId = Convert.ToInt32(obj["ProcessId"]);
                    if (processId != pid && !string.IsNullOrEmpty(commandLine) &&
                        commandLine.IndexOf(_workerLeaf, StringComparison.OrdinalIgnoreCase) >= 0 &&
                        commandLine.IndexOf("Get-CimInstance", StringComparison.OrdinalIgnoreCase) < 0 &&
                        commandLine.IndexOf("Stop-Process", StringComparison.OrdinalIgnoreCase) < 0)
                    {
                        return true;
                    }
                }
            }
            return false;
        }

        private string LoadRepoUrl()
        {
            if (!File.Exists(_repoUrlPath))
            {
                return DefaultRepoUrl;
            }
            string value = File.ReadAllText(_repoUrlPath, Encoding.UTF8).Trim();
            return string.IsNullOrWhiteSpace(value) ? DefaultRepoUrl : value;
        }

        private void RepoButton_Click(object sender, EventArgs e)
        {
            string url = _repoUrlBox.Text.Trim();
            if (string.IsNullOrWhiteSpace(url))
            {
                url = DefaultRepoUrl;
                _repoUrlBox.Text = url;
            }
            if (!url.StartsWith("http://", StringComparison.OrdinalIgnoreCase) &&
                !url.StartsWith("https://", StringComparison.OrdinalIgnoreCase))
            {
                MessageBox.Show("请输入以 http:// 或 https:// 开头的链接。", "课程监听助手");
                return;
            }
            File.WriteAllText(_repoUrlPath, url, Encoding.UTF8);
            Process.Start(url);
        }

        private Process StartPowerShell(string arguments, bool redirectOutput)
        {
            ProcessStartInfo psi = new ProcessStartInfo("powershell.exe");
            psi.Arguments = arguments;
            psi.WorkingDirectory = _baseDir;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.WindowStyle = ProcessWindowStyle.Hidden;
            psi.RedirectStandardOutput = redirectOutput;
            psi.RedirectStandardError = redirectOutput;
            if (redirectOutput)
            {
                psi.StandardOutputEncoding = Encoding.UTF8;
                psi.StandardErrorEncoding = Encoding.UTF8;
            }
            return Process.Start(psi);
        }

        private void StartButton_Click(object sender, EventArgs e)
        {
            if (IsWorkerRunning())
            {
                MessageBox.Show("后台监听已经在运行。", "课程监听助手");
                return;
            }
            if (!File.Exists(_workerScript))
            {
                MessageBox.Show("找不到后台脚本：" + _workerScript, "课程监听助手");
                return;
            }

            StringBuilder sb = new StringBuilder();
            sb.Append("-NoProfile -ExecutionPolicy Bypass -File \"").Append(_workerScript).Append("\"");
            sb.Append(" -IntervalSeconds ").Append(_intervalBox.Value);
            if (_autoNextBox.Checked)
            {
                sb.Append(" -AutoNextCourse");
            }
            StartPowerShell(sb.ToString(), false);
            MessageBox.Show("已启动后台监听。", "课程监听助手");
            RefreshStatus();
        }

        private void StopButton_Click(object sender, EventArgs e)
        {
            if (!File.Exists(_workerScript))
            {
                MessageBox.Show("找不到后台脚本：" + _workerScript, "课程监听助手");
                return;
            }
            string args = "-NoProfile -ExecutionPolicy Bypass -File \"" + _workerScript + "\" -Stop";
            using (Process p = StartPowerShell(args, true))
            {
                p.StandardOutput.ReadToEnd();
                p.StandardError.ReadToEnd();
                p.WaitForExit(5000);
            }
            MessageBox.Show("已发送停止命令。", "课程监听助手");
            RefreshStatus();
        }

        private void CheckButton_Click(object sender, EventArgs e)
        {
            if (!File.Exists(_workerScript))
            {
                MessageBox.Show("找不到后台脚本：" + _workerScript, "课程监听助手");
                return;
            }
            string args = "-NoProfile -ExecutionPolicy Bypass -File \"" + _workerScript + "\" -Once";
            using (Process p = StartPowerShell(args, true))
            {
                string output = p.StandardOutput.ReadToEnd() + p.StandardError.ReadToEnd();
                p.WaitForExit(10000);
                MessageBox.Show(string.IsNullOrWhiteSpace(output) ? "没有读到状态。" : output, "单次检测");
            }
        }

        private void MuteButton_Click(object sender, EventArgs e)
        {
            Process browser = null;
            foreach (Process p in Process.GetProcesses())
            {
                if ((p.ProcessName.Equals("msedge", StringComparison.OrdinalIgnoreCase) ||
                     p.ProcessName.Equals("chrome", StringComparison.OrdinalIgnoreCase)) &&
                    p.MainWindowHandle != IntPtr.Zero)
                {
                    browser = p;
                    break;
                }
            }
            if (browser == null)
            {
                MessageBox.Show("没有找到浏览器窗口。", "课程监听助手");
                return;
            }
            NativeMethods.ShowWindow(browser.MainWindowHandle, 9);
            NativeMethods.SetForegroundWindow(browser.MainWindowHandle);
            System.Threading.Thread.Sleep(300);
            SendKeys.SendWait("^{m}");
            MessageBox.Show("已发送浏览器静音快捷键 Ctrl+M。", "课程监听助手");
        }

        private void LogButton_Click(object sender, EventArgs e)
        {
            if (!File.Exists(_logPath))
            {
                MessageBox.Show("日志文件还没有生成。", "课程监听助手");
                return;
            }
            Process.Start("notepad.exe", "\"" + _logPath + "\"");
        }

        private void RefreshStatus()
        {
            bool running = IsWorkerRunning();
            _statusLabel.Text = running ? "状态：运行中" : "状态：已停止";
            _statusLabel.ForeColor = running ? Color.Green : Color.Firebrick;
            _startButton.Enabled = !running;
            _stopButton.Enabled = running;

            string course = "-";
            string progress = "-";
            if (File.Exists(_logPath))
            {
                string[] lines = File.ReadAllLines(_logPath, Encoding.UTF8);
                for (int i = lines.Length - 1; i >= 0; i--)
                {
                    string line = lines[i];
                    if (line.IndexOf("progress=", StringComparison.OrdinalIgnoreCase) >= 0)
                    {
                        int idx = line.IndexOf(" progress=", StringComparison.OrdinalIgnoreCase);
                        if (idx > 19)
                        {
                            course = line.Substring(20, idx - 20);
                        }
                        int pidx = line.IndexOf("progress=", StringComparison.OrdinalIgnoreCase);
                        if (pidx >= 0)
                        {
                            string rest = line.Substring(pidx + 9);
                            int end = rest.IndexOf(" lesson=", StringComparison.OrdinalIgnoreCase);
                            progress = end > 0 ? rest.Substring(0, end) : rest;
                        }
                        break;
                    }
                }

                int count = Math.Min(120, lines.Length);
                string[] tail = new string[count];
                Array.Copy(lines, lines.Length - count, tail, 0, count);
                _logBox.Text = string.Join(Environment.NewLine, tail);
                _logBox.SelectionStart = _logBox.Text.Length;
                _logBox.ScrollToCaret();
            }

            _courseLabel.Text = "当前课程：" + course;
            _progressLabel.Text = "总进度：" + progress;
        }
    }

    internal static class NativeMethods
    {
        [System.Runtime.InteropServices.DllImport("user32.dll")]
        public static extern bool SetForegroundWindow(IntPtr hWnd);

        [System.Runtime.InteropServices.DllImport("user32.dll")]
        public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    }
}
