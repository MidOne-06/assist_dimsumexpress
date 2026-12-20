$ErrorActionPreference = 'Stop'

$sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
$emulator = Join-Path $sdk 'emulator\emulator.exe'
$avd = 'S23_API_34'

Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class EmulatorWindow {
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int command);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr insertAfter, int x, int y, int cx, int cy, uint flags);
  public struct RECT { public int Left, Top, Right, Bottom; }
}
'@

$qemu = Get-Process -Name 'qemu-system-x86_64' -ErrorAction SilentlyContinue |
  Where-Object { $_.MainWindowTitle -like "Android Emulator - ${avd}:*" } | Select-Object -First 1

if (-not $qemu) {
  Start-Process -FilePath $emulator -ArgumentList "@$avd" | Out-Null
}

for ($attempt = 0; $attempt -lt 120; $attempt++) {
  Start-Sleep -Milliseconds 500
  $qemu = Get-Process -Name 'qemu-system-x86_64' -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowTitle -like "Android Emulator - ${avd}:*" } | Select-Object -First 1
  if ($qemu -and $qemu.MainWindowHandle -ne 0) {
    $rect = New-Object EmulatorWindow+RECT
    [EmulatorWindow]::GetWindowRect($qemu.MainWindowHandle, [ref]$rect) | Out-Null
    [EmulatorWindow]::ShowWindow($qemu.MainWindowHandle, 9) | Out-Null
    [EmulatorWindow]::SetWindowPos($qemu.MainWindowHandle, [IntPtr]::Zero, 100, 100, 900, 1800, 0x0040) | Out-Null
    [EmulatorWindow]::SetForegroundWindow($qemu.MainWindowHandle) | Out-Null
    Write-Output "Emulador $avd visible en 100,100."
    exit 0
  }
}

throw "No se encontró la ventana del emulador $avd después de 60 segundos."
