<p align="center">
  <img src="https://img.shields.io/badge/version-0.1.0-blue.svg" alt="Version">
  <img src="https://img.shields.io/badge/license-MIT-green.svg" alt="License">
  <img src="https://img.shields.io/badge/vim-8.2%2B-brightgreen.svg" alt="Vim 8.2+">
  <img src="https://img.shields.io/badge/neovim-0.10%2B-brightgreen.svg" alt="Neovim 0.10+">
</p>

<h1 align="center">⌨️ kbrate.vim</h1>
<p align="center"><em>A Vim/Neovim proficiency tracker that scores your editing efficiency and helps you level up.</em><br>
  <strong>Works with Vim 8.2+ and Neovim 0.10+</strong></p>

---

kbrate.vim silently monitors your keystrokes in the background, scores your Vim proficiency from 0–100, and delivers actionable tips to help you break bad habits and adopt efficient patterns. Think of it as a fitness tracker for your Vim skills.

## ✨ Features

- **Real-time scoring** — See your Vim rate on a 0–100 scale
- **Silent background tracking** — Zero perceptible lag, debounced and batched
- **Positive reinforcement** — Rewards efficient patterns (text objects, jumps, marks, etc.)
- **Negative feedback** — Penalizes inefficient habits (repeated keys, mouse usage, h/j/k/l chains)
- **Persistent dashboard** — Floating score window that auto-refreshes (`:KBRateDashboard`)
- **Session history** — Review past sessions with scores and metrics
- **Lifetime stats** — Track your improvement over time
- **Export** — Dump all data to JSON/CSV
- **Fully configurable** — Toggle tracking, set thresholds, customize data directory

## 🚀 Quick Start

```vim
" Install, then:
:KBRate
```

Open a file, do some editing, then run `:KBRate` to see your score.

For a live scoreboard that stays on screen:

```vim
:KBRateDashboard
```

## 📦 Installation

### lazy.nvim

```lua
{
  dir = "/path/to/vim-rate",
  name = "kbrate",
  cmd = {
    "KBRate", "KBRateHistory", "KBRateStats",
    "KBRateReset", "KBRateToggle", "KBRateConfig", "KBRateExport",
    "KBRateDashboard",
    "VimRate", "VimRateHistory", "VimRateStats",
  },
}
```

### vim-plug

```vim
Plug 'kbrate/vim-rate'
```

### packer.nvim

```lua
use 'kbrate/vim-rate'
```

### Manual

```bash
# Neovim
git clone https://github.com/kbrate/vim-rate.git ~/.local/share/nvim/site/pack/plugins/start/vim-rate

# Vim
git clone https://github.com/kbrate/vim-rate.git ~/.vim/pack/plugins/start/vim-rate
```

## 📋 Commands

| Command | Alias | Description |
|---------|-------|-------------|
| `:KBRate` | `:VimRate` | Show detailed score breakdown in a split window |
| `:KBRateDashboard` | — | Toggle persistent floating score window (auto-refresh) |
| `:KBRateHistory` | `:VimRateHistory` | Browse recent session history |
| `:KBRateStats` | `:VimRateStats` | View lifetime aggregate statistics |
| `:KBRateReset` | — | Reset current session metrics |
| `:KBRateToggle` | — | Enable or disable tracking on-the-fly |
| `:KBRateConfig` | — | Open user config file for editing |
| `:KBRateExport` | — | Export all data to JSON + CSV in current directory |

## 📊 Score Display

The `:KBRate` command opens a split window with a detailed breakdown:

```
╔══════════════════════════════════════════════════════════════════════════╗
║  KBrate Score: 71/100  (Good)                                          ║
║  ────────────────────────────────────────────────────────────────────── ║
║  Session: 8m 45s  |  Nav: 252  |  Insert: 186  |  Rate: 28/min         ║
║  ────────────────────────────────────────────────────────────────────── ║
║  🟢 POSITIVE:                         🔴 NEGATIVE:                     ║
║    Word jumps: +24                      Repeated keys: 10               ║
║    Count prefixes: +36                  h/j/k/l chains: 4               ║
║    Char find (f/t): +18                 Mouse actions: 6                ║
║  ────────────────────────────────────────────────────────────────────── ║
║  💡 TIPS TO IMPROVE:                                                    ║
║    • Try '4j' instead of 'jjjj' (saved 10 times)                       ║
║    • Learn 'ciw' - changes inner word (saves keystrokes)               ║
║  ────────────────────────────────────────────────────────────────────── ║
║  📊 POINT SCHEME                                                        ║
║    🟢 Positive:                         🔴 Negative:                   ║
║    Count prefixes     +2                Repeated key    -1/extra        ║
║    Word jumps (w/b/e) +1                h/j/k/l chain   -2/10          ║
║    Line edges ($/^/0) +1                Mode switches   -1              ║
║    Char find (f/t)    +2                x spamming      -1/3           ║
║    Scroll (C-d/u/f/b) +2                Mouse usage     -2             ║
║    Search (/?/*/#)    +3                                                ║
║    Dot repeat (.)     +1                                                ║
╚══════════════════════════════════════════════════════════════════════════╝
```

## 🧮 Scoring Algorithm

Every session starts at **base score 50**. Your score adjusts based on your actions:

### Positive adjustments

