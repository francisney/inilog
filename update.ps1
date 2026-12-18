#requires -Version 5.1
<#
    INILOG | Painel de suporte
    Francisney Delmondes - suporte@inilog.com
    Compativel com Windows PowerShell 5.1 e PowerShell no Windows.
#>
# Entrada sem param/atributos de script para suportar irm | iex.
# Fonte ASCII; [char] preserva a acentuacao em qualquer codificacao do host.

function New-InilogResult {
    param(
        [bool]$Success,
        [string]$Message,
        [string]$Path = ''
    )

    [PSCustomObject]@{
        Success = $Success
        Message = $Message
        Path = $Path
    }
}

function Write-InilogStatus {
    param(
        [string]$Message,
        [ValidateSet('Info', 'Success', 'Warning', 'Error')]
        [string]$Type = 'Info'
    )

    $styles = @{
        Info    = @('[i]', 'Cyan')
        Success = @('[OK]', 'Green')
        Warning = @('[!]', 'Yellow')
        Error   = @('[ERRO]', 'Red')
    }

    $style = $styles[$Type]
    Write-Host (' {0} ' -f $style[0]) -NoNewline -ForegroundColor $style[1]
    Write-Host $Message -ForegroundColor White
}

function Get-InilogConsoleWidth {
    $width = 96
    try {
        $available = [int]$Host.UI.RawUI.WindowSize.Width - 1
        if ($available -ge 32) {
            $width = [Math]::Min(118, $available)
        }
    } catch {
        # Hosts sem RawUI usam a largura padrao.
    }
    return $width
}

function Get-InilogFitText {
    param([string]$Text, [int]$Width)

    if ($Width -le 0) { return '' }
    if ($null -eq $Text) { return '' }
    if ($Text.Length -le $Width) { return $Text }
    if ($Width -le 3) { return $Text.Substring(0, $Width) }
    return $Text.Substring(0, $Width - 3) + '...'
}

function Write-InilogRule {
    param([char]$Character = '-', [ConsoleColor]$Color = 'DarkCyan')
    Write-Host ($Character.ToString() * (Get-InilogConsoleWidth)) -ForegroundColor $Color
}

function Test-InilogAdministrator {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Initialize-InilogState {
    param([string]$DownloadDirectory)

    $script:InilogState = [PSCustomObject]@{
        Version = '2.1.1'
        DownloadDirectory = $DownloadDirectory
        PublicIP = ('Indispon' + [char]0x00ED + 'vel')
        Provider = ('Indispon' + [char]0x00ED + 'vel')
        Filter = ''
        IsAdministrator = (Test-InilogAdministrator)
    }

    $script:InilogActions = @(Get-InilogActions)
    $script:InilogActionMap = @{}
    foreach ($action in $script:InilogActions) {
        if ($script:InilogActionMap.ContainsKey($action.Id)) {
            throw "N$([char]0x00FA)mero de op$([char]0x00E7)$([char]0x00E3)o duplicado: $($action.Id)."
        }
        $script:InilogActionMap[$action.Id] = $action
    }
}

function Update-InilogNetworkInfo {
    try {
        $network = Invoke-RestMethod -Uri 'https://ipinfo.io/json' -TimeoutSec 8 -ErrorAction Stop
        $script:InilogState.PublicIP = ('Indispon' + [char]0x00ED + 'vel')
        $script:InilogState.Provider = ('Indispon' + [char]0x00ED + 'vel')
        if ($network.ip) { $script:InilogState.PublicIP = [string]$network.ip }
        if ($network.org) { $script:InilogState.Provider = [string]$network.org }
    } catch {
        $script:InilogState.PublicIP = ('Indispon' + [char]0x00ED + 'vel')
        $script:InilogState.Provider = 'Sem consulta de rede'
    }
}

function Show-InilogHeader {
    try { Clear-Host } catch {}

    $width = Get-InilogConsoleWidth
    Write-InilogRule
    Write-Host ' INILOG ' -NoNewline -ForegroundColor Black -BackgroundColor Cyan
    Write-Host '  PAINEL DE SUPORTE' -NoNewline -ForegroundColor White
    Write-Host ('  v{0}' -f $script:InilogState.Version) -ForegroundColor DarkGray

    $mode = ('Usu' + [char]0x00E1 + 'rio padr' + [char]0x00E3 + 'o')
    if ($script:InilogState.IsAdministrator) { $mode = 'Administrador' }
    Write-Host (' {0}  |  {1}' -f (Get-Date -Format 'dd/MM/yyyy HH:mm'), $mode) -ForegroundColor DarkGray
    Write-InilogRule

    $networkLine = ' IP: {0}  |  {1}' -f $script:InilogState.PublicIP, $script:InilogState.Provider
    Write-Host (Get-InilogFitText $networkLine $width) -ForegroundColor Gray
    $directoryLine = ' Downloads: {0}' -f $script:InilogState.DownloadDirectory
    Write-Host (Get-InilogFitText $directoryLine $width) -ForegroundColor DarkGray
}

function ConvertFrom-InilogSecureString {
    param([Security.SecureString]$SecureString)

    $pointer = [IntPtr]::Zero
    try {
        $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureString)
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    } finally {
        if ($pointer -ne [IntPtr]::Zero) {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
        }
    }
}

