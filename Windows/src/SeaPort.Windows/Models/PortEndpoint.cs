using System.Net;

namespace SeaPort.Windows.Models;

public enum TransportProtocol
{
    Tcp,
    Udp
}

public sealed record PortEndpoint(
    string Address,
    ushort Port,
    TransportProtocol Protocol,
    int ProcessId,
    string ProcessName)
{
    public string DisplayAddress => IPAddress.TryParse(Address, out var address) && address.AddressFamily == System.Net.Sockets.AddressFamily.InterNetworkV6
        ? $"[{Address}]:{Port}"
        : $"{Address}:{Port}";
    public string PortLabel => $":{Port}";
    public string ProtocolLabel => Protocol.ToString().ToUpperInvariant();
    public string LocationLabel => $"{ProtocolLabel} · {Address}";
    public string ProcessLabel => $"PID {ProcessId}";
    public string LocalUrl
    {
        get
        {
            var host = IPAddress.TryParse(Address, out var address)
                ? address.Equals(IPAddress.IPv6Any) || address.Equals(IPAddress.Any) || IPAddress.IsLoopback(address)
                    ? "localhost"
                    : address.AddressFamily == System.Net.Sockets.AddressFamily.InterNetworkV6 ? $"[{address}]" : address.ToString()
                : Address;
            return $"http://{host}:{Port}";
        }
    }
    public string Key => $"{Protocol}:{Address}:{Port}:{ProcessId}";
}
