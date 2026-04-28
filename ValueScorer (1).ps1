# ValueScorer.ps1 - Proprietary Match Scoring Engine
# AK47 SportyClaw / GhosthBot
# Weekend mode (Fri/Sat/Sun): up to 80 matches
# Weekday mode (Mon-Thu): up to 50 matches

param(
    [string]$InputFile = "today-matches.txt",
    [string]$OutputFile = "value-matches.txt",
    [string]$DrawOutputFile = "draw-matches.txt",
    [switch]$Verbose
)

$dayOfWeek = (Get-Date).DayOfWeek
$isWeekend = $dayOfWeek -in @("Friday","Saturday","Sunday")
$TopN = if ($isWeekend) { 80 } else { 50 }
$mode = if ($isWeekend) { "WEEKEND MODE ($TopN max)" } else { "WEEKDAY MODE ($TopN max)" }

$leagueTiers = @{
    "England Premier League"=10;"La Liga"=10;"Bundesliga"=10;"Serie A"=10;"Ligue 1"=10
    "Champions League"=10;"Europa League"=9;"Conference League"=9
    "Championship"=8;"Eredivisie"=8;"Liga Portugal "=8;"Primeira Liga"=8
    "Ekstraklasa"=8;"Super Lig"=8;"Romania Superliga"=8;"Scottish Premiership"=8
    "Superliga"=7;"MLS"=7;"Eliteserien"=7;"Allsvenskan"=7;"Superettan"=7
    "Denmark Superliga"=7;"Serbia Superliga"=7;"League One"=6;"League Two"=6
    "LALIGA HYPERMOTION"=6;"Ligue 2"=6;"Serie B"=6;"2. Bundesliga"=6
    "Eerste Divisie"=6;"Liga Portugal 2"=6;"Norway 1st Division"=5
    "Hungary NB"=4;"Colombia Liga"=4;"Brazil Serie C"=4;"Brazil Serie A"=5
    "Argentina Primera LPF"=4;"Argentina Primera Nacional"=2
}

$drawLeagues = @{
    "Serie A"=10;"LALIGA HYPERMOTION"=10;"La Liga"=9;"Serie B"=10;"Ligue 2"=9
    "Championship"=9;"Ekstraklasa"=9;"League One"=8;"League Two"=8;"Ligue 1"=8
    "Bundesliga"=7;"Eredivisie"=8;"Super Lig"=8;"Liga Portugal "=8
    "Romania Superliga"=9;"Serbia Superliga"=9;"Superliga"=8
    "Denmark Superliga"=7;"Eliteserien"=7;"Allsvenskan"=7;"Superettan"=7
    "Scottish Premiership"=7;"Argentina Primera LPF"=8;"Brazil Serie C"=7
    "Colombia Liga"=7;"England Premier League"=7;"2. Bundesliga"=7
}

$excludePatterns = @(
    "U16","U17","U18","U19","U20","U21","U23","Youth","Reserve",
    "Women","Femeni","Feminine","Futsal","Beach","Friendly","Amateur",
    "Faroe Islands","Venezuela","Uruguay","Paraguay","Senegal",
    "Saudi Division","Peru Liga","Costa Rica",
    "Argentina Primera B","Argentina Primera C","Norway 3rd",
    "Brazil U20","Belgium U21","Poland III","AFC Challenge","Open Cup",
    "Division Intermedia","Division de Honor","Liga de Ascenso",
    "Hanwell","Farnham","Taunton","Woking","Wealdstone","Aldershot",
    "Southend","Needham","Stourbridge","Boston United","Kolmonen",
    "China League 2","Copa Verde","Copa do Nordeste","Uzbekistan",
    "Harju","Aarhus Fremad","Middelfart","Piikkion","Toukolan","Tunisia"
)

function Get-LeagueTier { param([string]$line)
    foreach ($key in ($leagueTiers.Keys | Sort-Object { $leagueTiers[$_] } -Descending)) {
        if ($line -match [regex]::Escape($key)) { return $leagueTiers[$key] }
    }
    return 1
}

function Get-DrawLeagueTier { param([string]$line)
    foreach ($key in ($drawLeagues.Keys | Sort-Object { $drawLeagues[$_] } -Descending)) {
        if ($line -match [regex]::Escape($key)) { return $drawLeagues[$key] }
    }
    return 3
}

