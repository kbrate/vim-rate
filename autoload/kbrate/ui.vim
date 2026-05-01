" autoload/kbrate/ui.vim
" Display formatting for kbrate.vim
" Repository: https://github.com/kbrate/vim-rate
" License: MIT
"
" vim: set ft=vim ts=2 sw=2 :

" Highlight groups
highlight default link KBRatePositive Identifier
highlight default link KBRateNegative Error
highlight default link KBRateTip Special
highlight default link KBRateScore Number

let s:display_bufnr = -1

" Clean up display buffer if it exists
function! s:cleanup_display()
  if s:display_bufnr > 0 && bufexists(s:display_bufnr)
    execute 'bdelete!' s:display_bufnr
  endif
  let s:display_bufnr = -1
endfunction

" kbrate#ui#show_score() -- display current session score in split window
function! kbrate#ui#show_score()
  " Collect session data from core
  let l:session = s:collect_session_data()

  " Calculate score
  let l:score = kbrate#score#calculate(l:session)
  let l:rating = kbrate#score#rating(l:score)

  " Duration
  let l:duration = localtime() - l:session.start_time
  let l:duration_str = s:format_duration(l:duration)

  " Keystroke rate
  let l:rate = l:duration > 0 ? float2nr(1.0 * l:session.total_keystrokes / (l:duration / 60.0)) : 0

  " Create display buffer
  call s:cleanup_display()

  new
  let s:display_bufnr = bufnr('%')
  setlocal buftype=nofile bufhidden=wipe noswapfile nonumber norelativenumber
  setlocal filetype=kbrate modifiable

  let l:lines = []

  " Helper to pad a string to a given display width
  function! s:pad_right(text, width)
    let l:len = strdisplaywidth(a:text)
    if l:len >= a:width
      return a:text
    endif
    return a:text . repeat(' ', a:width - l:len)
  endfunction

  " Inner width of the box (excludes ║ and space on each side)
  let s:box_inner = 82

  function! s:box_line(content)
    return '║ ' . s:pad_right(a:content, s:box_inner) . ' ║'
  endfunction

  " Top border
  call add(l:lines, '╔' . repeat('═', s:box_inner + 2) . '╗')

  " Score line
  let l:score_text = printf('  KBrate Score: %d/100  (%s)', l:score, l:rating)
  call add(l:lines, s:box_line(l:score_text))

  " Separator
  call add(l:lines, '║  ' . repeat('─', s:box_inner - 2) . '  ║')

  " Session info
  let l:insert_keys = get(l:session, 'insert_keystrokes', 0)
  let l:info = printf('  Session: %s  |  Nav: %s  |  Insert: %s  |  Rate: %d/min',
        \ l:duration_str, s:format_number(l:session.total_keystrokes),
        \ s:format_number(l:insert_keys), l:rate)
  call add(l:lines, s:box_line(l:info))

  " Separator
  call add(l:lines, '║  ' . repeat('─', s:box_inner - 2) . '  ║')

  " Positive / Negative header
  let l:pos = kbrate#score#positive_breakdown(l:session)
  let l:neg = kbrate#score#negative_breakdown(l:session)

  call add(l:lines, s:box_line('  🟢 POSITIVE:                 🔴 NEGATIVE:'))

  let l:pos_items = items(l:pos)
  let l:neg_items = items(l:neg)
  let l:max_rows = max([len(l:pos_items), len(l:neg_items), 1])

  " Width for left (positive) and right (negative) columns
  let l:left_w = 40
  let l:right_w = 38

  for l:i in range(l:max_rows)
    let l:left = ''
    let l:right = ''

    if l:i < len(l:pos_items)
      let [l:key, l:val] = l:pos_items[l:i]
      let l:label = s:format_label(l:key)
      let l:left = printf('%s: +%d', l:label, l:val)
    endif

    if l:i < len(l:neg_items)
      let [l:key, l:val] = l:neg_items[l:i]
      let l:label = s:format_label(l:key)
      let l:right = printf('%s: %d', l:label, l:val)
    endif

    if empty(l:left) && empty(l:right)
      call add(l:lines, '║  │  │                                                ║')
    else
      let l:line = '║  ' . s:pad_right(l:left, l:left_w) . s:pad_right(l:right, l:right_w) . ' ║'
      call add(l:lines, l:line)
    endif
  endfor

  " Separator
  call add(l:lines, '║  ' . repeat('─', s:box_inner - 2) . '  ║')

  " Tips
  call add(l:lines, s:box_line('  💡 TIPS TO IMPROVE:'))
  let l:tips = kbrate#score#get_tips(l:session)
  for l:tip in l:tips
    call add(l:lines, s:box_line('    • ' . l:tip))
  endfor

  " Point scheme
  call add(l:lines, '║  ' . repeat('─', s:box_inner - 2) . '  ║')
  call add(l:lines, s:box_line('  📊 POINT SCHEME'))
  call add(l:lines, s:box_line('    🟢 Positive:                              🔴 Negative:'))
  call add(l:lines, s:box_line('    Count prefixes        +2                Repeated key    -1/extra'))
  call add(l:lines, s:box_line('    Word jumps (w/b/e)    +1                h/j/k/l chain   -2/10'))
  call add(l:lines, s:box_line('    Dot repeat (.)        +1                Mouse usage     -2'))
  call add(l:lines, s:box_line('    Char find (f/t)       +2                x spamming      -1/3'))
  call add(l:lines, s:box_line('    Search (/?/*/#)       +3'))
  call add(l:lines, s:box_line('    Scroll (C-d/u/f/b)    +2'))

  " Bottom border
  call add(l:lines, '╚' . repeat('═', s:box_inner + 2) . '╝')

  call setline(1, l:lines)
  setlocal nomodified nomodifiable
  " Move cursor to first line
  normal! gg
