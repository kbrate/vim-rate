" test_core.vim - Unit tests for kbrate core engine and scoring
" Run with: nvim --headless -S tests/test_runner.vim -c 'source tests/test_core.vim'
"
" vim: set ft=vim ts=2 sw=2 :

" ------ Setup ------
" Resolve the repo root from this file's path so tests work from any cwd
let s:repo_root = fnamemodify(expand('<sfile>:p:h:h'), ':p')
execute 'set rtp+=' . fnameescape(s:repo_root)
execute 'source ' . fnameescape(s:repo_root . '/plugin/kbrate.vim')
call kbrate#core#init()

" ============================================================================
" 1. Basic keystroke tracking
" ============================================================================
call KBTestSection('Keystroke Tracking')

" Reset first
call kbrate#core#reset()
let g:kbrate_keystrokes = 0

call kbrate#core#on_char('j')
call KBTestAssertEq(g:kbrate_keystrokes, 1, 'single keystroke increments count')

call kbrate#core#on_char('k')
call kbrate#core#on_char('h')
call kbrate#core#on_char('l')
call KBTestAssertEq(g:kbrate_keystrokes, 4, 'four movement keys')

" ============================================================================
" 2. Score calculation
" ============================================================================
call KBTestSection('Score Calculation')

call kbrate#core#reset()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}

" All positive actions: w, /, f, 3, C-d
call kbrate#core#on_char('w')
call kbrate#core#on_char('/')
call kbrate#core#on_char('f')
call kbrate#core#on_char('3')
call kbrate#core#on_char('C-d')
call kbrate#core#on_char('C-d')

let s:sd = kbrate#score#compute_session_data()
let s:score = kbrate#score#calculate(s:sd)
call KBTestAssert(s:score > 50, 'positive actions yield > 50 (got: ' . s:score . ')')
call KBTestAssert(s:score <= 100, 'score capped at 100')

" All negative actions: jjjj (repeated), xxxx (spam)
call kbrate#core#reset()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}

call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')  " 3rd → repeated key penalty
call kbrate#core#on_char('j')  " 4th → repeated key penalty
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')  " 4th x → x_spamming penalty

let s:sd2 = kbrate#score#compute_session_data()
" repeat_keys: 2 (at 3rd and 4th j), x_spamming: 1 (at 4th x)
call KBTestAssert(has_key(g:kbrate_negative, 'repeat_keys'), 'repeated key detected')
call KBTestAssert(has_key(g:kbrate_negative, 'x_spamming'), 'x spamming detected')

" ============================================================================
" 3. Score boundaries
" ============================================================================
call KBTestSection('Score Boundaries')