function Should-Exclude { param([string]$line)
    foreach ($p in $excludePatterns) { if ($line -match $p) { return $true } }
    return $false
}

function Parse-Odds { param([string]$line)
    $r = @{Home=0.0;Draw=0.0;Away=0.0;Valid=$false}
    if ($line -match '1:\s*([\d.]+).*X:\s*([\d.]+).*2:\s*([\d.]+)') {
        $h=[double]$Matches[1];$d=[double]$Matches[2];$a=[double]$Matches[3]
        if ($h -gt 1.0 -and $d -gt 1.0 -and $a -gt 1.0 -and $h -lt 20 -and $a -lt 20) {
            $r.Home=$h;$r.Draw=$d;$r.Away=$a;$r.Valid=$true
        }
    }
    return $r
}

function Score-ValueMatch { param([double]$homeOdds,[double]$drawOdds,[double]$awayOdds,[int]$tier)
    $score=0.0; $sweet=@()
    foreach ($o in @($homeOdds,$awayOdds)) {
        if ($o -ge 1.30 -and $o -le 2.50) {
            $sweet += $o
            if ($o -ge 1.70 -and $o -le 2.10)      { $score += 4.0 }
            elseif ($o -ge 1.50 -and $o -lt 1.70)  { $score += 3.5 }
            elseif ($o -ge 1.30 -and $o -lt 1.50)  { $score += 2.5 }
            elseif ($o -gt 2.10 -and $o -le 2.50)  { $score += 2.0 }
        }
    }
    if ($sweet.Count -eq 0) { return 0.0 }
    if ($sweet.Count -ge 2) { $score += 2.0 }
    $score = $score * (0.3 + ($tier * 0.12))
    $gap = [Math]::Abs($homeOdds - $awayOdds)
    if ($gap -le 0.50) { $score += 2.0 } elseif ($gap -le 0.80) { $score += 1.0 }
    if ($homeOdds -lt 1.30 -or $awayOdds -lt 1.30) { $score -= 2.0 }
    return [Math]::Round($score,2)
}

function Score-DrawMatch { param([double]$homeOdds,[double]$drawOdds,[double]$awayOdds,[int]$valueTier,[int]$drawTier)
    $score=0.0
    if ($drawOdds -ge 2.80 -and $drawOdds -le 3.60) {
        if ($drawOdds -ge 3.00 -and $drawOdds -le 3.30)      { $score += 6.0 }
        elseif ($drawOdds -ge 2.80 -and $drawOdds -lt 3.00)  { $score += 4.5 }
        elseif ($drawOdds -gt 3.30 -and $drawOdds -le 3.60)  { $score += 4.0 }
    } elseif ($drawOdds -gt 3.60 -and $drawOdds -le 4.00) { $score += 2.5 }
    else { return 0.0 }
    $gap = [Math]::Abs($homeOdds - $awayOdds)
    if ($gap -le 0.20)      { $score += 5.0 }
    elseif ($gap -le 0.50)  { $score += 4.0 }
    elseif ($gap -le 0.80)  { $score += 2.5 }
    elseif ($gap -le 1.20)  { $score += 1.0 }
    else { return 0.0 }
    $minOdds = [Math]::Min($homeOdds,$awayOdds)
    if ($minOdds -lt 1.40) { $score -= 4.0 }
    elseif ($minOdds -lt 1.60) { $score -= 2.0 }
    elseif ($minOdds -ge 1.80) { $score += 1.5 }
    $score = $score * (0.4 + ($drawTier * 0.08))
    if ($valueTier -ge 8) { $score += 1.5 } elseif ($valueTier -ge 6) { $score += 0.8 }
    return [Math]::Round($score,2)
}

Write-Host ""
Write-Host "VALUE SCORER - $mode" -ForegroundColor Magenta
Write-Host "Value: 1.30-2.50 | Draws: 2.80-3.60 | Junk filtered" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $InputFile)) { Write-Host "ERROR: $InputFile not found" -ForegroundColor Red; exit 1 }

$rawLines = Get-Content $InputFile -Encoding UTF8
$allMatches=@(); $allDraws=@()
$excluded=0; $noOdds=0; $outOfRange=0; $lowTier=0