| Action | Points | Why it's good |
|--------|--------|---------------|
| Count prefix (`3` before `j`) | +2 | Using counts avoids repeated keys |
| Word jump (`w`, `b`, `e`) | +1 | Faster than `h`/`l` |
| Line edge (`$`, `^`, `0`) | +1 | Precision navigation |
| Character find (`f`, `F`, `t`, `T`) | +2 | Targeted movement |
| Search (`/`, `?`, `*`, `#`) | +3 | Most efficient navigation |
| Scroll jump (`C-d`, `C-u`, `C-f`, `C-b`) | +2 | Page-aware scrolling |
| Dot repeat (`.`) | +1 | Reuses the last change |
| Jump list (`C-o`, `C-i`) | +1 | Quick context switching |
| Marks (`m{a-z}`) | +5/unique | Bookmark-based navigation |
| Text objects (`iw`, `ap`, `i(`, etc.) | +2 | Structured editing |

### Negative adjustments

| Action | Penalty | Why it's bad |
|--------|---------|--------------|
| Repeated same key (>2) | –1/extra press | Should use counts instead |
| h/j/k/l chain (>10 consecutive) | –2/10 | Use `w`, `b`, `/` or `f` |
| Rapid mode switches (insert→normal→insert <1s) | –1/switch | Stay in the right mode |
| `x` spamming (>3 in a row) | –1/3 xs | Use `r`, `s`, or operators |
| Mouse usage | –2/action | Vim is keyboard-native |

### Formula

```
adjustment = (positive_sum − negative_sum) / navigation_keys × 100
final_score = clamp(50 + adjustment, 0, 100)
```

Insert mode keystrokes are tracked separately and do **not** affect your score — only navigation and command actions count.

## ⚙️ Configuration

Set these in your `vimrc` or in `~/.config/kbrate/vim-rate/config.vim`:

```vim
let g:kbrate_enabled = 1           " Enable on startup (default: 1)
let g:kbrate_verbose = 0           " 0=quiet, 1=notifications, 2=full logging
let g:kbrate_history_limit = 50    " Sessions retained in history
let g:kbrate_alert_threshold = 30  " Score threshold for tip visibility
let g:kbrate_log_level = "info"    " debug | info | warn | error
let g:kbrate_data_dir = expand("~/.local/share/kbrate/vim-rate/")
```

## 🔧 How It Works

kbrate.vim uses the best available key-capture method for your editor:

| Editor | Engine | Method |
|--------|--------|--------|
| **Neovim 0.10+** | ✅ `vim.on_key()` | Native Lua callback fires on every keystroke |
| **Vim 8.2+** | ✅ `InputCharPre` | Autocommand hooks into every character input |
| **Older Vim** | ✅ `getchar()` poll | Background timer polls for pending keys (less precise) |

The chosen method is detected automatically — zero configuration needed.

Key events are classified into positive (efficient) and negative (inefficient) categories, scored, and displayed on demand.

### Editor-specific limitations

| Feature | Neovim | Vim |
|---------|--------|-----|
| Keystroke tracking | ✅ Full precision | ✅ Full precision (`InputCharPre`) or ⚠️ Basic (`getchar` poll) |
| Score display (`:KBRate`) | ✅ | ✅ |
| History & stats | ✅ | ✅ |
| Export | ✅ | ✅ |
| Configuration | ✅ | ✅ |
| Floating dashboard (`:KBRateDashboard`) | ✅ | ❌ Requires Neovim float API |
| Tips & point scheme | ✅ | ✅ |

### Design principles

- **Tracking is asynchronous** — keystrokes are processed via `vim.schedule` / deferred to never block input
- **Saves are batched** — written to disk every 50 keystrokes or 5 minutes
- **Insert mode is isolated** — typing text counts separately and doesn't affect your navigation score
- **Mouse is detected** — click and scroll mappings track when you reach for the mouse

## 🗺️ File Structure

```
vim-rate/
├── plugin/
│   └── kbrate.vim          # Entry point: commands, autocommands, Lua hook
├── autoload/kbrate/
│   ├── core.vim            # Keystroke tracking engine
│   ├── score.vim           # Scoring algorithm, tips generation
│   ├── ui.vim              # Display formatting, dashboard
│   ├── storage.vim         # JSON persistence, history, export
│   └── config.vim          # Configuration loading
├── doc/
│   └── kbrate-rate.txt     # Vim help documentation
├── README.md
└── LICENSE
```

## 📖 Documentation

Full documentation is available via `:help kbrate-rate` once installed.

## 🤝 Contributing

Contributions are welcome! Please open an issue or pull request on [GitHub](https://github.com/kbrate/vim-rate).

1. Fork the repo
2. Create a feature branch (`git checkout -b feature/my-feature`)
3. Commit your changes
4. Push and open a PR


## 🤖 Disclaimer

This project was **vibe-coded** using [OpenClaw](https://github.com/openclaw/openclaw) and **DeepSeek Chat** — an AI-assisted development process where the user described what they wanted in natural language and the agent wrote all the code. Every file was generated through conversation, not typed by hand.

It works, it's tested (see `tests/`), and it's yours to use. But if something smells funny, that's the vibe. 🦄

## 📄 License

MIT &copy; 2026 KBrate Solutions — see [LICENSE](LICENSE).
