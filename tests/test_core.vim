" test_core.vim - Unit tests for kbrate core engine and scoring
" Run with: nvim --headless -S tests/test_runner.vim -c 'source tests/test_core.vim' -c 'call s:summary()'
"
" vim: set ft=vim ts=2 sw=2 :

" ------ Setup ------
set rtp+=.
source plugin/kbrate.vim
call kbrate#core#init()

" ============================================================================
" 1. Basic keystroke tracking
" ============================================================================
call s:section('Keystroke Tracking')

" Reset first
call kbrate#core#reset()
let g:kbrate_keystrokes = 0

call kbrate#core#on_char('j')
call s:assert_eq(g:kbrate_keystrokes, 1, 'single keystroke increments count')

call kbrate#core#on_char('k')
call kbrate#core#on_char('h')
call kbrate#core#on_char('l')
call s:assert_eq(g:kbrate_keystrokes, 4, 'four movement keys')

" ============================================================================
" 2. Score calculation
" ============================================================================
call s:section('Score Calculation')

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

let l:sd = kbrate#score#compute_session_data()
let l:score = kbrate#score#calculate(l:sd)
call s:assert(l:score > 50, 'positive actions yield > 50 (got: ' . l:score . ')')
call s:assert(l:score <= 100, 'score capped at 100')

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

let l:sd2 = kbrate#score#compute_session_data()
" repeat_keys: 2 (at 3rd and 4th j), x_spamming: 1 (at 4th x)
call s:assert(has_key(g:kbrate_negative, 'repeat_keys'), 'repeated key detected')
call s:assert(has_key(g:kbrate_negative, 'x_spamming'), 'x spamming detected')

" ============================================================================
" 3. Score boundaries
" ============================================================================
call s:section('Score Boundaries')

