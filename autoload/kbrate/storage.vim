" autoload/kbrate/storage.vim
" JSON read/write, history management for kbrate.vim
" Repository: https://github.com/kbrate/vim-rate
" License: MIT
"
" vim: set ft=vim ts=2 sw=2 :

let s:history_cache = []
let s:stats_cache = {}
let s:history_loaded = 0

" ---------- Path Helpers ----------

function! s:data_dir()
  return kbrate#config#get('data_dir')
endfunction

function! s:history_file()
  return s:data_dir() . '/history.json'
endfunction

function! s:stats_file()
  return s:data_dir() . '/stats.json'
endfunction

function! s:session_file(timestamp)
  let l:safe_ts = substitute(a:timestamp, '[^0-9T:\-]', '_', 'g')
  return s:data_dir() . '/session_' . l:safe_ts . '.json'
endfunction

" ---------- JSON Helpers (Vim-compatible JSON) ----------

function! s:encode_json(val)
  if type(a:val) == v:t_string
    return '"' . escape(a:val, '"\\') . '"'
  elseif type(a:val) == v:t_number
    return string(a:val)
  elseif type(a:val) == v:t_float
    return string(a:val)
  elseif type(a:val) == v:t_list
    let l:items = map(copy(a:val), 's:encode_json(v:val)')
    return '[' . join(l:items, ',') . ']'
  elseif type(a:val) == v:t_dict
    let l:pairs = []
    for l:key in keys(a:val)
      call add(l:pairs, '"' . l:key . '":' . s:encode_json(a:val[l:key]))
    endfor
    return '{' . join(l:pairs, ',') . '}'
  elseif type(a:val) == v:t_bool
    return a:val ? 'true' : 'false'
  elseif type(a:val) == v:t_none
    return 'null'
  else
    return '"' . string(a:val) . '"'
  endif
endfunction

function! s:decode_json(str)
  " Simple JSON parser for the expected data shapes
  " Remove whitespace
  let l:s = trim(a:str)
  if l:s[0] == '{'
    return s:decode_object(l:s)
  elseif l:s[0] == '['
    return s:decode_array(l:s)
  elseif l:s[0] == '"'
    return s:decode_string(l:s)
  elseif l:s =~# '^-?\d\+$'
    return str2nr(l:s)
  elseif l:s =~# '^-?\d*\.\d\+$'
    return str2float(l:s)
  elseif l:s ==# 'true'
    return 1
  elseif l:s ==# 'false'
    return 0
  elseif l:s ==# 'null'
    return v:null
  else
    return l:s
  endif
endfunction

function! s:skip_ws(str, idx)
  let l:i = a:idx
  while l:i < len(a:str) && a:str[l:i] =~# '\s'
    let l:i += 1
  endwhile
  return l:i
endfunction

function! s:parse_json(str)
  try
    return s:decode_json(a:str)
  catch
    return {}
  endtry
endfunction

