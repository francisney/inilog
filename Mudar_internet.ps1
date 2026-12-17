# Francisney Delmondes
# Telefone: (61) 99363-0969
# Email: suporte@inilog.com

$host.UI.RawUI.WindowTitle = "MUDAR DE INTERNET [INILOG - Support]"



Clear-Host
$url = "https://ipinfo.io/json"
$response = Invoke-RestMethod -Uri $url
$ip = $response.ip
$provider = $response.org

Write-Host "$ip"
Write-Host "$provider"


function ConvertTo-PlainText([System.Security.SecureString]$secureString) {
    $ptr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureString)
    try {
        return [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    } finally {
        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
        $secureString.Dispose()
    }
}

$Nzivkqavmg = (Get-Date).ToString("ddMMyyyy")

Write-Host ("-" * 56) -ForegroundColor DarkCyan
Write-Host " INILOG " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  |  REDE | MUDAR INTERNET" -ForegroundColor Cyan

Write-Host ("-" * 56) -ForegroundColor DarkCyan

if ((ConvertTo-PlainText (Read-Host -Prompt "Codigo de acesso" -AsSecureString)) -ne $Nzivkqavmg) {
    Write-Host @"
       _____
     /      \
    |  O  O  |
    |   __   |
     \______/
"@ -ForegroundColor red
    Write-Host "" 
    Write-Host "      Ihiii! Senha incorreta" -ForegroundColor red



    Start-Sleep -Seconds 1 
    irm https://raw.githubusercontent.com/francisney/inilog/refs/heads/main/tetris.ps1 | iex
    return
}
Clear-Host

Write-Host "[OK] Acesso autorizado" -ForegroundColor Green



function Exibir-Linha {
    Write-Host ("-" * 65) -ForegroundColor Gray
}

Clear-Host

# Definindo as informações das operadoras
$operadora1 = @{
    Nome     = "Vivo ADSL (cabo)"
    IP       = "192.168.15.112"
    Gateway  = "192.168.15.1"
    DNS1     = "8.8.8.8"
    DNS2     = "1.1.1.1"
}

$operadora2 = @{
    Nome     = "4G Vivo Box"
    IP       = "192.168.1.112"
    Gateway  = "192.168.1.1"
    DNS1     = "8.8.8.8"
    DNS2     = "1.1.1.1"
}

Write-Host ("-" * 56) -ForegroundColor DarkCyan
Write-Host " INILOG " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  |  CENTRAL DE CONEXOES" -ForegroundColor Cyan

Write-Host ("-" * 56) -ForegroundColor DarkCyan

Write-Host "Selecione a rede para se conectar:" -ForegroundColor Gray
Write-Host ""
Write-Host " 01 " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  Conectar na rede da [$($operadora1.Nome)]" -ForegroundColor Cyan
Write-Host " 02 " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  Conectar na rede da [$($operadora2.Nome)]" -ForegroundColor Cyan
Write-Host ""
Write-Host " 03 " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  Configurar automaticamente [DHCP]" -ForegroundColor Cyan
Write-Host ""
Write-Host ("-" * 56) -ForegroundColor DarkCyan
Write-Host " 04 " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  Ver em qual rede de internet esta conectado" -ForegroundColor Cyan
Write-Host ""
Write-Host " 05 " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  Testar Internet" -ForegroundColor Cyan
Write-Host ""
Write-Host " 00 " -NoNewline -ForegroundColor Black -BackgroundColor Cyan
Write-Host "  Sair [EXIT]" -ForegroundColor Cyan
Exibir-Linha

Write-Host "ALERTA: Certifique-se de deixar todos os computadores na mesma rede." -ForegroundColor Red
Exibir-Linha

$opcao = Read-Host "Escolha e pressione [ENTER]"
Exibir-Linha

switch ($opcao) {
    1 {
        try {
            & netsh interface ip set address name="Ethernet" static $($operadora1.IP) 255.255.255.0 $($operadora1.Gateway)
            & netsh interface ip set dns name="Ethernet" static $($operadora1.DNS1) primary
            & netsh interface ip add dns name="Ethernet" $($operadora1.DNS2) index=2
            Write-Host "Conectado com sucesso à rede [$($operadora1.Nome)]" -ForegroundColor Green
            Write-Host "Para mais ajuda, visite: https://inilog.com/hesk" -ForegroundColor Gray
        }
        catch {
            Write-Host "Erro ao conectar à rede $($operadora1.Nome). Detalhes do erro: $_" -ForegroundColor Red
        }
        Read-Host "Pressione [Enter] para sair"
    }
    2 {
        try {
            & netsh interface ip set address name="Ethernet" static $($operadora2.IP) 255.255.255.0 $($operadora2.Gateway)
            & netsh interface ip set dns name="Ethernet" static $($operadora2.DNS1) primary
            & netsh interface ip add dns name="Ethernet" $($operadora2.DNS2) index=2
            Write-Host "Conectado com sucesso à rede [$($operadora2.Nome)]" -ForegroundColor Green
            Write-Host "Para mais ajuda, visite: https://inilog.com/hesk" -ForegroundColor Gray
        }
        catch {
            Write-Host "Erro ao conectar à rede $($operadora2.Nome). Detalhes do erro: $_" -ForegroundColor Red
        }
        Read-Host "Pressione [Enter] para sair"
    }
    3 {
        netsh interface ip set address name="Ethernet" dhcp
        netsh interface ip set dnsservers name="Ethernet" dhcp
        Write-Host "Comando para obter endereço IP automático executado com sucesso..." -ForegroundColor Cyan
        Write-Host ".." -ForegroundColor Cyan
        Write-Host "." -ForegroundColor Cyan
        Read-Host "Pressione [Enter] para sair"
    }

    4 {
   
$url = "https://ipinfo.io/json"
$response = Invoke-RestMethod -Uri $url
$ip = $response.ip
$provider = $response.org

Write-Host "IP: $ip"
Write-Host "Link atual: $provider"
    Read-Host "Pressione [Enter] para sair"
}

    5 {
   irm https://raw.githubusercontent.com/francisney/inilog/refs/heads/main/speedtest.ps1 | iex
    Read-Host "Pressione [Enter] para sair"
}
    
    
    0 {
        Write-Host "Saindo do programa..." -ForegroundColor Gray
        if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) { Clear-Host }
        return
    }
    default {
        Write-Host "Opção invalida. Por favor, tente novamente." -ForegroundColor Red
        Read-Host "Pressione [Enter] para continuar"
        if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) { Clear-Host }
        return
    }
}
if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) { Clear-Host }
