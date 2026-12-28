using SeaPort.Windows.Models;
using Xunit;

namespace SeaPort.Windows.Core.Tests;

public sealed class PortEndpointTests
{
    [Fact]
    public void LocalUrlUsesLoopbackHostAndEndpointPort()
    {
        var endpoint = new PortEndpoint("127.0.0.1", 5173, TransportProtocol.Tcp, 42, "vite");

        Assert.Equal("http://localhost:5173", endpoint.LocalUrl);
    }

    [Fact]
    public void LocalUrlPreservesAnExplicitNetworkAddress()
    {
        var endpoint = new PortEndpoint("192.168.1.20", 8080, TransportProtocol.Tcp, 42, "server");

        Assert.Equal("http://192.168.1.20:8080", endpoint.LocalUrl);
    }

    [Fact]
    public void LocalUrlBracketsIpv6Addresses()
    {
        var endpoint = new PortEndpoint("2001:db8::1", 8080, TransportProtocol.Tcp, 42, "server");

        Assert.Equal("http://[2001:db8::1]:8080", endpoint.LocalUrl);
    }

    [Fact]
    public void KeySeparatesProtocolAddressPortAndProcess()
    {
        var first = new PortEndpoint("127.0.0.1", 8080, TransportProtocol.Tcp, 42, "server");
        var samePortDifferentProtocol = new PortEndpoint("127.0.0.1", 8080, TransportProtocol.Udp, 42, "server");

        Assert.NotEqual(first.Key, samePortDifferentProtocol.Key);
    }
}
