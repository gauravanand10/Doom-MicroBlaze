# Two-way terminal for the KC705 USB-UART: shows the firmware log and sends
# keys to DOOM (arrows/WASD move, F fire, Space/E use, Enter, Esc, Tab map,
# 1-7 weapons, R run, Z screenshot). Ctrl+C exits. PuTTY or Tera Term work
# just as well. Everything received is also appended to -Log (default
# results\uart_log.txt) so screenshots can be rebuilt with
#   python tools\frames_from_log.py results\uart_log.txt screenshots_board 3
param([string]$Port = "COM3", [string]$Log = "")
if ($Log -eq "") { $Log = Join-Path (Split-Path -Parent $PSScriptRoot) "results\uart_log.txt" }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Log) | Out-Null
$serial = [System.IO.Ports.SerialPort]::new($Port, 115200, [System.IO.Ports.Parity]::None, 8, [System.IO.Ports.StopBits]::One)
$serial.Handshake = [System.IO.Ports.Handshake]::None
$serial.Open()
[Console]::TreatControlCAsInput = $false
Write-Host "Connected to $Port at 115200 8N1. Keys go to DOOM; Ctrl+C exits. Logging to $Log"
$esc = [char]27
try {
    while ($true) {
        if ($serial.BytesToRead -gt 0) {
            $text = $serial.ReadExisting()
            Write-Host -NoNewline $text
            Add-Content -Path $Log -Value $text -NoNewline
        }
        while ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            switch ($k.Key) {
                'UpArrow'    { $serial.Write("$esc[A") }
                'DownArrow'  { $serial.Write("$esc[B") }
                'RightArrow' { $serial.Write("$esc[C") }
                'LeftArrow'  { $serial.Write("$esc[D") }
                'Escape'     { $serial.Write("$esc") }
                'Enter'      { $serial.Write("`r") }
                'Tab'        { $serial.Write("`t") }
                default      { if ($k.KeyChar -ne [char]0) { $serial.Write([string]$k.KeyChar) } }
            }
        }
        Start-Sleep -Milliseconds 5
    }
} finally {
    if ($serial.IsOpen) { $serial.Close() }
}
