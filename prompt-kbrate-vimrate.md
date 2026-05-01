# OpenClaw Prompt: kbrate/vim-rate Plugin

**Target:** OpenClaw with DeepSeek Chat  
**Output:** Complete Vim/Neovim plugin for `github.com/kbrate/vim-rate`  
**Plugin Name:** kbrate.vim  

---

## ROLE

You are an expert Vim/Neovim plugin developer. Write production-ready, well-documented, efficient Vimscript code.

---

## PROJECT OVERVIEW

Create a Vim/Neovim plugin called **"kbrate.vim"** for KBrate Solutions.

| Element | Value |
|---------|-------|
| GitHub repository | `kbrate/vim-rate` |
| Plugin entry file | `plugin/kbrate.vim` |
| Help tag | `kbrate-rate` |
| License | MIT |

---

## NAMING CONVENTIONS

| Element | Value |
|---------|-------|
| Primary commands | `:KBRate`, `:KBRateHistory`, `:KBRateStats`, `:KBRateReset`, `:KBRateToggle`, `:KBRateConfig`, `:KBRateExport` |
| Alias commands | `:VimRate`, `:VimRateHistory`, `:VimRateStats` |
| Autoload prefix | `kbrate#` (e.g., `kbrate#score#calculate()`) |
| Global config variables | `g:kbrate_enabled`, `g:kbrate_verbose`, `g:kbrate_history_limit`, `g:kbrate_alert_threshold`, `g:kbrate_data_dir` |
| Data directory | `~/.local/share/kbrate/vim-rate/` |

For aliases, implement as simple command aliases:

```vim
command! VimRate KBRate
command! VimRateHistory KBRateHistory
command! VimRateStats KBRateStats
```

CORE FEATURES
1. Metrics Tracked (silent, non-intrusive, no visible lag)

Track these metrics in the background:

Movement & Navigation:

    j, k, h, l (basic movement)

    w, b, e, ge (word jumps)

    $, ^, 0 (line start/end)

    f, F, t, T, ;, , (character find)

    gg, G (top/bottom)

    *, # (search current word)

    n, N (repeat search)

    C-o, C-i (jump list)

Editing:

    i, a, o, O, I, A (insert modes)

    d, c, y, p, P (delete, change, yank, put)

    x, r, s (character ops)

    u, C-r (undo/redo)

    . (repeat last change)

