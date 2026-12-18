$ErrorActionPreference = "Stop"

$ApiKey      = $env:FOOTBALL_API_KEY
$TwilioSid   = $env:TWILIO_SID
$TwilioToken = $env:TWILIO_TOKEN
$TwilioFrom  = $env:TWILIO_FROM
$WhatsAppTo  = $env:WHATSAPP_TO

if (-not $ApiKey) { throw "FOOTBALL_API_KEY eksik." }

$Tarih        = (Get-Date).ToString("yyyy-MM-dd")
$HedefLigler  = @(203, 39, 140, 135, 78)
$Headers      = @{ "x-apisports-key" = $ApiKey }
$Klasor       = "kuponlar"
if (-not (Test-Path $Klasor)) { New-Item -ItemType Directory -Path $Klasor | Out-Null }

$TumMaclar = @()
foreach ($ligId in $HedefLigler) {
    $url  = "https://v3.football.api-sports.io/fixtures?date=$Tarih&league=$ligId"
    $resp = Invoke-RestMethod -Uri $url -Headers $Headers -Method Get -TimeoutSec 20
    if ($resp.response) { $TumMaclar += $resp.response }
}

$Satirlar = @()
foreach ($m in ($TumMaclar | Select-Object -First 25)) {
    $evAd  = $m.teams.home.name
    $depAd = $m.teams.away.name
    $saat  = ([datetime]$m.fixture.date).ToLocalTime().ToString("HH:mm")

    $Satirlar += [PSCustomObject]@{
        Saat = $saat
        Mac  = "$evAd - $depAd"
        Lig  = $m.league.name
    }
}

$RaporYolu = "$Klasor/gunluk-kupon.md"
$MesajSatirlari = @("Gunun Maclari ($Tarih) - Toplam: $($Satirlar.Count)")
foreach ($s in ($Satirlar | Sort-Object Saat | Select-Object -First 12)) {
    $MesajSatirlari += "- $($s.Saat) | $($s.Mac) ($($s.Lig))"
}
$MesajMetni = $MesajSatirlari -join "`n"

@(
    "# Gunluk Mac Listesi ($Tarih)",
    "",
    ($MesajSatirlari -join "`n")
) -join "`n" | Out-File -FilePath $RaporYolu -Encoding UTF8

if ($TwilioSid -and $TwilioToken -and $TwilioFrom -and $WhatsAppTo) {
    $pair   = "${TwilioSid}:${TwilioToken}"
    $bytes  = [System.Text.Encoding]::ASCII.GetBytes($pair)
    $base64 = [Convert]::ToBase64String($bytes)
    $waHeaders = @{ Authorization = "Basic $base64" }
    $waBody = @{
        From = $TwilioFrom
        To   = $WhatsAppTo
        Body = $MesajMetni
    }
    Invoke-RestMethod -Uri "https://api.twilio.com/2010-04-01/Accounts/$TwilioSid/Messages.json" `
        -Method Post -Headers $waHeaders -Body $waBody | Out-Null
    Write-Host "WhatsApp mesaji gonderildi."
}