function Format-InilogSize {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N1} KB' -f ($Bytes / 1KB)) }
    return ('{0} B' -f $Bytes)
}

function Test-InilogDownloadedFile {
    param([string]$Path, [string]$Destination, [string]$ContentType)

    $file = Get-Item -LiteralPath $Path -ErrorAction Stop
    if ($file.Length -eq 0) { throw 'O servidor retornou um arquivo vazio.' }

    $extension = [IO.Path]::GetExtension($Destination).ToLowerInvariant()
    if ($extension -eq '.ps1') {
        # Alguns servidores entregam PowerShell valido com Content-Type text/html.
        # Valida o conteudo antes de substituir o arquivo existente.
        $scriptText = [IO.File]::ReadAllText($Path)
        if ($scriptText -match '(?is)\A\s*(?:<!--.*?-->\s*)*(?:<!doctype\s+html\b|<html\b|<head\b|<body\b)') {
            throw ('O endere' + [char]0x00E7 + 'o retornou uma p' + [char]0x00E1 + 'gina HTML em vez do arquivo solicitado.')
        }
        $tokens = $null
        $parseErrors = $null
        [void][Management.Automation.Language.Parser]::ParseInput($scriptText, [ref]$tokens, [ref]$parseErrors)
        if (@($parseErrors).Count -gt 0) {
            throw ('O script recebido cont' + [char]0x00E9 + 'm erro de sintaxe.')
        }
    } elseif ($ContentType -match 'text/html' -and $extension -in @('.exe', '.zip', '.cmd')) {
        throw ('O endere' + [char]0x00E7 + 'o retornou uma p' + [char]0x00E1 + 'gina HTML em vez do arquivo solicitado.')
    }

    if ($extension -in @('.exe', '.zip')) {
        $stream = [IO.File]::OpenRead($Path)
        try {
            $first = $stream.ReadByte()
            $second = $stream.ReadByte()
        } finally {
            $stream.Dispose()
        }
        if ($extension -eq '.exe' -and ($first -ne 0x4D -or $second -ne 0x5A)) {
            throw ('O conte' + [char]0x00FA + 'do recebido n' + [char]0x00E3 + 'o tem o cabe' + [char]0x00E7 + 'alho de um execut' + [char]0x00E1 + 'vel Windows.')
        }
        if ($extension -eq '.zip' -and ($first -ne 0x50 -or $second -ne 0x4B)) {
            throw ('O conte' + [char]0x00FA + 'do recebido n' + [char]0x00E3 + 'o tem o cabe' + [char]0x00E7 + 'alho de um arquivo ZIP.')
        }
    }
}