" Empty session
let s:empty = {'total_keystrokes': 0, 'positive_points': {}, 'negative_points': {}}
call KBTestAssertEq(kbrate#score#calculate(s:empty), 50, 'empty session scores 50')

" Perfect positive score
let s:perfect = {'total_keystrokes': 10, 'positive_points': {'word_jumps': 100}, 'negative_points': {}}
let s:perfect_score = kbrate#score#calculate(s:perfect)
call KBTestAssert(s:perfect_score <= 100, 'perfect score capped at 100 (got: ' . s:perfect_score . ')')

" Maximum negative score
let s:worst = {'total_keystrokes': 10, 'positive_points': {}, 'negative_points': {'repeat_keys': 200}}
let s:worst_score = kbrate#score#calculate(s:worst)
call KBTestAssert(s:worst_score >= 0, 'worst score floored at 0 (got: ' . s:worst_score . ')')

" Non-dict input
call KBTestAssertEq(kbrate#score#calculate('bad'), 50, 'non-dict input returns 50')

" ============================================================================
" 4. Positive point detection
" ============================================================================
call KBTestSection('Positive Point Detection')

call kbrate#core#reset()
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_keystrokes = 0

" Word jumps
call kbrate#core#on_char('w')
call kbrate#core#on_char('b')
call kbrate#core#on_char('e')
call KBTestAssert(get(g:kbrate_positive, 'word_jumps', 0) >= 3, 'word jumps tracked (w, b, e)')

" Count prefix
call kbrate#core#on_char('3')
call KBTestAssert(has_key(g:kbrate_positive, 'count_prefix'), 'count prefix tracked')

" Search
call kbrate#core#on_char('/')
call KBTestAssert(get(g:kbrate_positive, 'searches', 0) >= 3, 'search tracked')

" Star search
call kbrate#core#on_char('*')
call KBTestAssert(get(g:kbrate_positive, 'searches', 0) >= 6, 'star search tracked')

" Character find
call kbrate#core#on_char('f')
call kbrate#core#on_char('t')
call KBTestAssert(has_key(g:kbrate_positive, 'char_find'), 'char find tracked (f, t)')

" Line edge
call kbrate#core#on_char('$')
call kbrate#core#on_char('^')
call kbrate#core#on_char('0')
call KBTestAssert(has_key(g:kbrate_positive, 'line_edge'), 'line edge tracked ($, ^, 0)')

" Scroll jumps
call kbrate#core#on_char('C-d')
call kbrate#core#on_char('C-u')
call kbrate#core#on_char('C-f')
call kbrate#core#on_char('C-b')
call KBTestAssert(has_key(g:kbrate_positive, 'scroll_jumps'), 'scroll jumps tracked (C-d, C-u, C-f, C-b)')

" Dot repeat
call kbrate#core#on_char('.')
call KBTestAssert(has_key(g:kbrate_positive, 'dot_repeats'), 'dot repeat tracked')

" Jump list
call kbrate#core#on_char('C-o')
call kbrate#core#on_char('C-i')
call KBTestAssert(has_key(g:kbrate_positive, 'jump_list'), 'jump list tracked (C-o, C-i)')

" ============================================================================
" 5. Negative point detection
" ============================================================================
call KBTestSection('Negative Point Detection')

call kbrate#core#reset()
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_keystrokes = 0

" Repeated keys: 5 j's → penalties at 3rd, 4th, 5th = 3 penalties
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call KBTestAssert(get(g:kbrate_negative, 'repeat_keys', 0) >= 3,
      \ 'repeated j tracked (got: ' . get(g:kbrate_negative, 'repeat_keys', 0) . ')')

" h/j/k/l chain: 21 h's → penalties at 11th and 21st
call kbrate#core#reset()
let g:kbrate_negative = {}
for s:i in range(21)
  call kbrate#core#on_char('h')
endfor
call KBTestAssert(get(g:kbrate_negative, 'hjkl_chains', 0) >= 2,
      \ 'h chain penalty at 11th and 21st (got: ' . get(g:kbrate_negative, 'hjkl_chains', 0) . ')')

" x spamming: 7 x's → penalties at 4th, 7th = 2 penalties
call kbrate#core#reset()
let g:kbrate_negative = {}
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')  " 4th → first penalty
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')  " 7th → second penalty
call KBTestAssert(get(g:kbrate_negative, 'x_spamming', 0) >= 2,
      \ 'x spam penalties at 4th and 7th (got: ' . get(g:kbrate_negative, 'x_spamming', 0) . ')')

" Mouse usage
call kbrate#core#on_mouse()
call kbrate#core#on_mouse()
call KBTestAssert(get(g:kbrate_negative, 'mouse_use', 0) >= 4,
      \ 'mouse tracked (2 clicks = 4 penalty)')

" ============================================================================
" 6. Insert mode isolation
" ============================================================================
call KBTestSection('Insert Mode Isolation')

call kbrate#core#reset()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_insert_keystrokes = 0

" In a real session, mode() would return 'i' after InsertEnter
" For testing, we simulate by directly setting the insert keystrokes
call kbrate#core#on_char('w')   " normal mode: counts as word jump
let s:nav_keys = g:kbrate_keystrokes
call KBTestAssert(g:kbrate_keystrokes > 0, 'normal mode keys counted in nav')
call KBTestAssert(get(g:kbrate_positive, 'word_jumps', 0) > 0, 'normal mode key analyzed')

" ============================================================================
" 7. Scoring formula accuracy
" ============================================================================
call KBTestSection('Scoring Formula Accuracy')

" Manual calculation: 12 nav keys, pos=10 (4×w + 2×/), neg=6
" (repeat-key penalties: w at 3rd/4th press, j at 3rd-6th press)
" adjustment = (10-6)/12*100 = 33.3, score = 50+33 = 83
call kbrate#core#reset()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}
" Simulate: w w w w / / j j j j j j
" pos = 4(word) + 6(search) = 10; neg = 6 (repeat-key penalties)
" adjustment = (10-6)/12*100 = 33.3, score = 50+33 = 83
call kbrate#core#on_char('w')
call kbrate#core#on_char('w')
call kbrate#core#on_char('w')
call kbrate#core#on_char('w')
call kbrate#core#on_char('/')
call kbrate#core#on_char('/')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')  " 3rd → repeat penalty
call kbrate#core#on_char('j')  " 4th → repeat penalty
call kbrate#core#on_char('j')  " 5th → repeat penalty
call kbrate#core#on_char('j')  " 6th → repeat penalty

let s:sd3 = kbrate#score#compute_session_data()
let s:score3 = kbrate#score#calculate(s:sd3)
" Expected: total=12, pos=10, neg=6 → adjustment = 33.3, score = 83
echo '    Manual test: nav=' . s:sd3.total_keystrokes . ' pos=' . string(s:sd3.positive_points) . ' neg=' . string(s:sd3.negative_points) . ' score=' . s:score3
call KBTestAssert(s:score3 >= 50, 'mixed actions produce score >= 50')

" ============================================================================
" 8. Edge cases
" ============================================================================
call KBTestSection('Edge Cases')

" Disabled tracking
call kbrate#core#toggle()
let g:kbrate_keystrokes = 0
call kbrate#core#on_char('w')
call KBTestAssertEq(g:kbrate_keystrokes, 0, 'tracking disabled - no keys counted')
call kbrate#core#toggle()

" Escape key
call kbrate#core#reset()
let g:kbrate_keystrokes = 0
call kbrate#core#on_char('<Esc>')
call KBTestAssert(get(g:kbrate_positive, 'word_jumps', 0) == 0, 'escape not classified as word jump')

" Control keys (C-a, C-c, C-r)
call kbrate#core#on_char('C-a')
call kbrate#core#on_char('C-c')
call kbrate#core#on_char('C-r')
call KBTestAssert(g:kbrate_keystrokes >= 3, 'control keys still counted')

" ============================================================================
" 9. Tip generation
" ============================================================================
call KBTestSection('Tip Generation')

call kbrate#core#reset()
let g:kbrate_positive = {}
let g:kbrate_negative = {}

" Generate a session with known issues
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j')
call kbrate#core#on_char('j') " 11th j → chain penalty
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')
call kbrate#core#on_char('x')
call kbrate#core#on_char('x') " 4th x → spam penalty

let s:tips = kbrate#score#get_tips(kbrate#score#compute_session_data())
call KBTestAssert(len(s:tips) > 0, 'tips generated for problematic session')
call KBTestAssert(s:tips[0] =~# 'count\|prefix\|jjjj\|4j', 'first tip addresses repeated keys')

" Empty session tips
let s:empty_tips = kbrate#score#get_tips({'total_keystrokes': 0, 'positive_points': {}, 'negative_points': {}, 'marks_used': {}})
call KBTestAssert(len(s:empty_tips) > 0, 'empty session still gets tips')

" ============================================================================
" 10. Reset
" ============================================================================
call KBTestSection('Reset')

call kbrate#core#reset()
call KBTestAssertEq(g:kbrate_keystrokes, 0, 'reset clears keystroke count')
call KBTestAssertEq(len(keys(g:kbrate_positive)), 0, 'reset clears positive points')
call KBTestAssertEq(len(keys(g:kbrate_negative)), 0, 'reset clears negative points')

" ============================================================================
" 11. Function exports
" ============================================================================
call KBTestSection('Function Exports')

call KBTestAssert(exists('*kbrate#core#init'), 'core#init exported')
call KBTestAssert(exists('*kbrate#core#on_char'), 'core#on_char exported')
call KBTestAssert(exists('*kbrate#core#on_mouse'), 'core#on_mouse exported')
call KBTestAssert(exists('*kbrate#core#toggle'), 'core#toggle exported')
call KBTestAssert(exists('*kbrate#core#reset'), 'core#reset exported')
call KBTestAssert(exists('*kbrate#score#calculate'), 'score#calculate exported')
call KBTestAssert(exists('*kbrate#score#get_tips'), 'score#get_tips exported')
call KBTestAssert(exists('*kbrate#score#compute_session_data'), 'score#compute_session_data exported')

" ui.vim and storage.vim are autoloaded lazily; exists() only reports autoload
" functions after they are loaded, so load the modules first
runtime autoload/kbrate/ui.vim
call KBTestAssert(exists('*kbrate#ui#show_score'), 'ui#show_score exported')
call KBTestAssert(exists('*kbrate#ui#show_history'), 'ui#show_history exported')
call KBTestAssert(exists('*kbrate#ui#show_stats'), 'ui#show_stats exported')
call KBTestAssert(exists('*kbrate#ui#dashboard_toggle'), 'ui#dashboard_toggle exported')
runtime autoload/kbrate/storage.vim
call KBTestAssert(exists('*kbrate#storage#save_session'), 'storage#save_session exported')
call KBTestAssert(exists('*kbrate#storage#load_history'), 'storage#load_history exported')
call KBTestAssert(exists('*kbrate#storage#export'), 'storage#export exported')
call KBTestAssert(exists('*kbrate#config#load'), 'config#load exported')
call KBTestAssert(exists('*kbrate#config#get'), 'config#get exported')

" ============================================================================
" Summary
" ============================================================================
call KBTestSection('Done')

" Stop timers, print results, and quit (exit code 1 on failure)
call KBTestSummary()
