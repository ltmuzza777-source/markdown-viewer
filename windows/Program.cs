using System.Diagnostics;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Win32;

namespace MarkdownViewer;

internal static class Program
{
    private const string ProgId = "MarkdownViewer.Markdown";
    private const string AppName = "Markdown Viewer";
    private const int OfnFileMustExist = 0x00001000;
    private const int OfnPathMustExist = 0x00000800;
    private const int OfnExplorer = 0x00080000;
    private const int OfnNoChangeDir = 0x00000008;

    [STAThread]
    private static int Main(string[] args)
    {
        try
        {
            var executable = Environment.ProcessPath;
            if (!string.IsNullOrWhiteSpace(executable))
            {
                try { RegisterFileAssociations(executable); }
                catch { /* Opening files should still work if registration is restricted. */ }
            }

            var path = args.FirstOrDefault(a => !string.IsNullOrWhiteSpace(a))?.Trim('"');
            path ??= ChooseMarkdownFile();
            if (string.IsNullOrWhiteSpace(path))
                return 0;

            path = Path.GetFullPath(path);
            if (!File.Exists(path))
            {
                ShowMessage("The selected Markdown file could not be found.", "Markdown Viewer", 0x10);
                return 1;
            }

            var edge = FindEdge();
            if (edge is null)
            {
                ShowMessage(
                    "Microsoft Edge is required to display Markdown Viewer.\n\nInstall or repair Microsoft Edge, then try again.",
                    "Markdown Viewer", 0x10);
                return 1;
            }

            OpenDocument(edge, path);
            return 0;
        }
        catch (Exception ex)
        {
            ShowMessage("Markdown Viewer could not open this file.\n\n" + ex.Message, "Markdown Viewer", 0x10);
            return 1;
        }
    }