function Confirm-InilogPackage {
    param([string]$Path, [string]$Expected)
    $actual = (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash
    if ($actual -ne $Expected) { throw 'SHA-256 divergente. Pacote descartado. Verifique a versao oficial.' }
}

function Save-InilogFile {
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [Parameter(Mandatory = $true)][string]$Destination,
        [Parameter(Mandatory = $true)][string]$Description
    )

    $temporary = $null
    $response = $null
    $sourceStream = $null
    $fileStream = $null
    $activity = 'INILOG | ' + $Description
    $extracted = $null

    try {
        $address = [Uri]$Uri
        if (-not $address.IsAbsoluteUri -or $address.Scheme -notin @('http', 'https')) {
            throw ('O endere' + [char]0x00E7 + 'o de download precisa usar HTTP ou HTTPS.')
        }

        $parent = Split-Path -Parent $Destination
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
            New-Item -ItemType Directory -Path $parent -Force -ErrorAction Stop | Out-Null
        }

        $temporaryName = '.inilog-' + [Guid]::NewGuid().ToString('N') + '.download'
        $temporary = Join-Path $parent $temporaryName
        Write-InilogStatus ('Baixando {0}...' -f $Description)

        $request = [Net.HttpWebRequest]::Create($address)
        $request.UserAgent = 'INILOG-Suporte/2.1.1'
        $request.Timeout = 60000
        $request.ReadWriteTimeout = 90000
        $request.AllowAutoRedirect = $true
        $response = $request.GetResponse()
        $total = [long]$response.ContentLength
        $contentType = [string]$response.ContentType
        $sourceStream = $response.GetResponseStream()
        $fileStream = [IO.File]::Create($temporary)
        $buffer = New-Object byte[] 65536
        $received = [long]0
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $lastUpdate = [long]-250

        while (($readCount = $sourceStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            $fileStream.Write($buffer, 0, $readCount)
            $received += $readCount

            if (($clock.ElapsedMilliseconds - $lastUpdate) -ge 200) {
                $percent = -1
                $status = Format-InilogSize $received
                if ($total -gt 0) {
                    $percent = [int][Math]::Min(100, [Math]::Floor(100.0 * $received / $total))
                    $status = '{0}% | {1} / {2}' -f $percent, (Format-InilogSize $received), (Format-InilogSize $total)
                }
                Write-Progress -Id 1 -Activity $activity -Status $status -PercentComplete $percent
                $lastUpdate = $clock.ElapsedMilliseconds
            }
        }

        $fileStream.Dispose()
        $fileStream = $null
        $sourceStream.Dispose()
        $sourceStream = $null

        if ($total -ge 0 -and $received -ne $total) {
            throw 'O download terminou antes de receber todos os dados.'
        }

        # Versoes fixas: conferir antes de substituir uma copia local.
        switch ([IO.Path]::GetFileName($Destination)) {
            'cpu-z.zip' { Confirm-InilogPackage $temporary 'eed42dab7b8bd8a9b27ab7aedf4ab14d313bd6c9bbeed370b2eb0555b34faf18' }
            'Optimizer.exe' { Confirm-InilogPackage $temporary 'b876b0134e92cfc012638c344333901ff732501470bf732179401ba141e0d315' }
            'CrystalDiskInfo.zip' { Confirm-InilogPackage $temporary '1a4cb60b54f721acd878046fd248e911718662450ec843c717d2608a7b5ce4d7' }
            'HWiNFO64.exe' {
                Confirm-InilogPackage $temporary '0f7726ee30f6b040cc13aa9de5a19619545a00dd7515fc17ebea9f9f2996e83c'
                Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop
                $archive = [IO.Compression.ZipFile]::OpenRead($temporary)
                try {
                    $entry = $archive.GetEntry('HWiNFO64.exe')
                    if (-not $entry) { throw 'HWiNFO64.exe ausente no ZIP.' }
                    $extracted = $temporary + '.exe'
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $extracted)
                } finally { $archive.Dispose() }
                Confirm-InilogPackage $extracted '670a7f202ec2086b34e46e9c11d8a00643a44e2f6cff314b13016828fc9efb3f'
                Remove-Item -LiteralPath $temporary -Force -ErrorAction Stop
                $temporary = $extracted
                $extracted = $null
            }
        }
        Test-InilogDownloadedFile -Path $temporary -Destination $Destination -ContentType $contentType
        if (Test-Path -LiteralPath $Destination -PathType Leaf) {
            $previous = $temporary + '.previous'
            [IO.File]::Replace($temporary, $Destination, $previous)
            Remove-Item -LiteralPath $previous -Force -ErrorAction Continue
        } else {
            [IO.File]::Move($temporary, $Destination)
        }
        $temporary = $null
        return (New-InilogResult $true ('Arquivo salvo: {0}' -f $Destination) $Destination)
    } catch {
        return (New-InilogResult $false ('Falha no download de {0}: {1}' -f $Description, $_.Exception.Message))
    } finally {
        if ($fileStream) { $fileStream.Dispose() }
        if ($sourceStream) { $sourceStream.Dispose() }
        if ($response) { $response.Dispose() }
        if ($extracted) { Remove-Item -LiteralPath $extracted -Force -ErrorAction SilentlyContinue }
        if ($temporary -and (Test-Path -LiteralPath $temporary)) {
            Remove-Item -LiteralPath $temporary -Force -ErrorAction SilentlyContinue
        }
        Write-Progress -Id 1 -Activity $activity -Completed
    }
}