endfunction

" kbrate#ui#show_history() -- show last N sessions
function! kbrate#ui#show_history()
  let l:history = kbrate#storage#load_history()
  let l:limit = kbrate#config#get('history_limit')

  if empty(l:history)
    echo '[kbrate] No history available yet.'
    return
  endif

  let l:display = l:history[: l:limit - 1]

  call s:cleanup_display()
  new
  let s:display_bufnr = bufnr('%')
  setlocal buftype=nofile bufhidden=wipe noswapfile nonumber norelativenumber
  setlocal filetype=kbrate modifiable

  let l:lines = []
  call add(l:lines, '╔' . repeat('═', s:box_inner + 2) . '╗')
  call add(l:lines, s:box_line('  KBrate Session History'))
  call add(l:lines, '║  ' . repeat('─', s:box_inner - 2) . '  ║')

  for l:entry in l:display
    let l:ts = get(l:entry, 'timestamp', 'unknown')
    let l:score = get(l:entry, 'score', 'N/A')
    let l:keys = get(l:entry, 'total_keystrokes', 0)
    let l:dur = get(l:entry, 'duration_seconds', 0)
    let l:dur_str = s:format_duration(l:dur)
    let l:line = printf('  %s  |  Score: %d  |  Keys: %d  |  Duration: %s',
          \ l:ts, l:score, l:keys, l:dur_str)
    call add(l:lines, printf('║ %-60s ║', l:line))
  endfor

  call add(l:lines, '╚' . repeat('═', s:box_inner + 2) . '╝')

  call setline(1, l:lines)
  setlocal nomodified nomodifiable
  normal! gg
endfunction