Advanced:

    Count prefixes (e.g., 4j, 3dd, 2cw)

    Text objects (iw, aw, ip, ap, i(, a(, i{, a{, i[, a[, i", a", i', a', i<, a<)

    Marks (m{a-zA-Z} and '{a} / `{a})

    Search (/, ?)

    Macro recording (q) and playback (@)

Meta:

    Total keystrokes per session

    Mode switches (Normal, Insert, Visual, Command-line)

    Time spent in each mode

    Repeated same-key presses (detect jjjj vs 4j)

2. Scoring Algorithm

Base score: 50

Positive adjustments:
Action	Points
Count prefix usage	+2 per command
Word jumps (w, b, e, ge)	+1 per use
Line end/start ($, ^, 0)	+1 per use
Character find (f, F, t, T)	+2 per use
Search (/, ?)	+3 per search
Mark usage	+5 per unique mark per session
Text objects	+2 per use
Dot command (.)	+1 per use
Jump list (C-o, C-i)	+1 per use

Negative adjustments:
Action	Penalty
Repeated same key without count	-1 per extra press beyond 2
Excessive h/j/k/l chain (>10 consecutive)	-2 per 10
Unnecessary mode switches (Insert→Normal→Insert within 1 second)	-1 per switch
dd on single line (use D or cc instead)	-1 per occurrence
x repeated (>3 in a row)	-1 per 3 xs

Formula:
text

adjustment = (positive_sum - negative_sum) / total_keystrokes * 100
final_score = min(100, max(0, base_score + adjustment))

3. Commands
Command	Alias	Behavior
:KBRate	:VimRate	Show current session score with detailed breakdown
:KBRateHistory	:VimRateHistory	Show last 10 sessions (stored in JSON)
:KBRateStats	:VimRateStats	Show lifetime statistics
:KBRateReset	—	Reset current session metrics
:KBRateToggle	—	Enable/disable tracking (on by default)
:KBRateConfig	—	Open config file in split window
:KBRateExport	—	Export all data to JSON/CSV in current directory
4. Autocommands (with debouncing)
vim

augroup kbrate
    autocmd!
    autocmd VimEnter * call kbrate#core#init()
    autocmd VimLeavePre * call kbrate#core#shutdown()
    autocmd InsertEnter * call kbrate#core#mode_enter('i')
    autocmd InsertLeave * call kbrate#core#mode_leave('i')
    autocmd CursorMoved * call kbrate#core#cursor_moved()
    autocmd CursorMovedI * call kbrate#core#cursor_moved()
    autocmd TextChanged * call kbrate#core#text_changed()
    autocmd TextChangedI * call kbrate#core#text_changed()
augroup END

Debouncing requirements:

    CursorMoved events: record only every 10th movement (use a counter)

    Save operations: batch every 50 keystrokes or every 5 minutes

    Use timer_start() for delayed operations where appropriate

5. Configuration Defaults
vim

let g:kbrate_enabled = 1
let g:kbrate_history_limit = 50
let g:kbrate_alert_threshold = 30
let g:kbrate_verbose = 0           " 0=quiet, 1=notifications, 2=full logging
let g:kbrate_log_level = "info"    " debug, info, warn, error
let g:kbrate_data_dir = expand("~/.local/share/kbrate/vim-rate/")

6. UI Output Format for :KBRate

Display in a new split window (:new or :vertical new) with borders using ASCII characters:
text

╔══════════════════════════════════════════════════════════════╗
║  KBrate Score: 73/100  (Good)                               ║
║  ─────────────────────────────────────────────────────────── ║
║  Session: 2h 14m  |  Keystrokes: 1,247  |  Rate: 9.2/min    ║
║  ─────────────────────────────────────────────────────────── ║
║  🟢 POSITIVE:                          🔴 NEGATIVE:          ║
║    Count prefixes: 47 (+94)              Repeated keys: 14   ║
║    Word jumps: 82 (+82)                  h/j/k/l chains: 6   ║
║    Text objects: 23 (+46)                dd waste: 3         ║
║    Marks: 5 (+25)                        x spamming: 8       ║
║  ─────────────────────────────────────────────────────────── ║
║  💡 TIPS TO IMPROVE:                                        ║
║    • Try '4j' instead of 'jjjj' (saved 3 times)            ║
║    • Learn 'ciw' - changes inner word (saves 2 keystrokes)  ║
║    • Use '/' to search instead of j/k repeatedly            ║
╚══════════════════════════════════════════════════════════════╝

Highlight groups (define in autoload/kbrate/ui.vim):
vim

highlight default link KBRatePositive Identifier
highlight default link KBRateNegative Error
highlight default link KBRateTip Special
highlight default link KBRateScore Number

FILE STRUCTURE

Generate ALL files below with complete, runnable code:
text

vim-rate/                           (repository root)
│
├── plugin/
│   └── kbrate.vim                  # Main entry point
│
├── autoload/
│   └── kbrate/
│       ├── core.vim                # Metrics collection engine
│       ├── score.vim               # Scoring algorithm
│       ├── ui.vim                  # Display formatting
│       ├── storage.vim             # JSON read/write, history management
│       └── config.vim              # Configuration loading/merging
│
├── doc/
│   └── kbrate-rate.txt             # Vim help documentation
│
├── README.md                       # GitHub landing page
└── LICENSE                         # MIT license

CODE REQUIREMENTS PER FILE
plugin/kbrate.vim

    Guard against multiple loads (g:loaded_kbrate)

    Define all commands (primary + aliases)

    Set up augroup

    Source autoload functions

    Include Vim modeline

autoload/kbrate/core.vim

Functions to implement:

    kbrate#core#init() - initialize data structures, load history, start timers

    kbrate#core#shutdown() - save current session data

    kbrate#core#record_keystroke(key) - log keystroke with timestamp

    kbrate#core#mode_enter(mode) - track mode entry time

    kbrate#core#mode_leave(mode) - track mode duration

    kbrate#core#cursor_moved() - track movement (debounced)

    kbrate#core#text_changed() - track edit operations

    kbrate#core#reset() - clear current session data

    kbrate#core#toggle() - enable/disable tracking

Include a counter for debouncing CursorMoved events (record every 10th move).
autoload/kbrate/score.vim

Functions to implement:

    kbrate#score#calculate(session_data) - returns score 0-100

    kbrate#score#positive_breakdown(session_data) - returns dict of positive points

    kbrate#score#negative_breakdown(session_data) - returns dict of negative points

    kbrate#score#get_tips(session_data) - returns list of actionable tips

The scoring algorithm must match the specification above exactly.
autoload/kbrate/ui.vim

Functions to implement:

    kbrate#ui#show_score() - display current session score in split window

    kbrate#ui#show_history() - show last N sessions from history

    kbrate#ui#show_stats() - show lifetime aggregates

    kbrate#ui#format_score(score) - returns formatted string with color

Use :new or :vertical new to create the display window. Apply highlight groups.
autoload/kbrate/storage.vim

Functions to implement:

    kbrate#storage#save_session(session_data) - async save to JSON

    kbrate#storage#load_history() - load history.json

    kbrate#storage#save_history(history) - write history file

    kbrate#storage#update_stats(session_data) - update lifetime stats

    kbrate#storage#export() - export all data to JSON/CSV in current directory

Use writefile() which is atomic in Vim. Do not block on I/O.

Storage format for session_{timestamp}.json:
json

{
  "timestamp": "2026-01-15T14:30:00",
  "duration_seconds": 8040,
  "total_keystrokes": 1247,
  "score": 73,
  "mode_times": {"normal": 4000, "insert": 3500, "visual": 540},
  "positive_points": {"count_prefix": 94, "word_jumps": 82, "text_objects": 46},
  "negative_points": {"repeat_keys": 14, "hjkl_chains": 12},
  "tips": ["Try '4j' instead of 'jjjj'"]
}

autoload/kbrate/config.vim

Functions to implement:

    kbrate#config#load() - merge user config with defaults

    kbrate#config#edit() - open user config file in split window

    kbrate#config#get(key) - get config value

    kbrate#config#set(key, value) - set config value for session

User config file location: ~/.config/kbrate/vim-rate/config.vim (create if not exists)
doc/kbrate-rate.txt

Must include:

    Introduction and what the plugin does

    Full command reference (primary and aliases)

    All configuration options with examples

    Explanation of scoring algorithm

    FAQ (common issues, performance impact, privacy)

    Changelog (v0.1.0 initial release)

Ensure :help kbrate-rate works.
README.md

Include:

    Badges (version, license, Vim 8.0+, Neovim 0.5+)

    One-line description

    Installation instructions for vim-plug, Vundle, packer.nvim, manual

    Quick start: :KBRate

    Configuration examples

    ASCII screenshot of the UI

    Link to :help kbrate-rate

    Contributing guidelines

LICENSE

MIT License with KBrate Solutions and year 2026.
PERFORMANCE REQUIREMENTS

    No visible lag: All tracking must complete in <5ms per keystroke

    Debouncing: CursorMoved events recorded at most every 10 moves

    Batch saving: Write to disk every 50 keystrokes OR every 5 minutes

    Memory: Store only current session in memory; history loaded on demand

    Async I/O: Never block on file writes (Vim's writefile() is acceptable as it's atomic)

ERROR HANDLING REQUIREMENTS

    Wrap all autocommand logic in :silent! so errors don't interrupt editing

    If g:kbrate_verbose >= 2, write errors to g:kbrate_data_dir/error.log

    Never show Vim errors to the user (use :silent! and log)

    If JSON parsing fails, keep in-memory data and retry write on next save

OUTPUT INSTRUCTIONS

Generate the complete, working plugin with all files listed above.

    Use 2-space indentation for Vimscript

    Include Vim modeline in every file (" vim: set ft=vim ts=2 sw=2 :)

    Include file header with description, repo URL, version, license

    Do NOT abbreviate or summarize — produce full runnable code for each file

    The plugin must work immediately after placing in ~/.vim/pack/plugins/start/vim-rate/

Generate now.
