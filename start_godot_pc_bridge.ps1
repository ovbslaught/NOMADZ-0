# =============================================================================
# NOMADZ-0 / WORMHOLE — 1-CLICK GODOT PC <-> PHONE MCP BRIDGE
# =============================================================================
# Connects Godot 4.x (with godot_mcp_toolkit plugin) on your Windows PC directly
# to Antigravity on your S23 Ultra over LAN (192.168.1.57) or Tailscale
# (100.110.110.108) on port 16550.
# - Zero Windows Firewall rules required (uses outbound reverse TCP streams)
# - Zero tokens written to cloud storage (ephemeral token sent over direct socket)
# =============================================================================

param(
    [string[]]$PhoneHosts = @("192.168.1.57", "100.110.110.108"),
    [int]$PhonePort = 16550
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  NOMADZ-0 : GODOT PC <-> S23 ULTRA LIVE MCP BRIDGE       " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# Embedded C# fast bidirectional stream relay so multiple WebSocket & LSP
# connections run concurrently at native speed without PowerShell runspace overhead.
$csharpCode = @"
using System;
using System.IO;
using System.Net.Sockets;
using System.Text;
using System.Threading.Tasks;

public static class GodotStreamRelay {
    public static void OpenReverseStream(string phoneHost, int phonePort, string streamId, int localTargetPort) {
        Task.Run(async () => {
            TcpClient localClient = null;
            TcpClient phoneClient = null;
            try {
                localClient = new TcpClient();
                localClient.NoDelay = true;
                await localClient.ConnectAsync("127.0.0.1", localTargetPort);

                phoneClient = new TcpClient();
                phoneClient.NoDelay = true;
                await phoneClient.ConnectAsync(phoneHost, phonePort);

                NetworkStream localStream = localClient.GetStream();
                NetworkStream phoneStream = phoneClient.GetStream();

                string header = "{\"type\":\"stream\",\"stream_id\":\"" + streamId + "\"}\n";
                byte[] headerBytes = Encoding.UTF8.GetBytes(header);
                await phoneStream.WriteAsync(headerBytes, 0, headerBytes.Length);
                await phoneStream.FlushAsync();

                Task t1 = localStream.CopyToAsync(phoneStream);
                Task t2 = phoneStream.CopyToAsync(localStream);
                await Task.WhenAny(t1, t2);
            } catch (Exception) {
            } finally {
                try { if (localClient != null) localClient.Close(); } catch {}
                try { if (phoneClient != null) phoneClient.Close(); } catch {}
            }
        });
    }
}
"@

Add-Type -TypeDefinition $csharpCode -Language CSharp -ErrorAction SilentlyContinue

function Get-GodotMcpState {
    $registryPath = Join-Path $env:APPDATA "godot-mcp-toolkit\projects.json"
    $editorPort = 6550
    $runtimePort = $null
    $lspPort = 6005
    $projectPath = "D:/WORMHOLE/NOMADZ-0"
    $mcpToken = ""

    if (Test-Path $registryPath) {
        try {
            $reg = Get-Content $registryPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($reg -and $reg.by_path) {
                $props = $reg.by_path.PSObject.Properties
                $chosen = $null
                foreach ($p in $props) {
                    if ($p.Name -match "nomadz") { $chosen = $p; break }
                    $chosen = $p
                }
                if ($chosen) {
                    $projectPath = $chosen.Name
                    $entry = $chosen.Value
                    if ($entry.port) { $editorPort = [int]$entry.port }
                    if ($entry.runtime_port) { $runtimePort = [int]$entry.runtime_port }
                    if ($entry.lsp_port) { $lspPort = [int]$entry.lsp_port }
                    if ($entry.token_path -and (Test-Path $entry.token_path)) {
                        $mcpToken = (Get-Content $entry.token_path -Raw -Encoding UTF8).Trim()
                    }
                }
            }
        } catch {}
    }

    if (-not $mcpToken) {
        $godotUserDir = Join-Path $env:APPDATA "Godot\app_userdata"
        if (Test-Path $godotUserDir) {
            $tokenFiles = Get-ChildItem -Path $godotUserDir -Filter "mcp_token" -Recurse -ErrorAction SilentlyContinue |
                          Sort-Object LastWriteTime -Descending
            if ($tokenFiles -and $tokenFiles.Count -gt 0) {
                $mcpToken = (Get-Content $tokenFiles[0].FullName -Raw -Encoding UTF8).Trim()
            }
        }
    }

    return @{
        editor_port  = $editorPort
        runtime_port = $runtimePort
        lsp_port     = $lspPort
        project_path = $projectPath
        mcp_token    = $mcpToken
    }
}

$state = Get-GodotMcpState
if (-not $state.mcp_token) {
    Write-Host "[!] No active Godot MCP token found yet in %APPDATA%\godot-mcp-toolkit." -ForegroundColor Yellow
    $defaultExe = "D:\WORMHOLE\NOMADZ-0\GAME-DEV\Godot_v4.7-stable_win64.exe"
    $defaultProj = "D:\WORMHOLE\NOMADZ-0\project.godot"
    if ((Test-Path $defaultExe) -and (Test-Path $defaultProj)) {
        Write-Host "[*] Launching Godot Editor on D:\WORMHOLE\NOMADZ-0..." -ForegroundColor Green
        Start-Process -FilePath $defaultExe -ArgumentList "--editor", "--path", "D:\WORMHOLE\NOMADZ-0"
        Start-Sleep -Seconds 4
        $state = Get-GodotMcpState
    } else {
        Write-Host "[*] Please make sure Godot Editor is open with the Godot MCP Toolkit plugin enabled." -ForegroundColor Yellow
        Write-Host "    (Continuing — bridge will automatically pick up the token as soon as Godot opens!)" -ForegroundColor Gray
    }
}

function Find-PhoneHost {
    foreach ($h in $PhoneHosts) {
        Write-Host "[*] Probing S23 Ultra bridge at ${h}:${PhonePort} ..." -ForegroundColor Gray
        try {
            $tc = New-Object System.Net.Sockets.TcpClient
            $ar = $tc.BeginConnect($h, $PhonePort, $null, $null)
            if ($ar.AsyncWaitHandle.WaitOne(2000, $false) -and $tc.Connected) {
                $tc.Close()
                Write-Host "[+] Reached S23 Ultra at ${h}:${PhonePort}!" -ForegroundColor Green
                return $h
            }
            $tc.Close()
        } catch {}
    }
    return $null
}

$activeHost = Find-PhoneHost
if (-not $activeHost) {
    $customHost = Read-Host "Could not auto-reach 192.168.1.57 or 100.110.110.108. Enter Phone IP (or press Enter to retry 192.168.1.57)"
    if ($customHost) { $PhoneHosts = @($customHost) + $PhoneHosts }
}

while ($true) {
    $targetHost = Find-PhoneHost
    if (-not $targetHost) {
        Write-Host "[...] Waiting for S23 Ultra listener on port $PhonePort (retrying in 3s)..." -ForegroundColor Yellow
        Start-Sleep -Seconds 3
        continue
    }

    $controlClient = $null
    try {
        $controlClient = New-Object System.Net.Sockets.TcpClient
        $controlClient.NoDelay = $true
        $controlClient.Connect($targetHost, $PhonePort)
        $stream = $controlClient.GetStream()
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $writer = New-Object System.IO.StreamWriter($stream, $utf8NoBom)
        $writer.AutoFlush = $true
        $reader = New-Object System.IO.StreamReader($stream, $utf8NoBom)

        $state = Get-GodotMcpState
        $handshake = @{
            type         = "control"
            editor_port  = $state.editor_port
            runtime_port = $state.runtime_port
            lsp_port     = $state.lsp_port
            project_path = $state.project_path
            mcp_token    = $state.mcp_token
        } | ConvertTo-Json -Compress

        $writer.WriteLine($handshake)
        $tokenStatus = if ($state.mcp_token) { "READY (len=$($state.mcp_token.Length))" } else { "WAITING FOR GODOT EDITOR" }
        Write-Host "[CONNECTED] Tunnel active -> ${targetHost}:${PhonePort}" -ForegroundColor Green
        Write-Host "            Project : $($state.project_path)" -ForegroundColor Cyan
        Write-Host "            Ports   : Editor=$($state.editor_port) | Runtime=$($state.runtime_port) | LSP=$($state.lsp_port)" -ForegroundColor Cyan
        Write-Host "            Token   : $tokenStatus" -ForegroundColor Cyan
        Write-Host "            Ready! You can now code directly in Godot from Antigravity." -ForegroundColor Green

        $readTask = $reader.ReadLineAsync()
        $lastCheck = [DateTime]::UtcNow

        while ($controlClient.Connected) {
            if ($readTask.Wait(500)) {
                $line = $readTask.Result
                if ($null -eq $line) {
                    Write-Host "[!] Control connection closed by phone." -ForegroundColor Yellow
                    break
                }
                $readTask = $reader.ReadLineAsync()

                try {
                    $cmdObj = $line | ConvertFrom-Json
                    if ($cmdObj.cmd -eq "open_stream") {
                        $state = Get-GodotMcpState
                        $localPort = $state.editor_port
                        if ($cmdObj.target -eq "runtime") {
                            $localPort = if ($state.runtime_port) { [int]$state.runtime_port } else { 6551 }
                        } elseif ($cmdObj.target -eq "lsp") {
                            $localPort = if ($state.lsp_port) { [int]$state.lsp_port } else { 6005 }
                        }
                        [GodotStreamRelay]::OpenReverseStream($targetHost, $PhonePort, [string]$cmdObj.stream_id, [int]$localPort)
                    }
                } catch {
                    Write-Host "[!] Stream command parse error: $_" -ForegroundColor Red
                }
            }

            if (([DateTime]::UtcNow - $lastCheck).TotalSeconds -ge 2.5) {
                $lastCheck = [DateTime]::UtcNow
                $newState = Get-GodotMcpState
                $changed = ($newState.mcp_token -ne $state.mcp_token) -or
                           ($newState.editor_port -ne $state.editor_port) -or
                           ($newState.runtime_port -ne $state.runtime_port)
                $state = $newState
                $hb = @{
                    type         = "heartbeat"
                    editor_port  = $state.editor_port
                    runtime_port = $state.runtime_port
                    lsp_port     = $state.lsp_port
                    project_path = $state.project_path
                    mcp_token    = $state.mcp_token
                } | ConvertTo-Json -Compress
                $writer.WriteLine($hb)
                if ($changed) {
                    $tStat = if ($state.mcp_token) { "READY" } else { "EMPTY" }
                    Write-Host "[SYNC] Updated Godot state -> Editor=$($state.editor_port) Runtime=$($state.runtime_port) Token=$tStat" -ForegroundColor Magenta
                }
            }
        }
    } catch {
        Write-Host "[!] Connection interrupted: $($_.Exception.Message)" -ForegroundColor Yellow
    } finally {
        if ($controlClient) { try { $controlClient.Close() } catch {} }
    }

    Write-Host "[*] Reconnecting in 3 seconds..." -ForegroundColor Gray
    Start-Sleep -Seconds 3
}
