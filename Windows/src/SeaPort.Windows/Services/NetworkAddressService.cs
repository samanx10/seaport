using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using SeaPort.Windows.Models;

namespace SeaPort.Windows.Services;

public sealed class NetworkAddressService
{
    public string? GetPhoneAddress(PortEndpoint endpoint)
    {
        if (!IPAddress.TryParse(endpoint.Address, out var address)) return null;
        if (IPAddress.IsLoopback(address)) return null;
        if (!address.Equals(IPAddress.Any) && !address.Equals(IPAddress.IPv6Any))
            return address.AddressFamily == AddressFamily.InterNetworkV6 ? $"[{address}]" : address.ToString();

        var interfaces = NetworkInterface.GetAllNetworkInterfaces()
            .Where(item => item.OperationalStatus == OperationalStatus.Up && item.NetworkInterfaceType is NetworkInterfaceType.Wireless80211 or NetworkInterfaceType.Ethernet)
            .OrderBy(item => item.NetworkInterfaceType == NetworkInterfaceType.Wireless80211 ? 0 : 1);
        foreach (var item in interfaces)
        {
            var localAddress = item.GetIPProperties().UnicastAddresses
                .Select(entry => entry.Address)
                .FirstOrDefault(candidate => candidate.AddressFamily == AddressFamily.InterNetwork && !IPAddress.IsLoopback(candidate));
            if (localAddress is not null) return localAddress.ToString();
        }
        return null;
    }
}
