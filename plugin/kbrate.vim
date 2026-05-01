" kbrate.vim - Vim/Neovim plugin for KBrate Solutions
" Repository: https://github.com/kbrate/vim-rate
" Version: 0.1.0
" License: MIT
"
" Usage: :KBRate to see your current score
"        :help kbrate-rate for full documentation
"
" vim: set ft=vim ts=2 sw=2 :

if exists('g:loaded_kbrate')
  finish
endif
let g:loaded_kbrate = 1

" ---------- Global State ----------
let g:kbrate_session_start = localtime()
let g:kbrate_keystrokes = 0
let g:kbrate_positive = {}
let g:kbrate_negative = {}
let g:kbrate_marks = {}
let g:kbrate_insert_keystrokes = 0

" ---------- Mouse Detection ----------
nnoremap <silent> <LeftMouse> <LeftMouse>:call kbrate#core#on_mouse()<CR>
inoremap <silent> <LeftMouse> <LeftMouse>:call kbrate#core#on_mouse()<CR>
vnoremap <silent> <LeftMouse> <LeftMouse>:call kbrate#core#on_mouse()<CR>
nnoremap <silent> <ScrollWheelUp> <ScrollWheelUp>:call kbrate#core#on_mouse()<CR>
inoremap <silent> <ScrollWheelUp> <ScrollWheelUp>:call kbrate#core#on_mouse()<CR>
nnoremap <silent> <ScrollWheelDown> <ScrollWheelDown>:call kbrate#core#on_mouse()<CR>
inoremap <silent> <ScrollWheelDown> <ScrollWheelDown>:call kbrate#core#on_mouse()<CR>

" ---------- Commands ----------

command! KBRate        call kbrate#ui#show_score()
command! KBRateHistory call kbrate#ui#show_history()
command! KBRateStats   call kbrate#ui#show_stats()
command! KBRateReset   call kbrate#core#reset()
command! KBRateToggle  call kbrate#core#toggle()
command! KBRateConfig  call kbrate#config#edit()
command! KBRateExport  call kbrate#storage#export()
command! KBRateDashboard call kbrate#ui#dashboard_toggle()
command! KBRateDebug   call s:debug_tracking()

command! VimRate        KBRate
command! VimRateHistory KBRateHistory
command! VimRateStats   KBRateStats

" ---------- Autocommands ----------

augroup kbrate
  autocmd!
  autocmd VimEnter *        call kbrate#core#init()
  autocmd VimLeavePre *     call kbrate#core#shutdown()
  autocmd InsertEnter *     call kbrate#core#mode_enter('i')
  autocmd InsertLeave *     call kbrate#core#mode_leave('i')
  autocmd CursorMoved *     call kbrate#core#cursor_moved()
  autocmd CursorMovedI *    call kbrate#core#cursor_moved()
  autocmd TextChanged *     call kbrate#core#text_changed()
  autocmd TextChangedI *    call kbrate#core#text_changed()
augroup END

" ---------- Keystroke Capture ----------
" We use the best available method:
"   1. vim.on_key()      — Neovim 0.10+ (Lua)
"   2. InputCharPre      — Vim 8.2+
"   3. getchar() timer   — fallback for older versions

" Check for Neovim's vim.on_key
if has('nvim')
  lua << EOF
  local ns = vim.api.nvim_create_namespace("kbrate")

  vim.on_key(function(key)
    -- Skip terminal escape sequences (bytes 128-159)
    if #key > 0 and key:byte() >= 128 then
      return
    end

    -- Skip escape sequences
    if #key >= 1 and key:byte() == 27 then
      return
    end

    -- Don't log during command-line mode (c) or terminal mode (t)
    local m = vim.fn.mode()
    if m == "c" or m == "t" then
      return
    end

    -- Map common control codes to readable names
    local ctrl_map = {}
    ctrl_map[string.char(14)] = "C-n"
    ctrl_map[string.char(16)] = "C-p"
    ctrl_map[string.char(15)] = "C-o"
    ctrl_map[string.char(9)]  = "C-i"
    ctrl_map[string.char(6)]  = "C-f"
    ctrl_map[string.char(2)]  = "C-b"
    ctrl_map[string.char(5)]  = "C-e"
    ctrl_map[string.char(25)] = "C-y"
    ctrl_map[string.char(21)] = "C-u"
    ctrl_map[string.char(4)]  = "C-d"
    ctrl_map[string.char(1)]  = "C-a"
    ctrl_map[string.char(3)]  = "C-c"
    ctrl_map[string.char(18)] = "C-r"
    ctrl_map[string.char(27)] = "<Esc>"

    local char = ctrl_map[key] or key

    -- Only handle printable ASCII (32-126) and our mapped controls
    if (#char == 1 and char:byte() >= 32 and char:byte() <= 126) or ctrl_map[key] then
      vim.g.kbrate_last_char = char
      vim.schedule(function()
        vim.api.nvim_command("call kbrate#core#on_char(g:kbrate_last_char)")
      end)
    end
  end, ns)
EOF

" Vim 8.2+ path: use InputCharPre
elseif exists('##InputCharPre')
  augroup kbrate_input
    autocmd!
    autocmd InputCharPre * call kbrate#core#on_char(v:char)
  augroup END

" Fallback: use getchar() poll timer for older Vim
else
  let s:kbrate_poll_timer = -1

  function! s:poll_keys()
    if !exists('g:kbrate_enabled') || !g:kbrate_enabled
      return
    endif
    let l:char = getchar(0)
    while l:char != 0
      if type(l:char) == v:t_number
        call kbrate#core#on_char(nr2char(l:char))
      endif
      let l:char = getchar(0)
    endwhile
  endfunction

  " Start poll timer on VimEnter
  augroup kbrate_poll
    autocmd!
    autocmd VimEnter * call timer_start(100, {-> s:poll_keys()}, {'repeat': -1})
  augroup END
endif

" ---------- Debug ----------

function! s:debug_tracking()
  echo '[kbrate] DEBUG:'
  echo '  engine: ' . (has('nvim') ? 'vim.on_key' : exists('##InputCharPre') ? 'InputCharPre' : 'getchar()')
  echo '  enabled: ' . (exists('g:kbrate_enabled') ? g:kbrate_enabled : 'NOT SET')
  echo '  keystrokes: ' . (exists('g:kbrate_keystrokes') ? g:kbrate_keystrokes : 'NOT SET')
  echo '  positive: ' . (exists('g:kbrate_positive') ? string(g:kbrate_positive) : 'NOT SET')
  echo '  negative: ' . (exists('g:kbrate_negative') ? string(g:kbrate_negative) : 'NOT SET')
  echo '  session_start: ' . (exists('g:kbrate_session_start') ? g:kbrate_session_start : 'NOT SET')
  echo '  last_char: ' . (exists('g:kbrate_last_char') ? g:kbrate_last_char : 'NOT SET')
endfunction