    private static void RegisterFileAssociations(string executable)
    {
        var exe = Path.GetFullPath(executable);
        var icon = $"\"{exe}\",0";
        var command = $"\"{exe}\" \"%1\"";

        using (var appKey = Registry.CurrentUser.CreateSubKey(@"Software\Classes\" + ProgId))
        {
            appKey?.SetValue(null, "Markdown Document");
            appKey?.SetValue("FriendlyTypeName", "Markdown Document");
        }

        using (var iconKey = Registry.CurrentUser.CreateSubKey(@"Software\Classes\" + ProgId + @"\DefaultIcon"))
            iconKey?.SetValue(null, icon);

        using (var commandKey = Registry.CurrentUser.CreateSubKey(@"Software\Classes\" + ProgId + @"\shell\open\command"))
            commandKey?.SetValue(null, command);

        using (var capabilities = Registry.CurrentUser.CreateSubKey(@"Software\MarkdownViewer\Capabilities"))
        {
            capabilities?.SetValue("ApplicationName", AppName);
            capabilities?.SetValue("ApplicationDescription", "A minimal Markdown viewer.");
            capabilities?.SetValue("ApplicationIcon", icon);

            using var associations = capabilities?.CreateSubKey("FileAssociations");
            foreach (var extension in MarkdownExtensions)
                associations?.SetValue(extension, ProgId);
        }

        using (var registered = Registry.CurrentUser.CreateSubKey(@"Software\RegisteredApplications"))
            registered?.SetValue(AppName, @"Software\MarkdownViewer\Capabilities");

        foreach (var extension in MarkdownExtensions)
        {
            using var openWith = Registry.CurrentUser.CreateSubKey(@"Software\Classes\" + extension + @"\OpenWithProgids");
            openWith?.SetValue(ProgId, Array.Empty<byte>(), RegistryValueKind.None);
        }
    }

    private static readonly string[] MarkdownExtensions =
        [".md", ".markdown", ".mdown", ".mkdn", ".mkd"];

    private static string? FindEdge()
    {
        var candidates = new List<string>();

        try
        {
            using var key = Registry.LocalMachine.OpenSubKey(
                @"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe");
            if (key?.GetValue(null) is string registered && !string.IsNullOrWhiteSpace(registered))
                candidates.Add(registered);
        }
        catch { }

        var programFiles = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        var programFilesX86 = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86);
        var localAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);

        candidates.Add(Path.Combine(programFiles, "Microsoft", "Edge", "Application", "msedge.exe"));
        candidates.Add(Path.Combine(programFilesX86, "Microsoft", "Edge", "Application", "msedge.exe"));
        candidates.Add(Path.Combine(localAppData, "Microsoft", "Edge", "Application", "msedge.exe"));

        return candidates.FirstOrDefault(File.Exists);
    }

    private static void OpenDocument(string edge, string markdownPath)
    {
        using var resource = Assembly.GetExecutingAssembly()
            .GetManifestResourceStream("MarkdownViewer.viewer.html")
            ?? throw new InvalidOperationException("The built-in Markdown renderer is missing.");

        using var reader = new StreamReader(resource, Encoding.UTF8);
        var html = reader.ReadToEnd();

        var directory = Path.GetDirectoryName(markdownPath)
            ?? throw new InvalidOperationException("The Markdown file has no parent folder.");
        var baseUri = new Uri(directory.TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar).AbsoluteUri;

        const string offlinePolicy =
            "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; img-src file: data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'none'; object-src 'none'\">";

        html = html.Replace(
            "<head>",
            "<head>\n" + offlinePolicy + "\n<base href=\"" + HtmlAttributeEncode(baseUri) + "\">",
            StringComparison.OrdinalIgnoreCase);

        var markdown = File.ReadAllText(markdownPath, Encoding.UTF8);
        // Use source-generated JSON metadata: Native AOT disables reflection-based serialization.
        var json = JsonSerializer.Serialize(markdown, MarkdownJsonContext.Default.String);

        var scriptStart = html.IndexOf("<script>", StringComparison.OrdinalIgnoreCase);
        if (scriptStart < 0)
            throw new InvalidOperationException("The built-in Markdown renderer is invalid.");

        html = html.Insert(scriptStart, "<script>window.__md = " + json + ";</script>\n");

        var tempDirectory = Path.Combine(Path.GetTempPath(), "MarkdownViewer");
        Directory.CreateDirectory(tempDirectory);
        RemoveOldTemporaryFiles(tempDirectory);

        var pagePath = Path.Combine(tempDirectory, Guid.NewGuid().ToString("N") + ".html");
        File.WriteAllText(pagePath, html, new UTF8Encoding(encoderShouldEmitUTF8Identifier: false));

        var start = new ProcessStartInfo(edge)
        {
            UseShellExecute = false
        };
        start.ArgumentList.Add("--app=" + new Uri(pagePath).AbsoluteUri);
        Process.Start(start);
    }

    private static string HtmlAttributeEncode(string value) =>
        value.Replace("&", "&amp;", StringComparison.Ordinal)
             .Replace("\"", "&quot;", StringComparison.Ordinal)
             .Replace("<", "&lt;", StringComparison.Ordinal);

    private static void RemoveOldTemporaryFiles(string directory)
    {
        try
        {
            var cutoff = DateTime.UtcNow.AddDays(-3);
            foreach (var file in Directory.EnumerateFiles(directory, "*.html"))
            {
                try
                {
                    if (File.GetLastWriteTimeUtc(file) < cutoff)
                        File.Delete(file);
                }
                catch { }
            }
        }
        catch { }
    }

    private static string? ChooseMarkdownFile()
    {
        var fileBuffer = Marshal.AllocHGlobal(65_536);
        var filter = Marshal.StringToHGlobalUni(
            "Markdown files\0*.md;*.markdown;*.mdown;*.mkdn;*.mkd\0All files\0*.*\0\0");
        var title = Marshal.StringToHGlobalUni("Open Markdown file");
        var extension = Marshal.StringToHGlobalUni("md");

        try
        {
            for (var i = 0; i < 32_768; i++)
                Marshal.WriteInt16(fileBuffer, i * 2, 0);

            var dialog = new OpenFileName
            {
                lStructSize = Marshal.SizeOf<OpenFileName>(),
                hwndOwner = IntPtr.Zero,
                hInstance = IntPtr.Zero,
                lpstrFilter = filter,
                lpstrCustomFilter = IntPtr.Zero,
                nMaxCustFilter = 0,
                nFilterIndex = 1,
                lpstrFile = fileBuffer,
                nMaxFile = 32_768,
                lpstrFileTitle = IntPtr.Zero,
                nMaxFileTitle = 0,
                lpstrInitialDir = IntPtr.Zero,
                lpstrTitle = title,
                Flags = OfnFileMustExist | OfnPathMustExist | OfnExplorer | OfnNoChangeDir,
                nFileOffset = 0,
                nFileExtension = 0,
                lpstrDefExt = extension,
                lCustData = IntPtr.Zero,
                lpfnHook = IntPtr.Zero,
                lpTemplateName = IntPtr.Zero,
                pvReserved = IntPtr.Zero,
                dwReserved = 0,
                FlagsEx = 0
            };

            if (!GetOpenFileNameW(ref dialog))
                return null;

            return Marshal.PtrToStringUni(fileBuffer);
        }
        finally
        {
            Marshal.FreeHGlobal(fileBuffer);
            Marshal.FreeHGlobal(filter);
            Marshal.FreeHGlobal(title);
            Marshal.FreeHGlobal(extension);
        }
    }

    private static void ShowMessage(string message, string title, uint type) =>
        _ = MessageBoxW(IntPtr.Zero, message, title, type);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct OpenFileName
    {
        public int lStructSize;
        public IntPtr hwndOwner;
        public IntPtr hInstance;
        public IntPtr lpstrFilter;
        public IntPtr lpstrCustomFilter;
        public int nMaxCustFilter;
        public int nFilterIndex;
        public IntPtr lpstrFile;
        public int nMaxFile;
        public IntPtr lpstrFileTitle;
        public int nMaxFileTitle;
        public IntPtr lpstrInitialDir;
        public IntPtr lpstrTitle;
        public int Flags;
        public short nFileOffset;
        public short nFileExtension;
        public IntPtr lpstrDefExt;
        public IntPtr lCustData;
        public IntPtr lpfnHook;
        public IntPtr lpTemplateName;
        public IntPtr pvReserved;
        public int dwReserved;
        public int FlagsEx;
    }

    [DllImport("comdlg32.dll", EntryPoint = "GetOpenFileNameW", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetOpenFileNameW(ref OpenFileName dialog);

    [DllImport("user32.dll", EntryPoint = "MessageBoxW", CharSet = CharSet.Unicode)]
    private static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);
}


[JsonSerializable(typeof(string))]
internal partial class MarkdownJsonContext : JsonSerializerContext
{
}
