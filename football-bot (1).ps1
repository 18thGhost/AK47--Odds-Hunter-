# football-bot.ps1 - AK47 SportyClaw / GhosthBot
# Dual AI Football Intelligence Bot
# Claude + Gemini | Daily automated picks to Telegram
# Format: Straight Wins | 2 Odds Hunter | Goals | Draws 4/4 + 7/7 | 2 Bet Slips

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$todayStr     = (Get-Date).ToString("yyyy-MM-dd")
$todayDisplay = (Get-Date).ToString("dddd, dd MMMM yyyy")
$dayOfWeek    = (Get-Date).DayOfWeek
$isWeekend    = $dayOfWeek -in @("Friday","Saturday","Sunday")
$dayMode      = if ($isWeekend) { "WEEKEND" } else { "WEEKDAY" }

Write-Host ""
Write-Host "DUAL-AI VALUE ODDS HUNTER" -ForegroundColor Magenta
Write-Host "Claude + Gemini | Top Leagues | $dayMode MODE" -ForegroundColor Cyan
Write-Host ""

# Load config
$config     = Get-Content "telegram-config.txt"
$BOT_TOKEN  = ($config | Select-String "BOT_TOKEN=(.*)").Matches.Groups[1].Value
$CHAT_ID    = ($config | Select-String "CHAT_ID=(.*)").Matches.Groups[1].Value
$CLAUDE_KEY = (Get-Content "claude-api-key.txt" -Encoding UTF8).Trim()
$GEMINI_KEY = (Get-Content "gemini-api-key.txt" -Encoding UTF8).Trim()

if (-not (Test-Path "today-matches.txt")) { Write-Host "No matches file" -ForegroundColor Red; Read-Host; exit }

# PHASE 0: VALUE SCORER
Write-Host "[0/3] ValueScorer filtering matches..." -ForegroundColor Yellow
& ".\ValueScorer.ps1" -InputFile "today-matches.txt" -OutputFile "value-matches.txt" -DrawOutputFile "draw-matches.txt"
if (-not (Test-Path "value-matches.txt")) { Copy-Item "today-matches.txt" "value-matches.txt" }

$matchesRaw = Get-Content "value-matches.txt" -Raw -Encoding UTF8
$filtered = @()
foreach ($line in ($matchesRaw -split "`n")) {
    $line = $line.Trim()
    if ($line -match "^\d{2}:\d{2}") { $filtered += $line }
}

$drawRaw = Get-Content "draw-matches.txt" -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
$drawFiltered = @()
foreach ($line in ($drawRaw -split "`n")) {
    $line = $line.Trim()
    if ($line -match "^\d{2}:\d{2}") { $drawFiltered += $line }
}

$thinDay = $filtered.Count -lt 20
$thinDayNote = if ($thinDay) { "THIN DAY: Only $($filtered.Count) matches. Be extra selective. Top picks only." } else { "Normal day - full analysis." }

Write-Host "Value matches loaded : $($filtered.Count)" -ForegroundColor Green
Write-Host "Draw candidates      : $($drawFiltered.Count)" -ForegroundColor Cyan
if ($thinDay) { Write-Host "  [THIN DAY] Conservative mode active" -ForegroundColor Yellow }
if ($filtered.Count -lt 5) { Write-Host "Too few matches" -ForegroundColor Red; Read-Host; exit }

$matchText = ($filtered -join "`n") -replace '[^\x20-\x7E]',' ' -replace '"',"'" -replace '\\',"/"
$drawText  = ($drawFiltered -join "`n") -replace '[^\x20-\x7E]',' ' -replace '"',"'" -replace '\\',"/"

function Clean-Text { param([string]$t); return $t -replace '[^\x20-\x7E\n]','' }

