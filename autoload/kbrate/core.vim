" autoload/kbrate/core.vim
" Metrics collection engine for kbrate.vim
" Uses vim.on_key to intercept individual keystrokes.
" Repository: https://github.com/kbrate/vim-rate
" License: MIT
"
" vim: set ft=vim ts=2 sw=2 :

let s:config_loaded = 0

function! s:cfg()
  if !s:config_loaded
    call kbrate#config#load()
    let s:config_loaded = 1
  endif
  return {}
endfunction

" ---------- Session Data ----------

let s:session = {
      \ 'start_time': 0,
      \ 'end_time': 0,
      \ 'timestamp': '',
      \ 'total_keystrokes': 0,
      \ 'mode_times': {'normal': 0, 'insert': 0, 'visual': 0, 'command': 0},
      \ 'current_mode': 'normal',
      \ 'mode_enter_time': reltime(),
      \ 'positive_points': {},
      \ 'negative_points': {},
      \ 'tips': [],
      \ 'count_prefix': 0,
      \ 'word_jumps': 0,
      \ 'line_edge': 0,
      \ 'char_find': 0,
      \ 'searches': 0,
      \ 'marks_used': {},
      \ 'text_objects': 0,
      \ 'dot_repeats': 0,
      \ 'jump_list': 0,
      \ 'repeat_keys': 0,
      \ 'hjkl_chains': 0,
      \ 'unnecessary_switches': 0,
      \ 'dd_waste': 0,
      \ 'x_spamming': 0,
      \ 'scroll_jumps': 0,
      \ 'insert_keystrokes': 0,
      \ 'mouse_use': 0,
      \ }

let s:enabled = 1
let s:cursor_move_counter = 0
let s:keystroke_since_save = 0
let s:last_save_time = 0
let s:last_key = ''
let s:last_key_count = 0
let s:hjkl_chain_len = 0
let s:consecutive_x = 0
let s:last_mode_switch_time = 0
let s:save_timer = -1
let s:error_log = []

" Globals (also initialized in plugin/kbrate.vim for early access)
let g:kbrate_session_start = localtime()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_marks = {}
let g:kbrate_insert_keystrokes = 0

" ---------- Utility ----------

function! s:log(level, msg)
  if kbrate#config#get('verbose') >= 2
    call add(s:error_log, strftime("%H:%M:%S") . ' [' . a:level . '] ' . a:msg)
  endif
endfunction

function! s:flush_log()
  if empty(s:error_log) | return | endif
  let l:data_dir = kbrate#config#get('data_dir')
  if !isdirectory(l:data_dir)
    call mkdir(l:data_dir, 'p')
  endif
  call writefile(s:error_log, l:data_dir . '/error.log')
  let s:error_log = []

" Globals (also initialized in plugin/kbrate.vim for early access)
let g:kbrate_session_start = localtime()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_marks = {}
let g:kbrate_insert_keystrokes = 0
endfunction

function! s:should_save()
  return s:keystroke_since_save >= 50
        \ || (s:keystroke_since_save > 0 && localtime() - s:last_save_time >= 300)
endfunction

function! s:add_positive(key, val)
  if !has_key(g:kbrate_positive, a:key)
    let g:kbrate_positive[a:key] = 0
  endif
  let g:kbrate_positive[a:key] += a:val
endfunction

function! s:add_negative(key, val)
  if !has_key(g:kbrate_negative, a:key)
    let g:kbrate_negative[a:key] = 0
  endif
  let g:kbrate_negative[a:key] += a:val
endfunction

" ---------- Init / Shutdown ----------

function! kbrate#core#init()
  silent! call kbrate#config#load()
  let s:session.start_time = localtime()
  let s:session.timestamp = strftime("%Y-%m-%dT%H:%M:%S")
  let s:session.mode_enter_time = reltime()
  let s:last_save_time = localtime()
  let g:kbrate_session_start = s:session.start_time
  let g:kbrate_insert_keystrokes = 0

  " Ensure data directory exists
  let l:data_dir = kbrate#config#get('data_dir')
  if !isdirectory(l:data_dir)
    call mkdir(l:data_dir, 'p')
  endif

  " Start periodic save timer (every 5 minutes)
  if s:save_timer < 0
    let s:save_timer = timer_start(300000, {-> s:check_save()}, {'repeat': -1})
  endif

  call s:log('info', 'kbrate initialized')
