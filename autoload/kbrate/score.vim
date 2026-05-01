" autoload/kbrate/score.vim
" Scoring algorithm for kbrate.vim
" Repository: https://github.com/kbrate/vim-rate
" License: MIT
"
" vim: set ft=vim ts=2 sw=2 :

" kbrate#score#calculate(session_data) -- returns score 0-100
function! kbrate#score#calculate(session_data)
  if type(a:session_data) != v:t_dict
    return 50
  endif
  let l:positive = kbrate#score#positive_sum(a:session_data)
  let l:negative = kbrate#score#negative_sum(a:session_data)
  let l:total = get(a:session_data, 'total_keystrokes', 0)

  if l:total == 0
    return 50
  endif

  let l:adjustment = float2nr((1.0 * (l:positive - l:negative) / l:total) * 100)
  let l:final = 50 + l:adjustment
  let l:final = max([0, min([100, l:final])])
  return float2nr(l:final)
endfunction

" kbrate#score#positive_sum(session_data) -- sum of positive points
function! kbrate#score#positive_sum(session_data)
  let l:sum = 0
  let l:pp = get(a:session_data, 'positive_points', {})
  for l:val in values(l:pp)
    let l:sum += l:val
  endfor
  return l:sum
endfunction

" kbrate#score#negative_sum(session_data) -- sum of negative points
function! kbrate#score#negative_sum(session_data)
  let l:sum = 0
  let l:np = get(a:session_data, 'negative_points', {})
  for l:val in values(l:np)
    let l:sum += l:val
  endfor
  return l:sum
endfunction

" kbrate#score#positive_breakdown(session_data) -- dict of positive categories
function! kbrate#score#positive_breakdown(session_data)
  return get(a:session_data, 'positive_points', {})
endfunction

" kbrate#score#negative_breakdown(session_data) -- dict of negative categories
function! kbrate#score#negative_breakdown(session_data)
  return get(a:session_data, 'negative_points', {})
endfunction

" kbrate#score#rating(score) -- text rating
function! kbrate#score#rating(score)
  if a:score >= 90
    return 'Excellent'
  elseif a:score >= 75
    return 'Great'
  elseif a:score >= 60
    return 'Good'
  elseif a:score >= 40
    return 'Average'
  elseif a:score >= 25
    return 'Below Average'
  else
    return 'Needs Improvement'
  endif
endfunction

" kbrate#score#get_tips(session_data) -- list of actionable tips
function! kbrate#score#get_tips(session_data)
  if type(a:session_data) != v:t_dict
    return ['No data available']
  endif
  let l:tips = []
  let l:d = a:session_data

  " Check for repeated same-key presses
  let l:repeat_keys = get(l:d.negative_points, 'repeat_keys', 0)
  if l:repeat_keys > 0
    call add(l:tips, "Try count prefixes like '4j' instead of 'jjjj' (saved " . l:repeat_keys . " times)")
  endif

  " Check for excessive hjkl
  let l:hjkl = get(l:d.negative_points, 'hjkl_chains', 0)
  if l:hjkl > 2
    call add(l:tips, "Use 'w', 'b', or search ('/') instead of j/k chains")
  endif

  " Check for x spamming
  let l:xspam = get(l:d.negative_points, 'x_spamming', 0)
  if l:xspam > 0
    call add(l:tips, "Use 'r' or 's' instead of 'x' to replace characters")
  endif

  " Check for text objects usage
  let l:text_objs = get(l:d.positive_points, 'text_objects', 0)
  if l:text_objs < 5
    call add(l:tips, "Learn 'ciw' - changes inner word (saves keystrokes)")
    call add(l:tips, "Try 'da(' to delete inside parentheses")
  endif

  " Check for character find usage
  let l:char_find = get(l:d.positive_points, 'char_find', 0)
  if l:char_find < 3
    call add(l:tips, "Use 'f'/'t' to jump to characters instead of 'l' repeatedly")
  endif

  " Check for word jumps
  let l:word_jumps = get(l:d.positive_points, 'word_jumps', 0)
  if l:word_jumps < 5
    call add(l:tips, "Use 'w'/'b' for word navigation instead of 'h'/'l'")
  endif

  " Check for mark usage
  let l:marks = len(keys(get(l:d, 'marks_used', {})))
  if l:marks < 2 && l:d.total_keystrokes > 500
    call add(l:tips, "Set marks ('m{a-z}') for quick navigation to frequent spots")
  endif

  " Check for search usage
  let l:searches = get(l:d.positive_points, 'searches', 0)
  if l:searches < 2 && l:d.total_keystrokes > 200
    call add(l:tips, "Use '/' to search instead of scrolling manually")
  endif

  " Check for dot repeat usage
  let l:dot = get(l:d.positive_points, 'dot_repeats', 0)
  if l:dot < 2 && l:d.total_keystrokes > 300
    call add(l:tips, "Use '.' to repeat the last change instead of reapplying it")
  endif

  " Check for unnecessary mode switches
  let l:switches = get(l:d.negative_points, 'unnecessary_switches', 0)
  if l:switches > 5
    call add(l:tips, "Avoid rapid Insert->Normal->Insert switches; stay in the mode you need")
  endif

  " Ensure we always have at least one tip
  if empty(l:tips)
    call add(l:tips, "You're doing great! Keep exploring new Vim movements.")
  endif

  return l:tips
endfunction

" kbrate#score#compute_session_data() -- build session data dict from global state
function! kbrate#score#compute_session_data()
  let l:data = {}
  let l:data.start_time = exists('g:kbrate_session_start') ? g:kbrate_session_start : localtime()
  let l:data.total_keystrokes = exists('g:kbrate_keystrokes') ? g:kbrate_keystrokes : 0
  let l:data.positive_points = exists('g:kbrate_positive') ? g:kbrate_positive : {}
  let l:data.negative_points = exists('g:kbrate_negative') ? g:kbrate_negative : {}
  let l:data.marks_used = exists('g:kbrate_marks') ? g:kbrate_marks : {}
  let l:data.insert_keystrokes = exists('g:kbrate_keystrokes') ? 0 : 0
  let l:data.insert_keystrokes = exists('g:kbrate_insert_keystrokes') ? g:kbrate_insert_keystrokes : 0
  let l:data.timestamp = strftime("%Y-%m-%dT%H:%M:%S")
  return l:data
endfunction
