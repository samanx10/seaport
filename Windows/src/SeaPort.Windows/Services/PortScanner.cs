using System.Buffers.Binary;
using System.Net;
using System.Runtime.InteropServices;
using SeaPort.Windows.Models;

namespace SeaPort.Windows.Services;

public sealed class PortScanner
{
    private const uint ErrorInsufficientBuffer = 122;
    private const int TcpTableOwnerPidListener = 3;
    private const int UdpTableOwnerPid = 1;

    public Task<IReadOnlyList<PortEndpoint>> ScanAsync(CancellationToken cancellationToken = default) =>
        Task.Run<IReadOnlyList<PortEndpoint>>(() =>
        {
            cancellationToken.ThrowIfCancellationRequested();
            var endpoints = new List<PortEndpoint>();
            var processNames = new Dictionary<uint, string?>();
            ReadTable<Tcp4Row>(GetTcpTable, 2, TcpTableOwnerPidListener, row =>
            {
                if (row.State == 2 && row.OwningPid > 0)
                    Add(endpoints, CreateEndpoint(new IPAddress(BitConverter.GetBytes(row.LocalAddress)), row.LocalPort, TransportProtocol.Tcp, row.OwningPid, processNames));
            });
            cancellationToken.ThrowIfCancellationRequested();
            ReadTable<Udp4Row>(GetUdpTable, 2, UdpTableOwnerPid, row =>
            {
                if (row.OwningPid > 0)
                    Add(endpoints, CreateEndpoint(new IPAddress(BitConverter.GetBytes(row.LocalAddress)), row.LocalPort, TransportProtocol.Udp, row.OwningPid, processNames));
            });
            cancellationToken.ThrowIfCancellationRequested();
            ReadTable<Tcp6Row>(GetTcp6Table, 23, TcpTableOwnerPidListener, row =>
            {
                if (row.State == 2 && row.OwningPid > 0)
                    Add(endpoints, CreateEndpoint(row.LocalAddressValue, row.LocalPort, TransportProtocol.Tcp, row.OwningPid, processNames));
            });
            cancellationToken.ThrowIfCancellationRequested();
            ReadTable<Udp6Row>(GetUdp6Table, 23, UdpTableOwnerPid, row =>
            {
                if (row.OwningPid > 0)
                    Add(endpoints, CreateEndpoint(row.LocalAddressValue, row.LocalPort, TransportProtocol.Udp, row.OwningPid, processNames));
            });
            // A dual-stack listener shows up once for 0.0.0.0 and once for [::]; keep one row.
            var hasIpv4Wildcard = endpoints.Where(item => item.Address == "0.0.0.0")
                .Select(item => (item.Port, item.Protocol, item.ProcessId)).ToHashSet();
            endpoints.RemoveAll(item => item.Address == "::" && hasIpv4Wildcard.Contains((item.Port, item.Protocol, item.ProcessId)));
            return endpoints.OrderBy(item => item.Port).ThenBy(item => item.Protocol).ThenBy(item => item.Address, StringComparer.Ordinal).ToArray();
        }, cancellationToken);

    private static PortEndpoint? CreateEndpoint(IPAddress address, ushort port, TransportProtocol protocol, uint processId, IDictionary<uint, string?> processNames)
    {
        if (!processNames.TryGetValue(processId, out var processName))
        {
            try
            {
                using var process = System.Diagnostics.Process.GetProcessById(checked((int)processId));
                processName = process.ProcessName;
            }
            catch (ArgumentException)
            {
                processName = null; // the process already exited; its socket row is stale
            }
            catch (Exception exception) when (exception is InvalidOperationException or System.ComponentModel.Win32Exception)
            {
                processName = "Unknown process";
            }
            processNames[processId] = processName;
        }

        return processName is null ? null : new PortEndpoint(address.ToString(), port, protocol, checked((int)processId), processName);
    }

    private static void Add(List<PortEndpoint> endpoints, PortEndpoint? endpoint)
    {
        if (endpoint is not null) endpoints.Add(endpoint);
    }

