# AK47 SportyClaw — Dual AI Football Intelligence Bot

> Automated sports betting intelligence platform powered by **Claude + Gemini**
> Daily picks delivered to Telegram subscribers — fully automated, zero human intervention

---

## What It Does

Scans **100-300 football matches daily**, filters genuine value opportunities using a proprietary scoring algorithm, runs dual-AI analysis, and delivers **8 structured pick sections** to Telegram automatically every morning at 7AM.

Also includes a separate **NBA basketball analysis** pipeline using OpenAI + Gemini + Claude consensus voting.

---

## Architecture — Multi-Agent Pipeline

```
today-matches.txt
       │
       ▼
┌─────────────────────┐
│   ValueScorer.ps1   │  ← Proprietary scoring engine
│   (PowerShell 7)    │    Filters 300 → 50-80 value matches
│                     │    Separate draw candidate scoring
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│   Gemini 2.5 Flash  │  ← Statistical pattern analysis
│   (Agent 1)         │    Mispriced odds detection
│                     │    Draw radar, goals intel
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│  Claude Sonnet      │  ← Picks generation
│  (Agent 2)          │    8 structured output sections
│                     │    Odds pattern reasoning only
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│  Telegram Bot API   │  ← Auto-delivery
│  (Delivery Agent)   │    Retry logic, chunking
│                     │    Emoji headers + formatting
└─────────────────────┘
```

---

## Output Sections (Daily)

| Section | Description |
|---------|-------------|
| 🧠 Gemini Intelligence | Statistical analysis and draw radar |
| ⚽ Straight Wins | 8-12 banker picks @ 1.30-1.80 |
| 💎 2 Odds Hunter | 12-15 value picks @ 1.80-3.00 |
| 📊 Goals | 15-20 picks: Over 1.5 / Over 2.5 / Under 3.5 |
| 🤝 Draws 4/4 | 4-pick HIGH confidence draw slip |
| 🎲 Draws 7/7 | 7-pick value draw slip (different matches) |
| 🏦 Bet Slip 1 | 6-leg safe banker (no draws) — target 15-35x |
| 🚀 Bet Slip 2 | 6-leg value mix (no draws) — target 35-80x |

---

## ValueScorer Algorithm

The proprietary `ValueScorer.ps1` engine scores every match on:

- **League tier** (10-point scale — Premier League/Bundesliga/Serie A = 10, unknown leagues = 1)
- **Odds position** (1.70-2.10 peak value zone scores highest)
- **Balance indicator** (home/away odds gap — closer = more competitive)
- **Draw scoring** (separate engine: draw odds 2.80-3.40 sweet spot + league draw rate)
- **Exclusion filters** (youth, women, reserve, friendly, obscure regional leagues)

**Weekend mode:** Auto-detects Fri/Sat/Sun → scales to 80 match capacity
**Weekday mode:** Mon-Thu → 50 match capacity
**Thin day detection:** Under 20 matches → conservative mode activates

---

## Tech Stack

| Component | Technology |
|-----------|------------|
| Core automation | PowerShell 7 |
| Scoring engine | PowerShell 7 (custom algorithm) |
| AI Agent 1 | Google Gemini 2.5 Flash |
| AI Agent 2 | Anthropic Claude Sonnet |
| Delivery | Telegram Bot API |
| Scheduling | Windows Task Scheduler |
| Basketball | Python 3 (OpenAI + Gemini + Claude) |

---

## Production Features

- ✅ **Auto-retry** on Gemini 429 rate limits (fallback to gemini-2.0-flash)
- ✅ **Exponential backoff** on Claude 529 overload
- ✅ **Message chunking** for Telegram 4096 character limit
- ✅ **409 conflict resolution** for multi-bot instance management
- ✅ **Weekend/weekday auto-detection** for capacity scaling
- ✅ **Thin day protocol** — reduces picks when match pool is small
- ✅ **Draw candidate file** — separate scoring pass for draw slips
- ✅ **Daily picks saved** as timestamped txt files

---

## Basketball Module

Separate Python pipeline analysing NBA games using **3-AI consensus voting**:

- OpenAI + Gemini + Claude each independently analyse every game
- Only picks where **2/3 or 3/3 AIs agree** are surfaced
- Covers: Moneyline, H1 Over/Under, Q1 Over/Under
- Outputs: Lock Slip, Value Slip, Lottery Slip

---

## File Structure

```
football-platform/
├── football-bot.ps1      # Main orchestration script
├── ValueScorer.ps1       # Proprietary match scoring engine
├── today-matches.txt     # Daily match input (1X2 odds format)
├── value-matches.txt     # Filtered output from ValueScorer
├── draw-matches.txt      # Draw candidates from ValueScorer
├── picks-YYYY-MM-DD.txt  # Daily picks archive
├── gemini-analysis-*.txt # Gemini analysis archive
├── telegram-config.txt   # Bot token + chat ID
├── claude-api-key.txt    # Anthropic API key
└── gemini-api-key.txt    # Google AI API key
```

---

## Match Input Format

```
HH:MM | League Name — Team A - Team B | 1: X.XX | X: X.XX | 2: X.XX
```

Example:
```
15:00 | England Premier League — Liverpool - Crystal Palace | 1: 1.58 | X: 4.70 | 2: 5.70
19:45 | England Championship — West Brom - Watford | 1: 1.84 | X: 3.73 | 2: 4.60
```

---

## Subscription Tiers

| Tier | Price | Access |
|------|-------|--------|
| Free Trial | Free | Limited picks |
| Basic | ₦5,000 / £5 weekly | Full daily picks |
| Pro | ₦18,000 / £20 monthly | Full picks + NBA |

---

## Results

- Daily automated delivery to Telegram channel
- Dual AI analysis on 50-80 filtered matches per day
- 3-slip draw system (4/4 banker + 7/7 value + 10/10 longshot)
- NBA consensus picks with 77%+ estimated win rate on lock slips
- Production uptime: daily since February 2026

---

## Built By

**Ak** — Independent developer, UK
Telegram: @Ak2young

---

*All picks generated from odds pattern analysis only. No fabricated form data or H2H statistics.*
