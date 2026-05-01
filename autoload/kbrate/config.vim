" autoload/kbrate/config.vim
" Configuration loading and merging for kbrate.vim
" Repository: https://github.com/kbrate/vim-rate
" License: MIT
"
" vim: set ft=vim ts=2 sw=2 :

let s:defaults = {
      \ 'enabled': 1,
      \ 'verbose': 0,
      \ 'history_limit': 50,
      \ 'alert_threshold': 30,
      \ 'log_level': 'info',
      \ 'data_dir': expand('~/.local/share/kbrate/vim-rate/'),
      \ }

let s:config = {}

" kbrate#config#load() -- merge user config with defaults
function! kbrate#config#load()
  let s:config = copy(s:defaults)

  " Apply global variables if set
  if exists('g:kbrate_enabled')
    let s:config.enabled = g:kbrate_enabled
  endif
  if exists('g:kbrate_verbose')
    let s:config.verbose = g:kbrate_verbose
  endif
  if exists('g:kbrate_history_limit')
    let s:config.history_limit = g:kbrate_history_limit
  endif
  if exists('g:kbrate_alert_threshold')
    let s:config.alert_threshold = g:kbrate_alert_threshold
  endif
  if exists('g:kbrate_log_level')
    let s:config.log_level = g:kbrate_log_level
  endif
  if exists('g:kbrate_data_dir')
    let s:config.data_dir = expand(g:kbrate_data_dir)
  endif

  " Source user config file if it exists
  let l:user_config = expand('~/.config/kbrate/vim-rate/config.vim')
  if filereadable(l:user_config)
    execute 'source' l:user_config
    " Re-apply global vars from user config so they take precedence
    if exists('g:kbrate_enabled')
      let s:config.enabled = g:kbrate_enabled
    endif
    if exists('g:kbrate_verbose')
      let s:config.verbose = g:kbrate_verbose
    endif
    if exists('g:kbrate_history_limit')
      let s:config.history_limit = g:kbrate_history_limit
    endif
    if exists('g:kbrate_alert_threshold')
      let s:config.alert_threshold = g:kbrate_alert_threshold
    endif
    if exists('g:kbrate_log_level')
      let s:config.log_level = g:kbrate_log_level
    endif
    if exists('g:kbrate_data_dir')
      let s:config.data_dir = expand(g:kbrate_data_dir)
    endif
  endif

  return s:config
endfunction

" kbrate#config#edit() -- open user config file in split window
function! kbrate#config#edit()
  let l:config_dir = expand('~/.config/kbrate/vim-rate')
  if !isdirectory(l:config_dir)
    call mkdir(l:config_dir, 'p')
  endif
  let l:config_file = l:config_dir . '/config.vim'
  if !filereadable(l:config_file)
    let l:content = [
          \ '" kbrate.vim user configuration',
          \ '" Uncomment and set values to override defaults',
          \ '',
          \ '" let g:kbrate_enabled = 1',
          \ '" let g:kbrate_verbose = 0',
          \ '" let g:kbrate_history_limit = 50',
          \ '" let g:kbrate_alert_threshold = 30',
          \ '" let g:kbrate_log_level = "info"',
          \ '" let g:kbrate_data_dir = expand("~/.local/share/kbrate/vim-rate/")',
          \ ]
    call writefile(l:content, l:config_file)
  endif
  execute 'split' l:config_file
endfunction

" kbrate#config#get(key) -- get a config value
function! kbrate#config#get(key)
  if empty(s:config)
    call kbrate#config#load()
  endif
  return has_key(s:config, a:key) ? s:config[a:key] : get(s:defaults, a:key, v:null)
endfunction

" kbrate#config#set(key, value) -- set config value for the current session
function! kbrate#config#set(key, value)
  if empty(s:config)
    call kbrate#config#load()
  endif
  let s:config[a:key] = a:value
endfunction