    private static void ReadTable<T>(TableQuery query, int addressFamily, int tableClass, Action<T> readRow) where T : struct
    {
        uint size = 0;
        uint result = query(IntPtr.Zero, ref size, true, addressFamily, tableClass, 0);
        if ((result != 0 && result != ErrorInsufficientBuffer) || size < sizeof(uint))
            throw new InvalidOperationException($"The Windows endpoint table could not be read (error {result}).");

        var buffer = Marshal.AllocHGlobal(checked((int)size));
        try
        {
            result = query(buffer, ref size, true, addressFamily, tableClass, 0);
            if (result != 0)
                throw new InvalidOperationException($"The Windows endpoint table could not be read (error {result}).");

            var count = unchecked((uint)Marshal.ReadInt32(buffer));
            var rowSize = Marshal.SizeOf<T>();
            for (uint index = 0; index < count; index++)
            {
                var rowAddress = IntPtr.Add(buffer, checked(sizeof(uint) + (int)index * rowSize));
                readRow(Marshal.PtrToStructure<T>(rowAddress));
            }
        }
        finally
        {
            Marshal.FreeHGlobal(buffer);
        }
    }

    private static ushort DecodePort(uint networkOrderPort) => BinaryPrimitives.ReverseEndianness(unchecked((ushort)networkOrderPort));

    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    private delegate uint TableQuery(IntPtr table, ref uint size, [MarshalAs(UnmanagedType.Bool)] bool order, int addressFamily, int tableClass, uint reserved);

    [DllImport("iphlpapi.dll", EntryPoint = "GetExtendedTcpTable", SetLastError = true)]
    private static extern uint GetTcpTable(IntPtr table, ref uint size, [MarshalAs(UnmanagedType.Bool)] bool order, int addressFamily, int tableClass, uint reserved);
    [DllImport("iphlpapi.dll", EntryPoint = "GetExtendedUdpTable", SetLastError = true)]
    private static extern uint GetUdpTable(IntPtr table, ref uint size, [MarshalAs(UnmanagedType.Bool)] bool order, int addressFamily, int tableClass, uint reserved);
    [DllImport("iphlpapi.dll", EntryPoint = "GetExtendedTcpTable", SetLastError = true)]
    private static extern uint GetTcp6Table(IntPtr table, ref uint size, [MarshalAs(UnmanagedType.Bool)] bool order, int addressFamily, int tableClass, uint reserved);
    [DllImport("iphlpapi.dll", EntryPoint = "GetExtendedUdpTable", SetLastError = true)]
    private static extern uint GetUdp6Table(IntPtr table, ref uint size, [MarshalAs(UnmanagedType.Bool)] bool order, int addressFamily, int tableClass, uint reserved);

    [StructLayout(LayoutKind.Sequential)]
    private struct Tcp4Row
    {
        public uint State;
        public uint LocalAddress;
        public uint LocalPortRaw;
        public uint RemoteAddress;
        public uint RemotePortRaw;
        public uint OwningPid;
        public ushort LocalPort => DecodePort(LocalPortRaw);
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct Udp4Row
    {
        public uint LocalAddress;
        public uint LocalPortRaw;
        public uint OwningPid;
        public ushort LocalPort => DecodePort(LocalPortRaw);
    }

    [StructLayout(LayoutKind.Sequential)]
    private unsafe struct Tcp6Row
    {
        public fixed byte LocalAddress[16];
        public uint LocalScopeId;
        public uint LocalPortRaw;
        public fixed byte RemoteAddress[16];
        public uint RemoteScopeId;
        public uint RemotePortRaw;
        public uint State;
        public uint OwningPid;
        public readonly ushort LocalPort => DecodePort(LocalPortRaw);
        public readonly IPAddress LocalAddressValue
        {
            get { fixed (byte* address = LocalAddress) return new IPAddress(new ReadOnlySpan<byte>(address, 16), LocalScopeId); }
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    private unsafe struct Udp6Row
    {
        public fixed byte LocalAddress[16];
        public uint LocalScopeId;
        public uint LocalPortRaw;
        public uint OwningPid;
        public readonly ushort LocalPort => DecodePort(LocalPortRaw);
        public readonly IPAddress LocalAddressValue
        {
            get { fixed (byte* address = LocalAddress) return new IPAddress(new ReadOnlySpan<byte>(address, 16), LocalScopeId); }
        }
    }
}
