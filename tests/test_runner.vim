" test_runner.vim - Run all kbrate unit tests
" Usage: nvim --headless -S tests/test_runner.vim
"
" vim: set ft=vim ts=2 sw=2 :

" ---------- Test Framework ----------

let g:test_pass = 0
let g:test_fail = 0
let g:test_skip = 0

function! s:assert(condition, msg)
  if a:condition
    let g:test_pass += 1
    echo '  ✅ PASS: ' . a:msg
  else
    let g:test_fail += 1
    echo '  ❌ FAIL: ' . a:msg
  endif
endfunction

function! s:assert_eq(got, expected, msg)
  if a:got ==# a:expected
    let g:test_pass += 1
    echo '  ✅ PASS: ' . a:msg
  else
    let g:test_fail += 1
    echo '  ❌ FAIL: ' . a:msg . ' (got: ' . string(a:got) . ', expected: ' . string(a:expected) . ')'
  endif
endfunction

function! s:assert_near(got, expected, tolerance, msg)
  let l:diff = abs(a:got - a:expected)
  if l:diff <= a:tolerance
    let g:test_pass += 1
    echo '  ✅ PASS: ' . a:msg
  else
    let g:test_fail += 1
    echo '  ❌ FAIL: ' . a:msg . ' (got: ' . a:got . ', expected ~' . a:expected . ')'
  endif
endfunction

function! s:skip(msg)
  let g:test_skip += 1
  echo '  ⏭️  SKIP: ' . a:msg
endfunction

function! s:section(name)
  echo ''
  echo '─── ' . a:name . ' ───'
endfunction

function! s:summary()
  echo ''
  echo '═══════════════════════════════════════'
  echo '  Results: ' . (g:test_fail == 0 ? '✅ ALL PASSED' : '❌ SOME FAILED')
  echo '  Passed:  ' . g:test_pass
  echo '  Failed:  ' . g:test_fail
  echo '  Skipped: ' . g:test_skip
  echo '═══════════════════════════════════════'
  if g:test_fail > 0
    cquit
  endif
  qall!
endfunction
