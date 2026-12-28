using System.Windows.Input;

namespace SeaPort.Windows;

/// <summary>Minimal ICommand; H.NotifyIcon's native tray menu invokes item commands, not Click events.</summary>
public sealed class RelayCommand(Action execute) : ICommand
{
    public event EventHandler? CanExecuteChanged { add { } remove { } }
    public bool CanExecute(object? parameter) => true;
    public void Execute(object? parameter) => execute();
}
