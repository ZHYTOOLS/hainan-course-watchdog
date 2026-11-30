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

            Text = "课程监听助手";
            Size = new Size(900, 650);
            MinimumSize = new Size(760, 500);
            StartPosition = FormStartPosition.CenterScreen;
            Font = new Font("Microsoft YaHei UI", 9F);

            Label title = new Label
            {
                Text = "课程监听助手",
                Font = new Font("Microsoft YaHei UI", 16F, FontStyle.Bold),
                Location = new Point(20, 16),
                Size = new Size(500, 34)
            };
            Controls.Add(title);

            Label repoLabel = new Label
            {
                Text = "GitHub 链接：",
                Location = new Point(510, 20),
                Size = new Size(90, 26)
            };
            Controls.Add(repoLabel);

            _repoUrlBox = new TextBox
            {
                Text = LoadRepoUrl(),
                Location = new Point(600, 18),
                Size = new Size(260, 28)
            };
            Controls.Add(_repoUrlBox);

            Button repoButton = new Button
            {
                Text = "打开/保存链接",
                Location = new Point(720, 54),
                Size = new Size(140, 32)
            };
            repoButton.Click += RepoButton_Click;
            Controls.Add(repoButton);

            _statusLabel = new Label
            {
                Text = "状态：已停止",
                Font = new Font("Microsoft YaHei UI", 11F, FontStyle.Bold),
                ForeColor = Color.Firebrick,
                Location = new Point(20, 62),
                Size = new Size(300, 26)
            };
            Controls.Add(_statusLabel);

            _startButton = new Button
            {
                Text = "启动",
                Location = new Point(20, 98),
                Size = new Size(100, 36)
            };
            _startButton.Click += StartButton_Click;
            Controls.Add(_startButton);

            _stopButton = new Button
            {
                Text = "停止",
                Location = new Point(130, 98),
                Size = new Size(100, 36)
            };
            _stopButton.Click += StopButton_Click;
            Controls.Add(_stopButton);

            Button checkButton = new Button
            {
                Text = "单次检测",
                Location = new Point(240, 98),
                Size = new Size(110, 36)
            };
            checkButton.Click += CheckButton_Click;
            Controls.Add(checkButton);

            Button muteButton = new Button
            {
                Text = "静音",
                Location = new Point(360, 98),
                Size = new Size(90, 36)
            };
            muteButton.Click += MuteButton_Click;
            Controls.Add(muteButton);

            Button logButton = new Button
            {
                Text = "打开日志",
                Location = new Point(460, 98),
                Size = new Size(100, 36)
            };
            logButton.Click += LogButton_Click;
            Controls.Add(logButton);

            Label intervalLabel = new Label
            {
                Text = "检测间隔秒：",
                Location = new Point(20, 148),
                Size = new Size(90, 26)
            };
            Controls.Add(intervalLabel);

            _intervalBox = new NumericUpDown
            {
                Minimum = 2,
                Maximum = 60,
                Value = 5,
                Location = new Point(110, 144),
                Size = new Size(80, 26)
            };
            Controls.Add(_intervalBox);

            _autoNextBox = new CheckBox
            {
                Text = "自动切换下一门课程",
                Checked = true,
                Location = new Point(210, 146),
                Size = new Size(220, 26)
            };
            Controls.Add(_autoNextBox);

            _courseLabel = new Label
            {
                Text = "当前课程：-",
                Location = new Point(20, 184),
                Size = new Size(840, 26)
            };
            Controls.Add(_courseLabel);

            _progressLabel = new Label
            {
                Text = "总进度：-",
                Location = new Point(20, 212),
                Size = new Size(840, 26)
            };
            Controls.Add(_progressLabel);

            Label note = new Label
            {
                Text = "用途：学习参考和技术测试。不可用于违法、代刷倒卖、盈利或规避平台规则。GitHub 链接仅用于查看开源代码；star 只是支持，不作为授权条件。",
                ForeColor = Color.DimGray,
                Location = new Point(20, 244),
                Size = new Size(840, 34)
            };
            Controls.Add(note);

            _logBox = new TextBox
            {
                Multiline = true,
                ReadOnly = true,
                ScrollBars = ScrollBars.Vertical,
                Location = new Point(20, 284),
                Size = new Size(840, 320),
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
