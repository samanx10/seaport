using System.Runtime.InteropServices;

namespace SeaPort.Windows.Services;

/// <summary>
/// Reads another process's current directory from its PEB (64-bit processes only).
/// Dev servers are usually started with relative paths (`node server.js`, `python -m http.server`),
/// so the working directory is the best hint for the project folder. Returns null whenever it can't read it.
/// </summary>
internal static class ProcessWorkingDirectory
{
    private const uint ProcessQueryInformation = 0x0400;
    private const uint ProcessVmRead = 0x0010;
    private const int ProcessParametersOffset = 0x20;   // PEB.ProcessParameters (x64)
    private const int CurrentDirectoryOffset = 0x38;    // RTL_USER_PROCESS_PARAMETERS.CurrentDirectory.DosPath (x64)

    public static string? TryRead(int processId)
    {
        if (!Environment.Is64BitProcess) return null;
        var handle = OpenProcess(ProcessQueryInformation | ProcessVmRead, false, processId);
        if (handle == 0) return null;
        try
        {
            if (!IsWow64Process(handle, out var isWow64) || isWow64) return null;
            var info = new ProcessBasicInformation();
            if (NtQueryInformationProcess(handle, 0, ref info, Marshal.SizeOf<ProcessBasicInformation>(), out _) != 0) return null;
            if (!ReadPointer(handle, info.PebBaseAddress + ProcessParametersOffset, out var parameters)) return null;

            var header = new byte[16]; // UNICODE_STRING: ushort Length, ushort MaximumLength, (padding), pointer Buffer
            if (!ReadProcessMemory(handle, parameters + CurrentDirectoryOffset, header, header.Length, out _)) return null;
            var length = BitConverter.ToUInt16(header, 0);
            var buffer = (nint)BitConverter.ToInt64(header, 8);
            if (length == 0 || length > 32767 * 2 || buffer == 0) return null;

            var chars = new byte[length];
            if (!ReadProcessMemory(handle, buffer, chars, chars.Length, out _)) return null;
            var path = System.Text.Encoding.Unicode.GetString(chars).TrimEnd('\\');
            return Directory.Exists(path) ? path : null;
        }
        catch (Exception exception) when (exception is ArgumentException or IOException or UnauthorizedAccessException) { return null; }
        finally { CloseHandle(handle); }
    }

    private static bool ReadPointer(nint process, nint address, out nint value)
    {
        var bytes = new byte[8];
        var ok = ReadProcessMemory(process, address, bytes, bytes.Length, out _);
        value = ok ? (nint)BitConverter.ToInt64(bytes, 0) : 0;
        return ok && value != 0;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ProcessBasicInformation
    {
        public nint ExitStatus;
        public nint PebBaseAddress;
        public nint AffinityMask;
        public nint BasePriority;
        public nint UniqueProcessId;
        public nint InheritedFromUniqueProcessId;
    }

    [DllImport("ntdll.dll")]
    private static extern int NtQueryInformationProcess(nint process, int infoClass, ref ProcessBasicInformation info, int size, out int returnLength);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern nint OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inherit, int processId);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool ReadProcessMemory(nint process, nint address, byte[] buffer, int size, out nint read);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool IsWow64Process(nint process, [MarshalAs(UnmanagedType.Bool)] out bool isWow64);
    [DllImport("kernel32.dll")]
    private static extern bool CloseHandle(nint handle);
}