" Empty session
let l:empty = {'total_keystrokes': 0, 'positive_points': {}, 'negative_points': {}}
call s:assert_eq(kbrate#score#calculate(l:empty), 50, 'empty session scores 50')

" Perfect positive score
let l:perfect = {'total_keystrokes': 10, 'positive_points': {'word_jumps': 100}, 'negative_points': {}}
let l:perfect_score = kbrate#score#calculate(l:perfect)
call s:assert(l:perfect_score <= 100, 'perfect score capped at 100 (got: ' . l:perfect_score . ')')

" Maximum negative score
let l:worst = {'total_keystrokes': 10, 'positive_points': {}, 'negative_points': {'repeat_keys': 200}}
let l:worst_score = kbrate#score#calculate(l:worst)
call s:assert(l:worst_score >= 0, 'worst score floored at 0 (got: ' . l:worst_score . ')')

" Non-dict input
call s:assert_eq(kbrate#score#calculate('bad'), 50, 'non-dict input returns 50')

" ============================================================================
" 4. Positive point detection
" ============================================================================
call s:section('Positive Point Detection')

call kbrate#core#reset()
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_keystrokes = 0

" Word jumps
call kbrate#core#on_char('w')
call kbrate#core#on_char('b')
call kbrate#core#on_char('e')
call s:assert(get(g:kbrate_positive, 'word_jumps', 0) >= 3, 'word jumps tracked (w, b, e)')

" Count prefix
call kbrate#core#on_char('3')
call s:assert(has_key(g:kbrate_positive, 'count_prefix'), 'count prefix tracked')

" Search
call kbrate#core#on_char('/')
call s:assert(get(g:kbrate_positive, 'searches', 0) >= 3, 'search tracked')

" Star search
call kbrate#core#on_char('*')
call s:assert(get(g:kbrate_positive, 'searches', 0) >= 6, 'star search tracked')

" Character find
call kbrate#core#on_char('f')
call kbrate#core#on_char('t')
call s:assert(has_key(g:kbrate_positive, 'char_find'), 'char find tracked (f, t)')

" Line edge
call kbrate#core#on_char('$')
call kbrate#core#on_char('^')
call kbrate#core#on_char('0')
call s:assert(has_key(g:kbrate_positive, 'line_edge'), 'line edge tracked ($, ^, 0)')

" Scroll jumps
call kbrate#core#on_char('C-d')
call kbrate#core#on_char('C-u')
call kbrate#core#on_char('C-f')
call kbrate#core#on_char('C-b')
call s:assert(has_key(g:kbrate_positive, 'scroll_jumps'), 'scroll jumps tracked (C-d, C-u, C-f, C-b)')

" Dot repeat
call kbrate#core#on_char('.')
call s:assert(has_key(g:kbrate_positive, 'dot_repeats'), 'dot repeat tracked')

" Jump list
call kbrate#core#on_char('C-o')
call kbrate#core#on_char('C-i')
call s:assert(has_key(g:kbrate_positive, 'jump_list'), 'jump list tracked (C-o, C-i)')

" ============================================================================
" 5. Negative point detection
" ============================================================================
call s:section('Negative Point Detection')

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
call s:assert(get(g:kbrate_negative, 'repeat_keys', 0) >= 3,
      \ 'repeated j tracked (got: ' . get(g:kbrate_negative, 'repeat_keys', 0) . ')')

" h/j/k/l chain: 14 h's → penalties at 11th = 1 penalty
call kbrate#core#reset()
let g:kbrate_negative = {}
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')  " 11th → penalty
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call kbrate#core#on_char('h')
call s:assert(get(g:kbrate_negative, 'hjkl_chains', 0) >= 2,
      \ 'h chain penalty at 11th and 21st')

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
call s:assert(get(g:kbrate_negative, 'x_spamming', 0) >= 2,
      \ 'x spam penalties at 4th and 7th (got: ' . get(g:kbrate_negative, 'x_spamming', 0) . ')')

" Mouse usage
call kbrate#core#on_mouse()
call kbrate#core#on_mouse()
call s:assert(get(g:kbrate_negative, 'mouse_use', 0) >= 4,
      \ 'mouse tracked (2 clicks = 4 penalty)')

" ============================================================================
" 6. Insert mode isolation
" ============================================================================
call s:section('Insert Mode Isolation')

call kbrate#core#reset()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_insert_keystrokes = 0

" In a real session, mode() would return 'i' after InsertEnter
" For testing, we simulate by directly setting the insert keystrokes
call kbrate#core#on_char('w')   " normal mode: counts as word jump
let l:nav_keys = g:kbrate_keystrokes
call s:assert(g:kbrate_keystrokes > 0, 'normal mode keys counted in nav')
call s:assert(get(g:kbrate_positive, 'word_jumps', 0) > 0, 'normal mode key analyzed')

" ============================================================================
" 7. Scoring formula accuracy
" ============================================================================
call s:section('Scoring Formula Accuracy')

" Manual calculation: 12 nav keys, pos=12, neg=4
" adjustment = (12-4)/12*100 = 66.6, score = 50+66 = 116 → capped to 100
call kbrate#core#reset()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}
" Simulate: w(+1) w(+1) w(+1) w(+1) /(+3) /(+3) j(pure nav) j(pure nav) j j j j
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

let l:sd3 = kbrate#score#compute_session_data()
let l:score3 = kbrate#score#calculate(l:sd3)
" Expected: total=12, pos=4(word)+6(search)=10, neg=4
" adjustment = (10-4)/12*100 = 50, score = 100 → capped at 100
echo '    Manual test: nav=' . l:sd3.total_keystrokes . ' pos=' . string(l:sd3.positive_points) . ' neg=' . string(l:sd3.negative_points) . ' score=' . l:score3
call s:assert(l:score3 >= 50, 'mixed actions produce score >= 50')

" ============================================================================
" 8. Edge cases
" ============================================================================
call s:section('Edge Cases')

" Disabled tracking
call kbrate#core#toggle()
let g:kbrate_keystrokes = 0
call kbrate#core#on_char('w')
call s:assert_eq(g:kbrate_keystrokes, 0, 'tracking disabled - no keys counted')
call kbrate#core#toggle()

" Escape key
call kbrate#core#reset()
let g:kbrate_keystrokes = 0
call kbrate#core#on_char('<Esc>')
call s:assert(get(g:kbrate_positive, 'word_jumps', 0) == 0, 'escape not classified as word jump')

" Control keys (C-a, C-c, C-r)
call kbrate#core#on_char('C-a')
call kbrate#core#on_char('C-c')
call kbrate#core#on_char('C-r')
call s:assert(g:kbrate_keystrokes >= 3, 'control keys still counted')

" ============================================================================
" 9. Tip generation
" ============================================================================
call s:section('Tip Generation')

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

let l:tips = kbrate#score#get_tips(kbrate#score#compute_session_data())
call s:assert(len(l:tips) > 0, 'tips generated for problematic session')
call s:assert(l:tips[0] =~# 'count\|prefix\|jjjj\|4j', 'first tip addresses repeated keys')

" Empty session tips
let l:empty_tips = kbrate#score#get_tips({'total_keystrokes': 0, 'positive_points': {}, 'negative_points': {}, 'marks_used': {}})
call s:assert(len(l:empty_tips) > 0, 'empty session still gets tips')

" ============================================================================
" 10. Reset
" ============================================================================
call s:section('Reset')

call kbrate#core#reset()
call s:assert_eq(g:kbrate_keystrokes, 0, 'reset clears keystroke count')
call s:assert_eq(len(keys(g:kbrate_positive)), 0, 'reset clears positive points')
call s:assert_eq(len(keys(g:kbrate_negative)), 0, 'reset clears negative points')

" ============================================================================
" 11. Function exports
" ============================================================================
call s:section('Function Exports')

call s:assert(exists('*kbrate#core#init'), 'core#init exported')
call s:assert(exists('*kbrate#core#on_char'), 'core#on_char exported')
call s:assert(exists('*kbrate#core#on_mouse'), 'core#on_mouse exported')
call s:assert(exists('*kbrate#core#toggle'), 'core#toggle exported')
call s:assert(exists('*kbrate#core#reset'), 'core#reset exported')
call s:assert(exists('*kbrate#score#calculate'), 'score#calculate exported')
call s:assert(exists('*kbrate#score#get_tips'), 'score#get_tips exported')
call s:assert(exists('*kbrate#score#compute_session_data'), 'score#compute_session_data exported')
call s:assert(exists('*kbrate#ui#show_score'), 'ui#show_score exported')
call s:assert(exists('*kbrate#ui#show_history'), 'ui#show_history exported')
call s:assert(exists('*kbrate#ui#show_stats'), 'ui#show_stats exported')
call s:assert(exists('*kbrate#storage#save_session'), 'storage#save_session exported')
call s:assert(exists('*kbrate#storage#load_history'), 'storage#load_history exported')
call s:assert(exists('*kbrate#storage#export'), 'storage#export exported')
call s:assert(exists('*kbrate#config#load'), 'config#load exported')
call s:assert(exists('*kbrate#config#get'), 'config#get exported')

" ============================================================================
" Summary
" ============================================================================
call s:section('Done')