function Send-TG {
    param([string]$text)
    try {
        $text = Clean-Text $text
        if ($text.Length -gt 4000) { $text = $text.Substring(0,3950) + "`n...(truncated)" }
        $enc = [uri]::EscapeDataString($text)
        Invoke-WebRequest -Uri "https://api.telegram.org/bot$BOT_TOKEN/sendMessage?chat_id=$CHAT_ID&text=$enc&parse_mode=HTML" -UseBasicParsing -TimeoutSec 30 | Out-Null
        return $true
    } catch { return $false }
}

# PHASE 1: GEMINI
Write-Host "[1/3] Gemini analyzing..." -ForegroundColor Yellow

$geminiPrompt = @"
You are an elite football analyst. Analyze these $($filtered.Count) matches.
Reason from ODDS PATTERNS ONLY. Never invent form or H2H data.
Focus on TOP leagues: Premier League, Championship, La Liga, Bundesliga, Serie A, Ligue 1.

TASK 1 - BANKER WINS (odds 1.30-1.80 only)
Top 12 home/away wins that signal near certainty from odds dominance.
State: Match | Pick | Odds | Why odds signal dominance

TASK 2 - VALUE PICKS (odds 1.80-3.00)
Top 12 value opportunities — wins, over/under goals, any market.
State: Match | Market | Odds | Why mispriced

TASK 3 - GOALS ANALYSIS (15-20 picks)
Over 1.5 Goals, Over 2.5 Goals, Under 3.5 Goals
Balanced 3-way odds = open game = overs | Heavy favourite = controlled = unders
State: Match | Market | Est. Odds | Signal

TASK 4 - DRAW RADAR (12 best draws)
Draw odds 2.80-3.60 sweet spot | Home/away gap within 0.50 = draw prone
High draw leagues: Serie A, Championship, LALIGA HYPERMOTION, Serie B
State: Match | Draw @ X.XX | Gap | Conf: HIGH/MEDIUM

VALUE MATCHES:
$matchText

DRAW CANDIDATES:
$drawText
"@

$geminiBody = @{
    contents = @(@{ parts = @(@{ text = $geminiPrompt }) })
    generationConfig = @{ temperature = 0.3; maxOutputTokens = 4096 }
} | ConvertTo-Json -Depth 10

$geminiAnalysis = ""
try {
    $r = Invoke-RestMethod -Uri "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$GEMINI_KEY" `
        -Method Post -Body $geminiBody -ContentType "application/json" -TimeoutSec 150
    $geminiAnalysis = Clean-Text $r.candidates[0].content.parts[0].text
    Write-Host "  [OK] Gemini complete" -ForegroundColor Green
    $geminiAnalysis | Out-File "gemini-analysis-$todayStr.txt" -Encoding UTF8
} catch {
    Write-Host "  [WARN] Gemini failed: $($_.Exception.Message)" -ForegroundColor Yellow
    if ($_.Exception.Response) {
        try { $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream()); Write-Host $reader.ReadToEnd() -ForegroundColor Red } catch {}
    }
    $geminiAnalysis = "Gemini unavailable - Claude working independently"
    Start-Sleep -Seconds 10
    Write-Host "  [RETRY] Attempting Gemini again..." -ForegroundColor Yellow
    try {
        $r2 = Invoke-RestMethod -Uri "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$GEMINI_KEY" `
            -Method Post -Body $geminiBody -ContentType "application/json" -TimeoutSec 150
        $geminiAnalysis = Clean-Text $r2.candidates[0].content.parts[0].text
        Write-Host "  [OK] Gemini retry succeeded" -ForegroundColor Green
    } catch {
        Write-Host "  [SKIP] Gemini still down - Claude solo" -ForegroundColor Yellow
    }
}

Start-Sleep -Seconds 2

# PHASE 2: CLAUDE
Write-Host "[2/3] Claude creating picks..." -ForegroundColor Yellow

$claudePrompt = @"
You are a PROFESSIONAL FOOTBALL PICKS ANALYST creating WINNING picks.
Be confident, selective and precise. Top European leagues always first.