function! s:decode_object(str)
  let l:result = {}
  let l:i = s:skip_ws(a:str, 1) " skip '{'
  if l:i >= len(a:str) || a:str[l:i] == '}'
    return l:result
  endif

  let l:expect_key = 1
  let l:current_key = ''

  while l:i < len(a:str)
    let l:i = s:skip_ws(a:str, l:i)
    if l:i >= len(a:str) | break | endif

    if a:str[l:i] == '}'
      return l:result
    elseif a:str[l:i] == ','
      let l:i += 1
      let l:expect_key = 1
    elseif a:str[l:i] == ':'
      let l:i += 1
      let l:expect_key = 0
    elseif a:str[l:i] == '"'
      if l:expect_key
        " Read key
        let l:end = l:i + 1
        while l:end < len(a:str) && a:str[l:end] != '"'
          if a:str[l:end] == '\'
            let l:end += 1
          endif
          let l:end += 1
        endwhile
        let l:current_key = a:str[l:i+1 : l:end-1]
        let l:i = l:end + 1
        " Clean escape sequences
        let l:current_key = substitute(l:current_key, '\\"', '"', 'g')
        let l:current_key = substitute(l:current_key, '\\\\', '\\', 'g')
      else
        " Read string value
        let l:end = l:i + 1
        while l:end < len(a:str) && a:str[l:end] != '"'
          if a:str[l:end] == '\'
            let l:end += 1
          endif
          let l:end += 1
        endwhile
        let l:val = a:str[l:i+1 : l:end-1]
        let l:val = substitute(l:val, '\\"', '"', 'g')
        let l:val = substitute(l:val, '\\\\', '\\', 'g')
        let l:result[l:current_key] = l:val
        let l:i = l:end + 1
        let l:expect_key = 1
      endif
    elseif a:str[l:i] == 't' && a:str[l:i+1:l:i+3] == 'true'
      let l:result[l:current_key] = 1
      let l:i += 4
      let l:expect_key = 1
    elseif a:str[l:i] == 'f' && a:str[l:i+1:l:i+4] == 'false'
      let l:result[l:current_key] = 0
      let l:i += 5
      let l:expect_key = 1
    elseif a:str[l:i] == 'n' && a:str[l:i+1:l:i+3] == 'null'
      let l:result[l:current_key] = v:null
      let l:i += 4
      let l:expect_key = 1
    elseif a:str[l:i] == '[' && !l:expect_key
      " Array value
      let l:i += 1
      let l:arr = []
      while l:i < len(a:str) && a:str[l:i] != ']'
        let l:i = s:skip_ws(a:str, l:i)
        if a:str[l:i] == ']'
          break
        elseif a:str[l:i] == ','
          let l:i += 1
        elseif a:str[l:i] == '"'
          let l:end = l:i + 1
          while l:end < len(a:str) && a:str[l:end] != '"'
            if a:str[l:end] == '\'
              let l:end += 1
            endif
            let l:end += 1
          endwhile
          let l:item = a:str[l:i+1 : l:end-1]
          let l:item = substitute(l:item, '\\"', '"', 'g')
          let l:item = substitute(l:item, '\\\\', '\\', 'g')
          call add(l:arr, l:item)
          let l:i = l:end + 1
        elseif a:str[l:i] =~# '\d'
          let l:end = l:i
          while l:end < len(a:str) && a:str[l:end] =~# '[0-9.-]'
            let l:end += 1
          endwhile
          let l:num_str = a:str[l:i : l:end-1]
          if l:num_str =~# '\.'
            call add(l:arr, str2float(l:num_str))
          else
            call add(l:arr, str2nr(l:num_str))
          endif
          let l:i = l:end
        else
          let l:i += 1
        endif
      endwhile
      let l:result[l:current_key] = l:arr
      let l:i += 1 " skip ']'
      let l:expect_key = 1
    elseif a:str[l:i] == '{' && !l:expect_key
      " Nested object
      let l:nested = s:decode_object(a:str[l:i:])
      let l:result[l:current_key] = l:nested
      let l:i += len(s:encode_json(l:nested)) " approximate
      let l:expect_key = 1
    elseif a:str[l:i] =~# '[-0-9]' && a:str[0] != '{' && !l:expect_key
      " Number value
      let l:end = l:i
      while l:end < len(a:str) && a:str[l:end] =~# '[0-9.-]'
        let l:end += 1
      endwhile
      let l:num_str = a:str[l:i : l:end-1]
      if l:num_str =~# '\.'
        let l:result[l:current_key] = str2float(l:num_str)
      else
        let l:result[l:current_key] = str2nr(l:num_str)
      endif
      let l:i = l:end
      let l:expect_key = 1
    else
      let l:i += 1
    endif
  endwhile

  return l:result
endfunction

function! s:decode_array(str)
  let l:result = []
  let l:i = s:skip_ws(a:str, 1)
  if l:i >= len(a:str) || a:str[l:i] == ']'
    return l:result
  endif

  while l:i < len(a:str)
    let l:i = s:skip_ws(a:str, l:i)
    if l:i >= len(a:str) || a:str[l:i] == ']'
      return l:result
    elseif a:str[l:i] == ','
      let l:i += 1
    elseif a:str[l:i] == '{'
      let l:obj_end = stridx(a:str[l:i:], '}')
      if l:obj_end > 0
        let l:obj_str = a:str[l:i : l:i + l:obj_end]
        call add(l:result, s:decode_object(l:obj_str))
        let l:i += l:obj_end + 1
      else
        let l:i += 1
      endif
    elseif a:str[l:i] == '"'
      let l:end = l:i + 1
      while l:end < len(a:str) && a:str[l:end] != '"'
        if a:str[l:end] == '\'
          let l:end += 1
        endif
        let l:end += 1
      endwhile
      let l:val = a:str[l:i+1 : l:end-1]
      call add(l:result, l:val)
      let l:i = l:end + 1
    else
      let l:i += 1
    endif
  endwhile

  return l:result