endfunction

function! kbrate#core#shutdown()
  call kbrate#core#mode_leave(s:session.current_mode)
  silent! call kbrate#storage#save_session(s:collect_for_save())
  if !empty(s:error_log)
    call s:flush_log()
  endif
endfunction

function! s:check_save()
  if s:should_save()
    silent! call kbrate#storage#save_session(s:collect_for_save())
    let s:keystroke_since_save = 0
    let s:last_save_time = localtime()
  endif
endfunction

function! s:collect_for_save()
  " Build a session dict from globals for storage
  let l:d = {}
  let l:d.timestamp = strftime("%Y-%m-%dT%H:%M:%S")
  let l:d.start_time = g:kbrate_session_start
  let l:d.end_time = localtime()
  let l:d.total_keystrokes = g:kbrate_keystrokes
  let l:d.insert_keystrokes = s:session.insert_keystrokes
  let l:d.duration_seconds = localtime() - g:kbrate_session_start
  let l:d.mode_times = s:session.mode_times
  let l:d.positive_points = copy(g:kbrate_positive)
  let l:d.negative_points = copy(g:kbrate_negative)
  let l:d.marks_used = copy(g:kbrate_marks)
  return l:d
endfunction

" ---------- Toggle ----------

function! kbrate#core#toggle()
  let s:enabled = !s:enabled
  if s:enabled
    echo '[kbrate] Tracking enabled'
  else
    echo '[kbrate] Tracking disabled'
  endif
endfunction

" ---------- Autocommand Callbacks ----------

function! kbrate#core#mode_enter(mode)
  if !s:enabled | return | endif
  let l:now = localtime()
  if l:now - s:last_mode_switch_time <= 1 && s:session.current_mode != a:mode
    let s:session.unnecessary_switches += 1
    call s:add_negative('unnecessary_switches', 1)
  endif
  let s:last_mode_switch_time = l:now
  let s:session.current_mode = a:mode
  let s:session.mode_enter_time = reltime()
endfunction

function! kbrate#core#mode_leave(mode)
  if !s:enabled | return | endif
  if !has_key(s:session.mode_times, a:mode) | return | endif
  let l:elapsed = reltimefloat(reltime(s:session.mode_enter_time))
  let s:session.mode_times[a:mode] += float2nr(l:elapsed)
endfunction

function! kbrate#core#cursor_moved()
  " Cursor tracking is handled by vim.on_key now — no-op.
endfunction

" ---------- Text Changed (kept for autocommand compatibility) ----------

function! kbrate#core#text_changed()
  " Tracked via vim.on_key — no-op for the autocommand.
endfunction

" ---------- vim.on_key (called via Lua on every keypress) ----------