function Start-InilogProcess {
    param(
        [string]$Path,
        [string]$Description,
        [string]$Arguments = '',
        [switch]$AsAdministrator
    )

    try {
        $parameters = @{ FilePath = $Path; ErrorAction = 'Stop' }
        if ($Arguments) { $parameters.ArgumentList = $Arguments }
        if ($AsAdministrator) { $parameters.Verb = 'RunAs' }
        Start-Process @parameters | Out-Null
        return (New-InilogResult $true ('{0} iniciado.' -f $Description) $Path)
    } catch {
        return (New-InilogResult $false (('N' + [char]0x00E3 + 'o foi poss' + [char]0x00ED + 'vel iniciar {0}: {1}') -f $Description, $_.Exception.Message))
    }
}

function Open-InilogLinks {
    param([string[]]$Uris, [string]$Description)

    try {
        foreach ($address in $Uris) {
            Start-Process -FilePath $address -ErrorAction Stop | Out-Null
        }
        return (New-InilogResult $true ('{0} aberto no navegador.' -f $Description))
    } catch {
        return (New-InilogResult $false (('N' + [char]0x00E3 + 'o foi poss' + [char]0x00ED + 'vel abrir {0}: {1}') -f $Description, $_.Exception.Message))
    }
}

function Get-InilogPowerShellPath {
    foreach ($name in @('powershell.exe', 'pwsh.exe', 'pwsh')) {
        $candidate = Join-Path $PSHOME $name
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    throw ('N' + [char]0x00E3 + 'o foi poss' + [char]0x00ED + 'vel localizar o execut' + [char]0x00E1 + 'vel do PowerShell.')
}

function Invoke-InilogRemoteScript {
    param([string]$Uri, [string]$Description, [string]$FileName)

    $process = $workDir = $destination = $null
    try {
        $leaf = [IO.Path]::GetFileName($FileName)
        if ($leaf -notmatch '^[a-zA-Z0-9_-]+[.]ps1$') { throw 'Nome de script invalido.' }
        $folder = Join-Path ([IO.Path]::GetTempPath()) ('INILOG-' + [Guid]::NewGuid().ToString('N'))
        $workDir = New-Item -ItemType Directory -Path $folder -ErrorAction Stop
        $destination = Join-Path $workDir.FullName $leaf
        $download = Save-InilogFile -Uri $Uri -Destination $destination -Description $Description
        if (-not $download.Success) { return $download }

        $tokens = $null
        $parseErrors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($destination, [ref]$tokens, [ref]$parseErrors)
        if (@($parseErrors).Count -gt 0) {
            throw ('O script recebido cont' + [char]0x00E9 + 'm erro de sintaxe.')
        }

        $engine = Get-InilogPowerShellPath
        $escapedPath = $destination.Replace("'", "''")
        $command = "& ([ScriptBlock]::Create([IO.File]::ReadAllText('$escapedPath')))"
        Write-InilogStatus ('Executando {0}...' -f $Description)

        # Compartilha o console, sem capturar a entrada/saida das ferramentas interativas.
        # O processo filho mantem o menu aberto mesmo se a ferramenta usar exit.
        $parameters = @{
            FilePath = $engine
            ArgumentList = ('-NoLogo -NoProfile -Command "{0}"' -f $command)
            NoNewWindow = $true
            Wait = $true
            PassThru = $true
            ErrorAction = 'Stop'
        }
        $process = Start-Process @parameters
        if ($process.ExitCode -ne 0) {
            throw (('A ferramenta encerrou com o c' + [char]0x00F3 + 'digo {0}.') -f $process.ExitCode)
        }
        return (New-InilogResult $true ('{0} finalizado.' -f $Description))
    } catch {
        return (New-InilogResult $false ('Falha ao executar {0}: {1}' -f $Description, $_.Exception.Message))
    } finally {
        if ($process) { $process.Dispose() }
        if ($workDir) {
            try {
                if ($destination) { [IO.File]::Delete($destination) }
                [IO.Directory]::Delete($workDir.FullName, $false)
            } catch {
                Write-Warning ("Nao foi possivel liberar o temporario em {0}: {1}" -f $workDir.FullName,$_.Exception.Message)
            }
        }
    }
}

function Show-InilogLogin {
    Show-InilogHeader
    Write-Host ''
    Write-Host ' ACESSO RESTRITO' -ForegroundColor Yellow
    Write-Host ''
    $securePassword = $null
    $typedPassword = $null
    $expectedPassword = $null
    $authenticated = $false

    try {
        $expectedPassword = (Get-Date).ToString('ddMMyyyy')
        $securePassword = Read-Host 'Informe a senha de acesso' -AsSecureString
        $typedPassword = ConvertFrom-InilogSecureString $securePassword
        $authenticated = $typedPassword -eq $expectedPassword
    } finally {
        $typedPassword = $null
        $expectedPassword = $null
        if ($securePassword) { $securePassword.Dispose() }
    }

    if (-not $authenticated) {
        Write-InilogStatus 'Acesso negado. Senha incorreta.' 'Error'
        Start-Sleep -Milliseconds 700
        $game = @{
            Uri = 'https://raw.githubusercontent.com/francisney/inilog/refs/heads/main/tetris.ps1'
            Description = 'Tetris'
            FileName = 'tetris.ps1'
        }
        [void](Invoke-InilogRemoteScript @game)
        return $false
    }

    Write-InilogStatus 'Acesso liberado.' 'Success'
    return $true
}

function New-InilogAction {
    param(
        [int]$Id,
        [string]$Category,
        [string]$Label,
        [ValidateSet('Download', 'Links', 'Script', 'PrintQueue')]
        [string]$Kind,
        [string[]]$Uri,
        [string]$FileName = '',
        [switch]$Run,
        [switch]$Hidden
    )

    [PSCustomObject]@{
        Id = $Id
        Category = $Category
        Label = $Label
        Kind = $Kind
        Uris = @($Uri)
        FileName = $FileName
        Run = [bool]$Run
        Visible = (-not [bool]$Hidden)
    }
}

function Get-InilogActions {
    $system = ('Sistema e manuten' + [char]0x00E7 + [char]0x00E3 + 'o')
    $diagnostics = ('Diagn' + [char]0x00F3 + 'stico e rede')
    $support = 'Impressoras e suporte'

    # Os IDs sao estaveis. Remover uma entrada retira tambem seu comando.
    # Visible controla tanto o menu quanto a busca; os reservados aceitam o ID direto.
    @(
        New-InilogAction -Id 1 -Category $system -Label 'Microsoft Office' -Kind Links -Uri @(
            'https://drive.google.com/file/d/1WLEhOUIJMR3i6xWvYZVaYi13L6PpSGZ7/view',
            'https://c2rsetup.officeapps.live.com/c2r/download.aspx?ProductreleaseID=O365BusinessRetail&platform=x64&language=pt-br&version=O16GA'
        )
        New-InilogAction -Id 3 -Category $system -Label ('Limpar fila de impress' + [char]0x00E3 + 'o') -Kind PrintQueue -Uri 'https://raw.githubusercontent.com/francisney/inilog/refs/heads/main/Zerar_fila_de_impressao.cmd' -FileName 'zerar_fila_de_impressao.cmd'
        New-InilogAction -Id 5 -Category $system -Label 'Revo Uninstaller Portable' -Kind Download -Uri 'https://download.revouninstaller.com/RevoUninstaller_Portable.zip' -FileName 'RevoUninstaller_Portable.zip'
        New-InilogAction -Id 6 -Category $support -Label 'Driver Zebra ZD220/ZD230' -Kind Download -Uri 'https://inilog.com/suporte/628/files/driver-zebra-zd220-e-zd230.zip' -FileName 'driver-zebra-zd220-e-zd230.zip'
        New-InilogAction -Id 7 -Category $support -Label 'Driver MP-4200' -Kind Download -Uri 'https://www.inilog.com/suporte/628/files/MP-4200.zip' -FileName 'MP-4200.zip'
        New-InilogAction -Id 8 -Category $diagnostics -Label 'Advanced IP Scanner' -Kind Download -Uri 'https://download.advanced-ip-scanner.com/download/files/Advanced_IP_Scanner_2.5.4594.1.exe' -FileName 'Advanced_IP_Scanner.exe'
        New-InilogAction -Id 9 -Category 'Reservado' -Label ('Ativa' + [char]0x00E7 + [char]0x00E3 + 'o Windows/Office') -Kind Script -Uri 'https://get.activated.win/' -FileName 'reservado-09.ps1' -Hidden
        New-InilogAction -Id 10 -Category $diagnostics -Label 'CrystalDiskInfo 9.9.5 Portable' -Kind Download -Uri 'https://inilog.com/suporte/628/files/CrystalDiskInfo9_9_5.zip' -FileName 'CrystalDiskInfo.zip'
        New-InilogAction -Id 14 -Category 'Reservado' -Label ('Servi' + [char]0x00E7 + 'o espec' + [char]0x00ED + 'fico 628') -Kind Script -Uri 'https://inilog.com/suporte/628/files/628.ps1' -FileName '628.ps1' -Hidden
        New-InilogAction -Id 15 -Category $system -Label 'Optimizer 17.5' -Kind Download -Uri 'https://github.com/hellzerg/optimizer/releases/download/17.5/Optimizer.exe' -FileName 'Optimizer.exe'
        New-InilogAction -Id 16 -Category $diagnostics -Label 'WinMTR' -Kind Download -Uri 'https://www.inilog.com/suporte/628/files/WinMTR.exe' -FileName 'WinMTR.exe'
        New-InilogAction -Id 17 -Category $diagnostics -Label 'CPU-Z 3.02.1' -Kind Download -Uri 'https://download.cpuid.com/cpu-z/cpu-z_3.02.1-en.zip' -FileName 'cpu-z.zip'
        New-InilogAction -Id 18 -Category $system -Label 'MiniTool Partition Wizard' -Kind Links -Uri 'https://cdn2.minitool.com/?p=pw&e=pw-free'
        New-InilogAction -Id 19 -Category $system -Label 'WinToHDD Free' -Kind Download -Uri 'https://www.easyuefi.com/wintohdd/downloads/WinToHDD_Free.exe' -FileName 'WinToHDD_Free.exe'
        New-InilogAction -Id 20 -Category $system -Label 'Inilog Cloud' -Kind Download -Uri 'https://inilog.com/suporte/628/files/Inilog_Cloud.exe' -FileName 'Inilog_Cloud.exe'
        New-InilogAction -Id 22 -Category $diagnostics -Label 'Teste de velocidade' -Kind Script -Uri 'https://raw.githubusercontent.com/francisney/inilog/refs/heads/main/speedtest.ps1' -FileName 'speedtest.ps1'
        New-InilogAction -Id 24 -Category $system -Label 'Autologon64 - Microsoft Sysinternals' -Kind Download -Uri 'https://live.sysinternals.com/Autologon64.exe' -FileName 'Autologon64.exe'
        New-InilogAction -Id 25 -Category $system -Label 'WinUtil' -Kind Script -Uri 'https://raw.githubusercontent.com/francisney/winutil/refs/heads/main/windev.ps1' -FileName 'windev.ps1'
        New-InilogAction -Id 27 -Category $diagnostics -Label 'MudaLink / Fake Failover' -Kind Download -Uri 'https://inilog.com/suporte/628/files/MudaLink.exe' -FileName 'MudaLink.exe'
        New-InilogAction -Id 29 -Category $support -Label 'Web Control / InilogWeb' -Kind Download -Uri 'https://inilog.com/suporte/628/files/InilogWeb.exe' -FileName 'InilogWeb.exe'
        New-InilogAction -Id 30 -Category $diagnostics -Label 'HWiNFO64 8.60' -Kind Download -Uri 'https://www.sac.sk/download/utildiag/hwi_860.zip' -FileName 'HWiNFO64.exe'
        New-InilogAction -Id 31 -Category $system -Label 'Snappy Driver Installer Origin' -Kind Links -Uri 'https://www.glenn.delahoy.com/snappy-driver-installer-origin/'
        New-InilogAction -Id 34 -Category $support -Label 'Auditoria INILOG' -Kind Download -Uri 'https://inilog.com/upload/INILOG_Auditoria.exe' -FileName 'Auditoria\INILOG_Downloader.exe' -Run
        New-InilogAction -Id 35 -Category $system -Label 'Ninite - Instalar programas' -Kind Links -Uri 'https://ninite.com/'
    )
}

function Get-InilogVisibleActions {
    param([object[]]$Actions, [string]$Filter = '')

    $compare = [Globalization.CultureInfo]::CurrentCulture.CompareInfo
    $options = [Globalization.CompareOptions]::IgnoreCase -bor [Globalization.CompareOptions]::IgnoreNonSpace
    foreach ($action in $Actions) {
        if (-not $action.Visible) { continue }
        $searchText = '{0} {1} {2}' -f $action.Id, $action.Label, $action.Category
        if ([string]::IsNullOrWhiteSpace($Filter) -or
            $compare.IndexOf($searchText, $Filter, $options) -ge 0) {
            $action
        }
    }
}

function Write-InilogMenuCell {
    param([object]$Action, [int]$Width)

    $labelWidth = [Math]::Max(1, $Width - 7)
    $label = Get-InilogFitText $Action.Label $labelWidth
    Write-Host '  ' -NoNewline
    Write-Host (' {0} ' -f $Action.Id.ToString('00')) -NoNewline -ForegroundColor Black -BackgroundColor Cyan
    Write-Host ' ' -NoNewline
    Write-Host ($label.PadRight($labelWidth)) -NoNewline -ForegroundColor White
}

function Show-InilogMenu {
    Show-InilogHeader
    $width = Get-InilogConsoleWidth
    $items = @(Get-InilogVisibleActions -Actions $script:InilogActions -Filter $script:InilogState.Filter)
    $categories = @(('Sistema e manuten' + [char]0x00E7 + [char]0x00E3 + 'o'), ('Diagn' + [char]0x00F3 + 'stico e rede'), 'Impressoras e suporte')
    $twoColumns = $width -ge 90
    $cellWidth = $width
    if ($twoColumns) { $cellWidth = [int][Math]::Floor(($width - 2) / 2) }

    if ($script:InilogState.Filter) {
        Write-Host ''
        $filterLine = ' Busca: {0} | {1} resultado(s)' -f $script:InilogState.Filter, $items.Count
        Write-Host (Get-InilogFitText $filterLine $width) -ForegroundColor Yellow
    }

    foreach ($category in $categories) {
        $group = @($items | Where-Object { $_.Category -eq $category } | Sort-Object Id)
        if ($group.Count -eq 0) { continue }
        Write-Host ''
        Write-Host (' {0} ' -f $category.ToUpperInvariant()) -ForegroundColor Black -BackgroundColor Cyan
        Write-Host (' ' + ('-' * [Math]::Min(32, $width - 1))) -ForegroundColor DarkCyan

        $step = 1
        if ($twoColumns) { $step = 2 }
        for ($index = 0; $index -lt $group.Count; $index += $step) {
            Write-InilogMenuCell -Action $group[$index] -Width $cellWidth
            if ($twoColumns -and ($index + 1) -lt $group.Count) {
                Write-Host '  ' -NoNewline
                Write-InilogMenuCell -Action $group[$index + 1] -Width $cellWidth
            }
            Write-Host ''
        }
    }

    if ($items.Count -eq 0) {
        Write-Host ''
        Write-InilogStatus 'Nenhuma ferramenta encontrada. Use T para mostrar todas.' 'Warning'
    }

    Write-Host ''
    Write-InilogRule
    if ($width -ge 80) {
        Write-Host ' B Buscar  |  T Todas  |  R Atualizar rede  |  P Downloads  |  0 Sair' -ForegroundColor Gray
    } else {
        Write-Host ' B Buscar | T Todas | R Atualizar rede' -ForegroundColor Gray
        Write-Host ' P Downloads | 0 Sair' -ForegroundColor Gray
    }
    Write-InilogRule
}

function Invoke-InilogAction {
    param([object]$Action)

    try {
        switch ($Action.Kind) {
            'Links' {
                return (Open-InilogLinks -Uris $Action.Uris -Description $Action.Label)
            }
            'Script' {
                return (Invoke-InilogRemoteScript -Uri $Action.Uris[0] -Description $Action.Label -FileName $Action.FileName)
            }
            'Download' {
                $destination = Join-Path $script:InilogState.DownloadDirectory $Action.FileName
                $result = Save-InilogFile -Uri $Action.Uris[0] -Destination $destination -Description $Action.Label
                if (-not $result.Success) { return $result }
                if ($Action.Run) {
                    return (Start-InilogProcess -Path $result.Path -Description $Action.Label)
                }
                return $result
            }
            'PrintQueue' {
                $destination = Join-Path $script:InilogState.DownloadDirectory $Action.FileName
                $result = Save-InilogFile -Uri $Action.Uris[0] -Destination $destination -Description $Action.Label
                if (-not $result.Success) { return $result }
                $arguments = '/d /c ""{0}""' -f $result.Path
                return (Start-InilogProcess -Path 'cmd.exe' -Description $Action.Label -Arguments $arguments -AsAdministrator)
            }
            default {
                return (New-InilogResult $false ('Tipo de ferramenta n' + [char]0x00E3 + 'o reconhecido.'))
            }
        }
    } catch {
        return (New-InilogResult $false ('Falha em {0}: {1}' -f $Action.Label, $_.Exception.Message))
    }
}

function Wait-InilogMenu {
    Write-Host ''
    [void](Read-Host 'Pressione Enter para voltar ao menu')
}

function Start-InilogConsole {
    param([string]$DownloadDirectory)

    Initialize-InilogState -DownloadDirectory $DownloadDirectory
    try {
        [Net.ServicePointManager]::SecurityProtocol =
            [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $Host.UI.RawUI.WindowTitle = 'INILOG | Painel de suporte'
    } catch {}

    if (-not (Show-InilogLogin)) { return }

    Write-InilogStatus ('Consultando informa' + [char]0x00E7 + [char]0x00F5 + 'es da conex' + [char]0x00E3 + 'o...')
    Update-InilogNetworkInfo

    while ($true) {
        Show-InilogMenu
        Write-Host ''
        $choiceText = Read-Host ('Op' + [char]0x00E7 + [char]0x00E3 + 'o ou comando')
        if ($null -eq $choiceText) { break }
        $choiceText = $choiceText.Trim()
        if (-not $choiceText) { continue }
        $commandName = $choiceText.ToUpperInvariant()

        if ($commandName -eq '0') {
            if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) { Clear-Host }
            break
        }
        if ($commandName -eq 'B') {
            $filterText = Read-Host ('Buscar por nome ou n' + [char]0x00FA + 'mero (Enter mostra tudo)')
            $script:InilogState.Filter = [string]$filterText
            $script:InilogState.Filter = $script:InilogState.Filter.Trim()
            continue
        }
        if ($commandName -eq 'T') {
            $script:InilogState.Filter = ''
            continue
        }
        if ($commandName -eq 'R') {
            Write-InilogStatus ('Atualizando informa' + [char]0x00E7 + [char]0x00F5 + 'es da conex' + [char]0x00E3 + 'o...')
            Update-InilogNetworkInfo
            continue
        }
        if ($commandName -eq 'P') {
            try {
                $directory = $script:InilogState.DownloadDirectory
                if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
                    New-Item -ItemType Directory -Path $directory -Force -ErrorAction Stop | Out-Null
                }
                $opened = Start-InilogProcess -Path $directory -Description 'Pasta de downloads'
                if (-not $opened.Success) { Write-InilogStatus $opened.Message 'Error'; Wait-InilogMenu }
            } catch {
                Write-InilogStatus $_.Exception.Message 'Error'
                Wait-InilogMenu
            }
            continue
        }

        $selectedId = 0
        if (-not [int]::TryParse($choiceText, [ref]$selectedId) -or
            -not $script:InilogActionMap.ContainsKey($selectedId)) {
            Write-InilogStatus ('Op' + [char]0x00E7 + [char]0x00E3 + 'o inv' + [char]0x00E1 + 'lida. Digite um n' + [char]0x00FA + 'mero do menu ou um dos comandos exibidos.') 'Warning'
            Wait-InilogMenu
            continue
        }

        Write-Host ''
        Write-InilogRule
        Write-Host (' INILOG / {0}' -f $script:InilogActionMap[$selectedId].Label) -ForegroundColor Cyan
        $result = Invoke-InilogAction -Action $script:InilogActionMap[$selectedId]
        if ($result.Success) {
            Write-InilogStatus $result.Message 'Success'
        } else {
            Write-InilogStatus $result.Message 'Error'
        }
        Wait-InilogMenu
    }

    Write-Host ''
    Write-InilogStatus 'INILOG encerrado.' 'Success'
}

if ($env:OS -ne 'Windows_NT') {
    Write-InilogStatus 'Este painel precisa ser executado no Windows com PowerShell 5.1 ou superior.' 'Error'
    return
}

Start-InilogConsole -DownloadDirectory 'C:\ti'