RULES:
1. Straight Wins ONLY between 1.30-1.80 — banker certainties
2. 2 Odds Hunter between 1.80-3.00 — genuine value picks
3. Goals: Over 1.5, Over 2.5, Under 3.5 — 15-20 picks total
4. Draws 4/4 and 7/7 — COMPLETELY DIFFERENT matches in each slip
5. Bet Slip 1 and Bet Slip 2 — mixed markets, NO DRAWS, ZERO overlap
6. ONLY odds 1.30-3.00
7. Reason from ODDS PATTERNS only — never invent form or H2H
8. $thinDayNote

GEMINI INTELLIGENCE:
$geminiAnalysis

VALUE MATCHES ($($filtered.Count) pre-filtered):
$matchText

DRAW CANDIDATES ($($drawFiltered.Count) pre-scored):
$drawText

CREATE THESE SECTIONS:

## STRAIGHT WINS
[10-12 picks - MUST WIN @ 1.30-1.80 only]
Banker accumulator picks. High confidence. Top leagues first.
Format: 1. Team A vs Team B - [Team] Win @ X.XX | WHY: signal in 8 words
Mark top 3 with [MUST WIN]

## 2 ODDS HUNTER
[12-15 picks - Mixed markets @ 1.80-3.00]
Well-forecasted value. DIFFERENT matches from Straight Wins.
Format: 1. Team A vs Team B - Market @ X.XX | WHY: signal in 8 words
Mark top 3 with [VALUE LOCK]

## GOALS - OVERS & UNDERS
[15-20 picks total]
**OVER 1.5 GOALS** (6-7 picks @ 1.30-1.70)
**OVER 2.5 GOALS** (5-6 picks @ 1.70-2.20)
**UNDER 3.5 GOALS** (4-5 picks @ 1.30-1.60)
Format: 1. Team A vs Team B - Over/Under X.X Goals @ X.XX | SIGNAL: reason

## DRAWS 4/4 - MINI BANKER
[EXACTLY 4 draws - HIGH confidence only]
Draw odds 2.80-3.40. Gap under 0.50. Top draw leagues priority.
Format: 1. Team A vs Team B - Draw @ X.XX | GAP: X.XX vs X.XX (diff: Y.YY) | CONF: HIGH
End: COMBINED ODDS: XX.XX

## DRAWS 7/7 - VALUE DRAW
[EXACTLY 7 draws - COMPLETELY DIFFERENT from 4/4 slip]
Mix HIGH and MEDIUM confidence.
Format: 1. Team A vs Team B - Draw @ X.XX | GAP: X.XX vs X.XX (diff: Y.YY) | CONF: HIGH/MEDIUM
End: COMBINED ODDS: XX.XX

## BET SLIP 1 - SAFE BANKER
[EXACTLY 6 picks - NO DRAWS - from Straight Wins + Goals]
Conservative high probability. Target 15-35x.
Format: 1. Team vs Team - Market @ X.XX
End: COMBINED ODDS: XX.XX | CONFIDENCE: High

## BET SLIP 2 - VALUE MIX
[EXACTLY 6 picks - NO DRAWS - from 2 Odds Hunter + Goals]
ZERO overlap with Slip 1. Target 35-80x.
Format: 1. Team vs Team - Market @ X.XX
End: COMBINED ODDS: XX.XX | EV: reason this slip has edge
"@

$claudeBody = @{
    model      = "claude-sonnet-4-5"
    max_tokens = 4096
    system     = "You are a professional football picks analyst. You create winning picks daily. You work with odds 1.30-3.00 only. You never fabricate form or H2H data — all reasoning comes from odds patterns. You are confident, selective and precise. Top European leagues always come first. You are a winner and your subscribers expect winning picks."
    messages   = @(@{ role="user"; content=$claudePrompt })
} | ConvertTo-Json -Depth 10

$maxRetries=3; $retryCount=0; $success=$false