endfunction

function! s:decode_string(str)
  let l:end = 1
  while l:end < len(a:str) && a:str[l:end] != '"'
    if a:str[l:end] == '\'
      let l:end += 1
    endif
    let l:end += 1
  endwhile
  return a:str[1 : l:end-1]
endfunction

" ---------- Read / Write ----------

function! s:read_json_file(path)
  if !filereadable(a:path)
    return {}
  endif
  try
    let l:lines = readfile(a:path)
    if empty(l:lines)
      return {}
    endif
    let l:content = join(l:lines, "\n")
    return s:parse_json(l:content)
  catch
    return {}
  endtry
endfunction

function! s:read_json_array(path)
  if !filereadable(a:path)
    return []
  endif
  try
    let l:lines = readfile(a:path)
    if empty(l:lines)
      return []
    endif
    let l:content = join(l:lines, "\n")
    let l:result = s:parse_json(l:content)
    if type(l:result) == v:t_list
      return l:result
    endif
    return []
  catch
    return []
  endtry
endfunction

function! s:write_json_file(path, data)
  let l:dir = fnamemodify(a:path, ':h')
  if !isdirectory(l:dir)
    call mkdir(l:dir, 'p')
  endif

  let l:json = s:encode_json(a:data)
  " Pretty-print with indentation for readability
  let l:pretty = s:pretty_print(l:json)
  try
    call writefile(l:pretty, a:path)
    return 1
  catch
    return 0
  endtry
endfunction