function! kbrate#core#on_char(char)
  if !s:enabled | return | endif
  let g:kbrate_keystrokes += 1
  let s:keystroke_since_save += 1

  let l:char = a:char

  " In insert mode, count separately — no points awarded
  if mode() =~# '^[icR]'
    let s:session.insert_keystrokes += 1
    let g:kbrate_insert_keystrokes = s:session.insert_keystrokes
    return
  endif

  " ---- Control / navigation keys (check BEFORE repeated-key tracking) ----

  " Scroll jumps: C-d, C-u, C-f, C-b
  if l:char == 'C-d' || l:char == 'C-u' || l:char == 'C-f' || l:char == 'C-b'
    let s:session.scroll_jumps += 1
    call s:add_positive('scroll_jumps', 2)
    " Don't treat consecutive control sequences as "repeated key" errors
    let s:last_key = ''
    let s:last_key_count = 0
    return
  endif

  " Jump list: C-o, C-i
  if l:char == 'C-o' || l:char == 'C-i'
    let s:session.jump_list += 1
    call s:add_positive('jump_list', 1)
    let s:last_key = ''
    let s:last_key_count = 0
    return
  endif

  " Undo: C-r
  if l:char == 'C-r'
    let s:last_key = ''
    let s:last_key_count = 0
    return
  endif

  " Escape — skip analysis
  if l:char == '<Esc>'
    return
  endif

  " ---- Printable key analysis ----

  " Track repeated same-key presses
  if l:char ==# s:last_key
    let s:last_key_count += 1
    if s:last_key_count > 2
      let s:session.repeat_keys += 1
      call s:add_negative('repeat_keys', 1)
    endif
  else
    let s:last_key = l:char
    let s:last_key_count = 1
  endif

  " Count prefix detection (digit before a movement / operator)
  if l:char =~# '^\d$'
    let s:session.count_prefix += 1
    call s:add_positive('count_prefix', 2)
  endif

  " h/j/k/l chain detection (-2 per block of 10 consecutive)
  if l:char =~# '^[hjkl]$'
    let s:hjkl_chain_len += 1
    if s:hjkl_chain_len == 11
      " First penalty at the 11th consecutive press
      let s:session.hjkl_chains += 1
      call s:add_negative('hjkl_chains', 2)
    elseif s:hjkl_chain_len > 11 && s:hjkl_chain_len % 10 == 1
      " Additional penalty every 10 more presses after that
      let s:session.hjkl_chains += 1
      call s:add_negative('hjkl_chains', 2)
    endif
  else
    let s:hjkl_chain_len = 0
  endif

  " Word jumps: w, b, e
  if l:char =~# '^[wbe]$'
    let s:session.word_jumps += 1
    call s:add_positive('word_jumps', 1)
  endif

  " Line start/end
  if l:char =~# '^[\$^0]$'
    let s:session.line_edge += 1
    call s:add_positive('line_edge', 1)
  endif

  " Character find
  if l:char =~# '^[fFtT]$'
    let s:session.char_find += 1
    call s:add_positive('char_find', 2)
  endif

  " Search
  if l:char =~# '^[/?]$' || l:char ==# '*' || l:char ==# '#'
    let s:session.searches += 1
    call s:add_positive('searches', 3)
  endif

  " Dot repeat
  if l:char ==# '.'
    let s:session.dot_repeats += 1
    call s:add_positive('dot_repeats', 1)
  endif

  " x spamming (-1 per 3 xs, so 4th x triggers -1, 7th triggers another -1)
  if l:char ==# 'x'
    " Don't double-penalize via repeated-key tracking
    let s:last_key = ''
    let s:last_key_count = 0
    let s:consecutive_x += 1
    if s:consecutive_x > 3 && (s:consecutive_x - 1) % 3 == 0
      let s:session.x_spamming += 1
      call s:add_negative('x_spamming', 1)
    endif
  else
    let s:consecutive_x = 0
  endif

  " Auto-save
  if s:should_save()
    silent! call kbrate#storage#save_session(s:collect_for_save())
    let s:keystroke_since_save = 0
    let s:last_save_time = localtime()
  endif
endfunction

" ---------- Mouse Tracking ----------

" Track mouse usage (called from mouse mappings)
function! kbrate#core#on_mouse()
  if !s:enabled | return | endif
  let g:kbrate_keystrokes += 1
  call s:add_negative('mouse_use', 2)
  " Reset repeated-key tracking so mouse clicks don't pollute it
  let s:last_key = ''
  let s:last_key_count = 0
endfunction

" ---------- Reset ----------

function! kbrate#core#reset()
  let s:session.mode_times = {'normal': 0, 'insert': 0, 'visual': 0, 'command': 0}
  let s:session.positive_points = {}
  let s:session.negative_points = {}
  let s:session.marks_used = {}
  let s:session.count_prefix = 0
  let s:session.word_jumps = 0
  let s:session.line_edge = 0
  let s:session.char_find = 0
  let s:session.searches = 0
  let s:session.text_objects = 0
  let s:session.dot_repeats = 0
  let s:session.jump_list = 0
  let s:session.repeat_keys = 0
  let s:session.hjkl_chains = 0
  let s:session.unnecessary_switches = 0
  let s:session.dd_waste = 0
  let s:session.x_spamming = 0
  let s:session.scroll_jumps = 0
  let s:session.insert_keystrokes = 0
  let s:session.mouse_use = 0
  let g:kbrate_insert_keystrokes = 0

  let g:kbrate_session_start = localtime()
  let g:kbrate_keystrokes = 0
  let g:kbrate_positive = {}
  let g:kbrate_negative = {}
  let g:kbrate_marks = {}

  let s:last_key = ''
  let s:last_key_count = 0
  let s:hjkl_chain_len = 0
  let s:consecutive_x = 0
  let s:cursor_move_counter = 0
  let s:keystroke_since_save = 0
  let s:last_save_time = localtime()

  echo '[kbrate] Session metrics reset'
endfunction