" kbrate#ui#show_stats() -- lifetime aggregates
function! kbrate#ui#show_stats()
  let l:stats = kbrate#storage#load_stats()

  if empty(l:stats)
    echo '[kbrate] No lifetime statistics yet.'
    return
  endif

  call s:cleanup_display()
  new
  let s:display_bufnr = bufnr('%')
  setlocal buftype=nofile bufhidden=wipe noswapfile nonumber norelativenumber
  setlocal filetype=kbrate modifiable

  let l:total_sessions = get(l:stats, 'total_sessions', 0)
  let l:total_keys = get(l:stats, 'total_keystrokes', 0)
  let l:total_duration = get(l:stats, 'total_duration_seconds', 0)
  let l:avg_score = get(l:stats, 'average_score', 0)
  let l:best_score = get(l:stats, 'best_score', 0)
  let l:worst_score = get(l:stats, 'worst_score', 0)

  let l:duration_str = s:format_duration(l:total_duration)
  let l:avg_rate = l:total_duration > 0 ? float2nr(1.0 * l:total_keys / (l:total_duration / 60.0)) : 0

  let l:lines = []
  call add(l:lines, '╔' . repeat('═', s:box_inner + 2) . '╗')
  call add(l:lines, s:box_line('  KBrate Lifetime Statistics'))
  call add(l:lines, '║  ' . repeat('─', s:box_inner - 2) . '  ║')
    call add(l:lines, s:box_line(printf("  Total Sessions:    %d", l:total_sessions)))
    call add(l:lines, s:box_line(printf("  Total Keystrokes:  %s", s:format_number(l:total_keys))))
    call add(l:lines, s:box_line(printf("  Total Time:        %s", l:duration_str)))
    call add(l:lines, s:box_line(printf("  Average Rate:      %d/min", l:avg_rate)))
    call add(l:lines, s:box_line(printf("  Average Score:     %d", l:avg_score)))
    call add(l:lines, s:box_line(printf("  Best Score:        %d", l:best_score)))
    call add(l:lines, s:box_line(printf("  Worst Score:       %d", l:worst_score)))
  call add(l:lines, '╚' . repeat('═', s:box_inner + 2) . '╝')

  call setline(1, l:lines)
  setlocal nomodified nomodifiable
  normal! gg
endfunction

" kbrate#ui#format_score(score) -- returns formatted string
function! kbrate#ui#format_score(score)
  if a:score >= 75
    return '[+' . a:score . ']'
  elseif a:score >= 50
    return '[' . a:score . ']'
  else
    return '[-' . a:score . ']'
  endif
endfunction

" ---------- Internal Helpers ----------

function! s:collect_session_data()
    return kbrate#score#compute_session_data()
endfunction


function! s:format_duration(seconds)
  let l:hours = a:seconds / 3600
  let l:minutes = (a:seconds % 3600) / 60
  let l:secs = a:seconds % 60

  if l:hours > 0
    return printf('%dh %dm', l:hours, l:minutes)
  elseif l:minutes > 0
    return printf('%dm %ds', l:minutes, l:secs)
  else
    return printf('%ds', l:secs)
  endif
endfunction

function! s:format_number(num)
  let l:num = a:num
  let l:result = ''
  while l:num >= 1000
    let l:result = ',' . printf('%03d', l:num % 1000) . l:result
    let l:num = l:num / 1000
  endwhile
  return l:num . l:result
endfunction

function! s:format_label(key)
  let l:labels = {
        \ 'count_prefix': 'Count prefixes',
        \ 'word_jumps': 'Word jumps',
        \ 'line_edge': 'Line edges',
        \ 'char_find': 'Char find (f/t)',
        \ 'searches': 'Searches',
        \ 'marks_used': 'Marks',
        \ 'text_objects': 'Text objects',
        \ 'dot_repeats': 'Dot repeats',
        \ 'jump_list': 'Jump list',
        \ 'scroll_jumps': 'Scroll (C-d/u/f/b)',
        \ 'repeat_keys': 'Repeated keys',
        \ 'hjkl_chains': 'h/j/k/l chains',
        \ 'unnecessary_switches': 'Unnec. switches',
        \ 'dd_waste': 'dd waste',
        \ 'x_spamming': 'x spamming',
        \ 'mouse_use': 'Mouse actions',
        \ }
  return get(l:labels, a:key, a:key)
endfunction

function! s:points_per_unit(key)
  let l:points = {
        \ 'count_prefix': 2,
        \ 'word_jumps': 1,
        \ 'line_edge': 1,
        \ 'char_find': 2,
        \ 'searches': 3,
        \ 'marks_used': 5,
        \ 'text_objects': 2,
        \ 'dot_repeats': 1,
        \ 'jump_list': 1,
        \ }
  return get(l:points, a:key, 1)