foreach ($line in $rawLines) {
    $line = $line.Trim() -replace '[^\x20-\x7E]',' '
    if ($line.Length -lt 20) { continue }
    if (-not ($line -match "^\d{2}:\d{2}")) { continue }
    if (Should-Exclude $line) { $excluded++; continue }
    $odds = Parse-Odds $line
    if (-not $odds.Valid) { $noOdds++; continue }
    $tier = Get-LeagueTier $line
    if ($tier -lt 2) { $lowTier++; continue }
    $cleanLine = $line -replace '"',"'" -replace '\\',"/"
    $hasValue = ($odds.Home -ge 1.30 -and $odds.Home -le 2.50) -or ($odds.Away -ge 1.30 -and $odds.Away -le 2.50)
    if ($hasValue) {
        $vScore = Score-ValueMatch -homeOdds $odds.Home -drawOdds $odds.Draw -awayOdds $odds.Away -tier $tier
        if ($vScore -gt 0) {
            $allMatches += [PSCustomObject]@{ Line=$cleanLine;Score=$vScore;Tier=$tier;Home=$odds.Home;Draw=$odds.Draw;Away=$odds.Away }
        }
    } else { $outOfRange++ }
    $drawTier = Get-DrawLeagueTier $line
    $dScore = Score-DrawMatch -homeOdds $odds.Home -drawOdds $odds.Draw -awayOdds $odds.Away -valueTier $tier -drawTier $drawTier
    if ($dScore -gt 0) {
        $allDraws += [PSCustomObject]@{ Line=$cleanLine;Score=$dScore;Tier=$tier;DrawTier=$drawTier;Home=$odds.Home;Draw=$odds.Draw;Away=$odds.Away;DrawOdds=$odds.Draw }
    }
}

$topMatches = $allMatches | Sort-Object Score -Descending | Select-Object -First $TopN
$topDraws   = $allDraws   | Sort-Object Score -Descending | Select-Object -First 40

Write-Host "Excluded (junk/youth)      : $($excluded + $lowTier)" -ForegroundColor DarkGray
Write-Host "No valid odds              : $noOdds" -ForegroundColor DarkGray
Write-Host "Out of value range         : $outOfRange" -ForegroundColor DarkGray
Write-Host "Value matches found        : $($allMatches.Count)" -ForegroundColor Yellow
Write-Host "Selected top               : $($topMatches.Count)" -ForegroundColor Green
Write-Host "Draw candidates found      : $($allDraws.Count)" -ForegroundColor Cyan
Write-Host "Draw matches selected      : $($topDraws.Count)" -ForegroundColor Cyan
Write-Host ""

if ($topMatches.Count -eq 0) { Write-Host "No value matches found!" -ForegroundColor Red; exit 1 }

if ($Verbose) {
    Write-Host "TOP 10 VALUE:" -ForegroundColor Yellow
    foreach ($m in $topMatches | Select-Object -First 10) {
        Write-Host "  [V:$($m.Score) T:$($m.Tier)] $($m.Line.Substring(0,[Math]::Min(85,$m.Line.Length)))" -ForegroundColor White
    }
    Write-Host ""
    Write-Host "TOP 10 DRAWS:" -ForegroundColor Cyan
    foreach ($m in $topDraws | Select-Object -First 10) {
        Write-Host "  [D:$($m.Score) DT:$($m.DrawTier)] X:$($m.DrawOdds) Gap:$([Math]::Round([Math]::Abs($m.Home-$m.Away),2)) | $($m.Line.Substring(0,[Math]::Min(70,$m.Line.Length)))" -ForegroundColor White
    }
    Write-Host ""
}

"# VALUE MATCHES - $(Get-Date -Format 'yyyy-MM-dd HH:mm') | $mode | Top $($topMatches.Count)" | Out-File $OutputFile -Encoding UTF8
foreach ($m in $topMatches) { $m.Line | Out-File $OutputFile -Encoding UTF8 -Append }
Write-Host "Saved: $OutputFile" -ForegroundColor Green

"# DRAW CANDIDATES - $(Get-Date -Format 'yyyy-MM-dd HH:mm') | Top $($topDraws.Count)" | Out-File $DrawOutputFile -Encoding UTF8
foreach ($m in $topDraws) {
    "$($m.Line) [DS:$($m.Score) X:$($m.DrawOdds) Gap:$([Math]::Round([Math]::Abs($m.Home-$m.Away),2))]" | Out-File $DrawOutputFile -Encoding UTF8 -Append
}
Write-Host "Saved: $DrawOutputFile" -ForegroundColor Cyan
