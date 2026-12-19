// 万宝阁 · Web 验证版桌面外壳
//
// 目标：双击即玩。启动内置 HTTP 服务（资源全部嵌在 exe 内）→ 自动打开浏览器 → 托盘常驻。
// 依赖：.NET Framework 4.x（Windows 自带），无需 Node、无需命令行。
//
// 说人话的三条硬约束：
//   1. 不碰文件系统，所有页面与数据都是嵌入资源 —— 天然没有路径穿越问题。
//   2. 用 TcpListener 而不是 HttpListener —— 避开 URL ACL 需要管理员权限的坑。
//   3. 端口被占用时先探测是不是自己的旧实例，是就把浏览器指过去然后退出。

using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace TobeGodShop
{
    internal static class Program
    {
        private const string AppTitle = "万宝阁";
        // 版本号：与 git tag / docs/ROADMAP.md 保持一致（发布时同步更新）。
        private const string AppVersion = "v0.13.0";
        private const int DefaultPort = 8080;
        private const int PortScanLimit = 20;

        private static TcpListener listener;
        private static NotifyIcon tray;
        private static ApplicationContext appContext;
        private static int boundPort = -1;

        private static readonly Dictionary<string, string> MimeMap =
            new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
            {
                { ".html", "text/html; charset=utf-8" },
                { ".css", "text/css; charset=utf-8" },
                { ".mjs", "text/javascript; charset=utf-8" },
                { ".js", "text/javascript; charset=utf-8" },
                { ".json", "application/json; charset=utf-8" },
                { ".txt", "text/plain; charset=utf-8" },
                { ".wasm", "application/wasm" },
                { ".pck", "application/octet-stream" },
                { ".png", "image/png" },
                { ".jpg", "image/jpeg" },
                { ".svg", "image/svg+xml" },
                { ".ico", "image/x-icon" },
            };

        [STAThread]
        private static void Main(string[] args)
        {
            try
            {
                Application.EnableVisualStyles();

                int wantedPort = DefaultPort;
                bool openBrowser = true;

                foreach (string arg in args)
                {
                    if (arg.StartsWith("--port=", StringComparison.OrdinalIgnoreCase))
                    {
                        int parsed;
                        if (int.TryParse(arg.Substring("--port=".Length), out parsed) && parsed > 0 && parsed < 65536)
                        {
                            wantedPort = parsed;
                        }
                    }
                    else if (arg.Equals("--no-browser", StringComparison.OrdinalIgnoreCase))
                    {
                        openBrowser = false;
                    }
                }

                if (TryAttachToRunning(wantedPort))
                {
                    if (openBrowser) OpenBrowser(wantedPort);
                    return;
                }

                if (!StartServer(wantedPort))
                {
                    MessageBox.Show(
                        "端口被占用，且没有找到已运行的实例。\n请关闭其他占用 8080 端口的程序后重试。",
                        AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }

                if (openBrowser) OpenBrowser(boundPort);

                appContext = new ApplicationContext();
                SetupTray();
                Application.Run(appContext);
            }
            catch (Exception error)
            {
                MessageBox.Show("启动失败：\n" + error.Message, AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
        }

        // ────────────────────────── 服务 ──────────────────────────

        private static bool StartServer(int wantedPort)
        {
            for (int offset = 0; offset < PortScanLimit; offset++)
            {
                int port = wantedPort + offset;
                if (port > 65535) break;

                try
                {
                    TcpListener candidate = new TcpListener(IPAddress.Loopback, port);
                    candidate.Start();
                    listener = candidate;
                    boundPort = port;
                    ThreadPool.QueueUserWorkItem(AcceptLoop);
                    return true;
                }
                catch (SocketException)
                {
                    // 端口被占用，试下一个
                }
            }
            return false;
        }

        private static void AcceptLoop(object state)
        {
            while (true)
            {
                TcpClient client;
                try
                {
                    client = listener.AcceptTcpClient();
                }
                catch
                {
                    return;
                }
                ThreadPool.QueueUserWorkItem(HandleClient, client);
            }
        }

        private static void HandleClient(object state)
        {
            TcpClient client = state as TcpClient;
            if (client == null) return;

            try
            {
                using (client)
                {
                    client.ReceiveTimeout = 3000;
                    client.SendTimeout = 3000;
                    // 关闭前要发 FIN 而不是 RST，否则浏览器可能读到 "connection reset"
                    client.Client.LingerState = new LingerOption(true, 1);

                    NetworkStream stream = client.GetStream();
                    string requestHead = ReadRequestHead(stream);
                    if (requestHead == null) return;
                    bool acceptBrotli = requestHead.IndexOf("br", StringComparison.OrdinalIgnoreCase) >= 0
                        && requestHead.IndexOf("accept-encoding", StringComparison.OrdinalIgnoreCase) >= 0;

                    string[] parts = requestHead.Split(' ');
                    if (parts.Length < 2)
                    {
                        WriteText(stream, 400, "400 Bad Request", "text/plain; charset=utf-8", false);
                        return;
                    }

                    string method = parts[0].ToUpperInvariant();
                    if (method != "GET" && method != "HEAD")
                    {
                        WriteText(stream, 405, "405 Method Not Allowed", "text/plain; charset=utf-8", false);
                        return;
                    }

                    string path = parts[1];
                    int queryIndex = path.IndexOf('?');
                    if (queryIndex >= 0) path = path.Substring(0, queryIndex);

                    byte[] body;
                    string contentType;
                    bool brotli;
                    int status = ResolveAsset(path, acceptBrotli, out body, out contentType, out brotli);
                    WriteResponse(stream, status, contentType, body, method == "HEAD", brotli);
                    try { client.Client.Shutdown(SocketShutdown.Send); } catch { }
                }
            }
            catch
            {
                // 单个请求出错不影响整体服务
            }
        }

        /// <summary>
        /// 读到请求头结束（CRLFCRLF）为止。只读第一行虽然也能拿到 URL，但剩余请求头会留在
        /// 内核接收缓冲区里，导致 close() 退化成 RST，浏览器偶发 connection reset。
        /// </summary>
        private static string ReadRequestHead(NetworkStream stream)
        {
            MemoryStream buffer = new MemoryStream();
            byte[] single = new byte[1];
            byte[] terminator = new byte[] { 13, 10, 13, 10 };
            int matched = 0;

            while (buffer.Length < 8192)
            {
                int read;
                try
                {
                    read = stream.Read(single, 0, 1);
                }
                catch
                {
                    return null;
                }
                if (read <= 0) break;

                buffer.WriteByte(single[0]);
                if (single[0] == terminator[matched])
                {
                    matched++;
                    if (matched == terminator.Length) break;
                }
                else
                {
                    matched = single[0] == terminator[0] ? 1 : 0;
                }
            }

            string text = Encoding.ASCII.GetString(buffer.ToArray());
            return text.Length > 0 ? text : null;
        }

        private static int ResolveAsset(string path, bool acceptBrotli, out byte[] body, out string contentType, out bool brotliUsed)
        {
            brotliUsed = false;
            if (path == "/favicon.ico")
            {
                body = new byte[0];
                contentType = "text/plain; charset=utf-8";
                return 204;
            }

            // Godot Web 导出的文件名是扁平的：/index.wasm -> index.wasm
            string name = path.TrimStart('/');
            if (path == "/" || path == "/index.html")
            {
                name = "index.html";
            }

            // 只接受扁平文件名，杜绝 ../ 与子目录
            if (name.Length == 0 || name.Contains("..") || name.Contains("/") || name.Contains("\\"))
            {
                return WriteTextOut("404 Not Found", out body, out contentType);
            }

            // 预压缩副本优先：xxx.br 命中且客户端接受 br 时直接返回，附带 Content-Encoding
            if (acceptBrotli)
            {
                string sizedExtension = Path.GetExtension(name).ToLowerInvariant();
                if (sizedExtension == ".wasm" || sizedExtension == ".pck" || sizedExtension == ".js" || sizedExtension == ".html" || sizedExtension == ".json")
                {
                    int precompressed = LoadAsset(name + ".br", out body, out contentType);
                    if (precompressed == 200)
                    {
                        contentType = MimeMap.ContainsKey(sizedExtension) ? MimeMap[sizedExtension] : "application/octet-stream";
                        brotliUsed = true;
                        return 200;
                    }
                }
            }

            return LoadAsset(name, out body, out contentType);
        }

        private static int WriteTextOut(string text, out byte[] body, out string contentType)
        {
            body = Encoding.UTF8.GetBytes(text);
            contentType = "text/plain; charset=utf-8";
            return 404;
        }

        private static int LoadAsset(string name, out byte[] body, out string contentType)
        {
            string extension = Path.GetExtension(name);
            contentType = MimeMap.ContainsKey(extension) ? MimeMap[extension] : "application/octet-stream";

            try
            {
                using (Stream resource = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
                {
                    if (resource == null)
                    {
                        return WriteTextOut("404 Not Found", out body, out contentType);
                    }
                    using (MemoryStream memory = new MemoryStream())
                    {
                        resource.CopyTo(memory);
                        body = memory.ToArray();
                    }
                }
                return 200;
            }
            catch
            {
                return WriteTextOut("500 Internal Error", out body, out contentType);
            }
        }

        private static void WriteText(NetworkStream stream, int status, string text, string contentType, bool headOnly)
        {
            WriteResponse(stream, status, contentType, Encoding.UTF8.GetBytes(text), headOnly, false);
        }

        private static void WriteResponse(NetworkStream stream, int status, string contentType, byte[] body, bool headOnly, bool brotli)
        {
            string reason;
            switch (status)
            {
                case 200: reason = "OK"; break;
                case 204: reason = "No Content"; break;
                case 400: reason = "Bad Request"; break;
                case 404: reason = "Not Found"; break;
                case 405: reason = "Method Not Allowed"; break;
                default: reason = "OK"; break;
            }

            StringBuilder head = new StringBuilder();
            head.Append("HTTP/1.1 ").Append(status).Append(' ').Append(reason).Append("\r\n");
            head.Append("Content-Type: ").Append(contentType).Append("\r\n");
            head.Append("Content-Length: ").Append(body.Length).Append("\r\n");
            if (brotli) head.Append("Content-Encoding: br\r\n");
            head.Append("Vary: Accept-Encoding\r\n");
            head.Append("Cache-Control: no-store\r\n");
            head.Append("X-TobeGod-Shop: 1\r\n");
            head.Append("X-TobeGod-Version: ").Append(AppVersion).Append("\r\n");
            // Godot Web 构建需要跨源隔离头（SharedArrayBuffer / 多线程导出）
            head.Append("Cross-Origin-Opener-Policy: same-origin\r\n");
            head.Append("Cross-Origin-Embedder-Policy: require-corp\r\n");
            head.Append("Cross-Origin-Resource-Policy: cross-origin\r\n");
            head.Append("Connection: close\r\n\r\n");

            byte[] headerBytes = Encoding.ASCII.GetBytes(head.ToString());
            stream.Write(headerBytes, 0, headerBytes.Length);
            if (!headOnly && status != 204 && body.Length > 0)
            {
                stream.Write(body, 0, body.Length);
            }
            stream.Flush();
        }

        // ────────────────────────── 托盘与浏览器 ──────────────────────────

        private static void SetupTray()
        {
            tray = new NotifyIcon();
            tray.Icon = CreateIcon();
            tray.Text = AppTitle + " " + AppVersion;
            tray.Visible = true;

            ContextMenu menu = new ContextMenu();
            menu.MenuItems.Add("打开页面", delegate { OpenBrowser(boundPort); });
            menu.MenuItems.Add("关于 " + AppVersion, delegate
            {
                MessageBox.Show(
                    AppTitle + " " + AppVersion + "\n\n单文件 Web 播放器：内置本地 HTTP 服务，用默认浏览器运行。",
                    AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Information);
            });
            menu.MenuItems.Add("-");
            menu.MenuItems.Add("退出", delegate { Shutdown(); });

            tray.ContextMenu = menu;
            tray.DoubleClick += delegate { OpenBrowser(boundPort); };
        }

        private static Icon CreateIcon()
        {
            Bitmap bitmap = new Bitmap(32, 32);
            using (Graphics graphics = Graphics.FromImage(bitmap))
            {
                graphics.SmoothingMode = SmoothingMode.AntiAlias;
                graphics.Clear(Color.Transparent);
                using (SolidBrush gold = new SolidBrush(Color.FromArgb(232, 179, 61)))
                {
                    graphics.FillEllipse(gold, 1, 1, 30, 30);
                }
                using (Font font = new Font("Microsoft YaHei", 17f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (SolidBrush ink = new SolidBrush(Color.FromArgb(36, 26, 5)))
                {
                    graphics.DrawString("宝", font, ink, 6f, 6f);
                }
            }
            return Icon.FromHandle(bitmap.GetHicon());
        }

        private static void OpenBrowser(int port)
        {
            // 固定用 127.0.0.1：监听只绑定 IPv4 回环，localhost 可能先解析到 ::1 导致连接失败
            string url = "http://127.0.0.1:" + port.ToString() + "/";
            try
            {
                System.Diagnostics.Process.Start(url);
            }
            catch
            {
                MessageBox.Show(
                    "浏览器没能自动打开，请手动访问：\n" + url,
                    AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Information);
            }
        }

        private static bool TryAttachToRunning(int port)
        {
            try
            {
                HttpWebRequest request = (HttpWebRequest)WebRequest.Create("http://127.0.0.1:" + port.ToString() + "/");
                // 用 GET 而不是 HEAD：HEAD 的 Content-Length 非零且无 body，部分客户端会判定为异常
                request.Method = "GET";
                request.Timeout = 600;
                request.ReadWriteTimeout = 600;

                using (HttpWebResponse response = (HttpWebResponse)request.GetResponse())
                {
                    bool ours = response.Headers["X-TobeGod-Shop"] == "1";
                    using (Stream stream = response.GetResponseStream())
                    {
                        if (stream != null)
                        {
                            byte[] sink = new byte[256];
                            try { stream.Read(sink, 0, sink.Length); } catch { }
                        }
                    }
                    return ours;
                }
            }
            catch
            {
                return false;
            }
        }

        private static void Shutdown()
        {
            try
            {
                if (tray != null)
                {
                    tray.Visible = false;
                    tray.Dispose();
                }
            }
            catch { }

            try
            {
                if (listener != null) listener.Stop();
            }
            catch { }

            if (appContext != null)
            {
                appContext.ExitThread();
            }
            else
            {
                Application.Exit();
            }
        }
    }
}