endfunction


" ---------- Persistent Score Dashboard ----------

let s:dashboard_win = -1
let s:dashboard_timer = -1

function! kbrate#ui#dashboard_open()
  if !has('nvim')
    echo '[kbrate] Dashboard requires Neovim'
    return
  endif
  " Close existing dashboard if open
  call kbrate#ui#dashboard_close()

  " Create a floating window in the top-right corner
  let l:buf = nvim_create_buf(v:false, v:true)
  let l:width = 36
  let l:height = 6

  " Position: top-right, with some margin
  let l:ui = nvim_list_uis()
  if empty(l:ui)
    return
  endif
  let l:screen_width = l:ui[0].width
  let l:col = l:screen_width - l:width - 2

  let l:opts = {
        \ 'relative': 'editor',
        \ 'width': l:width,
        \ 'height': l:height,
        \ 'col': l:col,
        \ 'row': 1,
        \ 'style': 'minimal',
        \ 'border': 'single',
        \ 'zindex': 50,
        \ }
  let s:dashboard_win = nvim_open_win(l:buf, v:false, l:opts)

  " Set buffer options
  call setbufvar(l:buf, '&filetype', 'kbrate_dashboard')
  call setbufvar(l:buf, '&buftype', 'nofile')
  call setbufvar(l:buf, '&bufhidden', 'wipe')
  call setbufvar(l:buf, '&modifiable', v:false)

  " Initial render
  call kbrate#ui#dashboard_render()

  " Start auto-refresh timer (every 30 seconds)
  if s:dashboard_timer < 0
    let s:dashboard_timer = timer_start(30000,
          \ {-> kbrate#ui#dashboard_render()}, {'repeat': -1})
  endif

  echo '[kbrate] Score dashboard opened'
endfunction

function! kbrate#ui#dashboard_close()
  if s:dashboard_win > 0 && nvim_win_is_valid(s:dashboard_win)
    call nvim_win_close(s:dashboard_win, v:true)
  endif
  let s:dashboard_win = -1

  if s:dashboard_timer > 0
    call timer_stop(s:dashboard_timer)
    let s:dashboard_timer = -1
  endif
endfunction

function! kbrate#ui#dashboard_toggle()
  if s:dashboard_win > 0 && nvim_win_is_valid(s:dashboard_win)
    call kbrate#ui#dashboard_close()
  else
    call kbrate#ui#dashboard_open()
  endif
endfunction

function! kbrate#ui#dashboard_render()
  if s:dashboard_win < 0 || !nvim_win_is_valid(s:dashboard_win)
    return
  endif

  let l:buf = nvim_win_get_buf(s:dashboard_win)
  let l:session = s:collect_session_data()
  if empty(l:session)
    return
  endif

  let l:score = kbrate#score#calculate(l:session)
  let l:rating = kbrate#score#rating(l:score)
  let l:keys = get(l:session, 'total_keystrokes', 0)
  let l:insert = get(l:session, 'insert_keystrokes', 0)
  let l:duration = localtime() - get(l:session, 'start_time', localtime())
  let l:duration_str = s:format_duration(l:duration)

  let l:pos_sum = kbrate#score#positive_sum(l:session)
  let l:neg_sum = kbrate#score#negative_sum(l:session)

  let l:lines = []
  call add(l:lines, 'Score: ' . l:score . '/100 (' . l:rating . ')')
  call add(l:lines, 'Nav: ' . l:keys . '  Ins: ' . l:insert)
  call add(l:lines, 'Time: ' . l:duration_str)
  call add(l:lines, '+ ' . l:pos_sum . '  - ' . l:neg_sum)
  call add(l:lines, 'Tips: :KBRate')

  " Disable modifiable, set lines, re-disable
  call setbufvar(l:buf, '&modifiable', v:true)
  call deletebufline(l:buf, 1, '$')
  call setbufline(l:buf, 1, l:lines)
  call setbufvar(l:buf, '&modifiable', v:false)
endfunction