while (-not $success -and $retryCount -lt $maxRetries) {
    try {
        if ($retryCount -gt 0) {
            $w=[Math]::Pow(2,$retryCount)*5
            Write-Host "  Retry $retryCount - waiting ${w}s..." -ForegroundColor Yellow
            Start-Sleep -Seconds $w
        }
        $r = Invoke-RestMethod -Uri "https://api.anthropic.com/v1/messages" -Method Post `
            -Headers @{
                "x-api-key"         = $CLAUDE_KEY
                "anthropic-version" = "2023-06-01"
                "content-type"      = "application/json"
            } `
            -Body ([System.Text.Encoding]::UTF8.GetBytes($claudeBody)) -TimeoutSec 120

        $success = $true
        $result  = Clean-Text $r.content[0].text

        $fullReport = "DUAL-AI VALUE HUNTER`n$todayDisplay`n$dayMode MODE`nValue: $($filtered.Count) | Draws: $($drawFiltered.Count)`n`n=== GEMINI ===`n$geminiAnalysis`n`n=== CLAUDE ===`n$result"
        $fullReport | Out-File "picks-$todayStr.txt" -Encoding UTF8
        Write-Host "  [OK] Claude picks complete" -ForegroundColor Green

        Write-Host ""
        Write-Host "[3/3] Sending to Telegram..." -ForegroundColor Cyan
        $sentCount = 0

        if ($geminiAnalysis -notmatch "unavailable") {
            $gs = $geminiAnalysis.Substring(0,[Math]::Min(3800,$geminiAnalysis.Length))
            if (Send-TG "🧠 <b>GEMINI Intelligence</b>`n━━━━━━━━━━━━━━━━━━━━━`n📅 $todayDisplay`n`n$gs") {
                Write-Host "  [OK] Gemini Intelligence" -ForegroundColor Green
                $sentCount++
            }
            Start-Sleep -Seconds 3
        }

        $parts = $result -split '(?m)^##\s+'
        foreach ($part in $parts) {
            if ($part.Trim().Length -lt 50) { continue }
            $lines   = $part -split "`n"
            $header  = $lines[0].Trim() -replace '\*+',''
            $content = ($lines[1..($lines.Length-1)] -join "`n").Trim()
            if ($content.Length -lt 30) { continue }
            $icon = switch -Regex ($header) {
                "STRAIGHT WINS"     { "⚽" }
                "2 ODDS HUNTER"     { "💎" }
                "GOALS"             { "📊" }
                "DRAWS 4"           { "🤝" }
                "DRAWS 7"           { "🎲" }
                "BET SLIP 1"        { "🏦" }
                "BET SLIP 2"        { "🚀" }
                default             { "📋" }
            }
            if (Send-TG "$icon <b>$header</b>`n━━━━━━━━━━━━━━━━━━━━━`n📅 $todayDisplay`n`n$content") {
                Write-Host "  [OK] $header" -ForegroundColor Green
                $sentCount++
            }
            Start-Sleep -Seconds 2
        }

        Send-TG "🏆 <b>PICKS COMPLETE</b>`n━━━━━━━━━━━━━━━━━━━━━`n📅 $todayDisplay`n`n✅ Value: $($filtered.Count)`n🎲 Draws: $($drawFiltered.Count)`n📨 Sections: $sentCount`n🗓️ Mode: $dayMode`n`n💰 We are winners. Let's go!" | Out-Null

        Write-Host ""
        Write-Host "Sent $sentCount sections" -ForegroundColor Cyan
        Write-Host "DUAL-AI PICKS COMPLETE!" -ForegroundColor Green
        notepad "picks-$todayStr.txt"

    } catch {
        $retryCount++
        if ($_.Exception.Message -match "529") {
            if ($retryCount -lt $maxRetries) { Write-Host "  [WARN] Overloaded, retrying..." -ForegroundColor Yellow }
            else { Write-Host "[ERROR] Failed after $maxRetries attempts" -ForegroundColor Red }
        } else {
            Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
            break
        }
    }
}

Read-Host "Press Enter"