function! s:pretty_print(json_str)
  " Basic pretty-printing: one dict/array level per line
  let l:result = []
  let l:depth = 0
  let l:line = ''
  let l:in_string = 0

  for l:ch in split(a:json_str, '\zs')
    if l:ch == '"' && (len(l:line) == 0 || l:line[len(l:line)-1] != '\')
      let l:in_string = !l:in_string
      let l:line .= l:ch
    elseif l:in_string
      let l:line .= l:ch
    elseif l:ch == '{' || l:ch == '['
      call add(l:result, repeat('  ', l:depth) . l:line)
      call add(l:result, repeat('  ', l:depth) . l:ch)
      let l:line = ''
      let l:depth += 1
    elseif l:ch == '}' || l:ch == ']'
      if !empty(l:line)
        call add(l:result, repeat('  ', l:depth) . l:line)
        let l:line = ''
      endif
      let l:depth -= 1
      let l:line .= l:ch
    elseif l:ch == ','
      let l:line .= l:ch
      call add(l:result, repeat('  ', l:depth) . l:line)
      let l:line = ''
    elseif l:ch == ':'
      let l:line .= ': '
    elseif l:ch !~# '\s'
      let l:line .= l:ch
    endif
  endfor

  if !empty(l:line)
    call add(l:result, trim(l:line))
  endif

  return l:result
endfunction

" ---------- Public API ----------

" kbrate#storage#save_session(session_data) -- save session to individual file and history
function! kbrate#storage#save_session(session_data)
  let l:data_dir = s:data_dir()
  if !isdirectory(l:data_dir)
    call mkdir(l:data_dir, 'p')
  endif

  let l:timestamp = get(a:session_data, 'timestamp', strftime("%Y-%m-%dT%H:%M:%S"))
  let l:duration = 0
  if has_key(a:session_data, 'start_time')
    let l:duration = localtime() - a:session_data.start_time
  endif

  let l:entry = {
        \ 'timestamp': l:timestamp,
        \ 'duration_seconds': l:duration,
        \ 'total_keystrokes': get(a:session_data, 'total_keystrokes', 0),
        \ 'score': kbrate#score#calculate(a:session_data),
        \ 'mode_times': get(a:session_data, 'mode_times', {}),
        \ 'positive_points': get(a:session_data, 'positive_points', {}),
        \ 'negative_points': get(a:session_data, 'negative_points', {}),
        \ 'tips': kbrate#score#get_tips(a:session_data),
        \ }

  " Save individual session file
  let l:session_file = s:session_file(l:timestamp)
  call s:write_json_file(l:session_file, l:entry)

  " Update history
  call s:update_history(l:entry)

  " Update stats
  call s:update_stats(l:entry)
endfunction

function! s:update_history(entry)
  if s:history_loaded
    let l:history = s:history_cache
  else
    let l:history = s:read_json_array(s:history_file())
    let s:history_loaded = 1
  endif

  call insert(l:history, a:entry, 0)

  let l:limit = kbrate#config#get('history_limit')
  if len(l:history) > l:limit
    let l:history = l:history[: l:limit - 1]
  endif

  let s:history_cache = l:history
  call s:write_json_file(s:history_file(), l:history)
endfunction

function! kbrate#storage#load_history()
  if s:history_loaded
    return s:history_cache
  endif
  let l:history = s:read_json_array(s:history_file())
  let s:history_cache = l:history
  let s:history_loaded = 1
  return l:history
endfunction

function! kbrate#storage#load_stats()
  if !empty(s:stats_cache)
    return s:stats_cache
  endif
  let l:stats = s:read_json_file(s:stats_file())
  let s:stats_cache = l:stats
  return l:stats
endfunction

function! s:update_stats(entry)
  let l:stats = kbrate#storage#load_stats()

  let l:stats['total_sessions'] = get(l:stats, 'total_sessions', 0) + 1
  let l:stats['total_keystrokes'] = get(l:stats, 'total_keystrokes', 0) + get(a:entry, 'total_keystrokes', 0)
  let l:stats['total_duration_seconds'] = get(l:stats, 'total_duration_seconds', 0) + get(a:entry, 'duration_seconds', 0)

  let l:total = get(l:stats, 'total_sessions', 1)
  let l:old_total_keys = get(l:stats, 'total_keystrokes', 0) - get(a:entry, 'total_keystrokes', 0)
  let l:old_avg = get(l:stats, 'average_score', 50)
  let l:new_score = get(a:entry, 'score', 50)

  let l:stats['average_score'] = float2nr((1.0 * l:old_avg * (l:total - 1) + l:new_score) / l:total)

  if !has_key(l:stats, 'best_score') || l:new_score > l:stats['best_score']
    let l:stats['best_score'] = l:new_score
  endif
  if !has_key(l:stats, 'worst_score') || l:new_score < l:stats['worst_score']
    let l:stats['worst_score'] = l:new_score
  endif

  let s:stats_cache = l:stats
  call s:write_json_file(s:stats_file(), l:stats)
endfunction

" kbrate#storage#export() -- export all data to JSON/CSV
function! kbrate#storage#export()
  let l:history = kbrate#storage#load_history()
  let l:stats = kbrate#storage#load_stats()

  " Export JSON
  let l:data = {
        \ 'history': l:history,
        \ 'stats': l:stats,
        \ }
  let l:json_file = 'kbrate_export.json'
  call s:write_json_file(l:json_file, l:data)
  echo '[kbrate] Exported data to ' . l:json_file

  " Export CSV
  let l:csv_file = 'kbrate_export.csv'
  let l:csv_lines = []
  call add(l:csv_lines, 'timestamp,duration_seconds,total_keystrokes,score')
  for l:entry in l:history
    if type(l:entry) != v:t_dict | continue | endif
    let l:line = printf('%s,%d,%d,%d',
          \ get(l:entry, 'timestamp', ''),
          \ get(l:entry, 'duration_seconds', 0),
          \ get(l:entry, 'total_keystrokes', 0),
          \ get(l:entry, 'score', 0))
    call add(l:csv_lines, l:line)
  endfor
  call writefile(l:csv_lines, l:csv_file)
  echo '[kbrate] Exported CSV to ' . l:csv_file
endfunction
