" test_runner.vim - Shared test framework for kbrate unit tests
" Usage: nvim --headless -S tests/test_runner.vim -c 'source tests/test_core.vim'
"
" Helpers are global functions (KBTest* prefix) so they can be shared across
" any test file that is sourced separately. Script-local (s:) functions are
" scoped to the file that defines them and cannot be called cross-file, which
" is why the original s:assert / s:section helpers failed with E117.
"
" vim: set ft=vim ts=2 sw=2 :

" ---------- Counters ----------

let g:test_pass = 0
let g:test_fail = 0
let g:test_skip = 0

" ---------- Assertions ----------

function! KBTestAssert(condition, msg)
  if a:condition
    let g:test_pass += 1
    echo '  ✅ PASS: ' . a:msg
  else
    let g:test_fail += 1
    echo '  ❌ FAIL: ' . a:msg
  endif
endfunction

function! KBTestAssertEq(got, expected, msg)
  if a:got ==# a:expected
    let g:test_pass += 1
    echo '  ✅ PASS: ' . a:msg
  else
    let g:test_fail += 1
    echo '  ❌ FAIL: ' . a:msg . ' (got: ' . string(a:got) . ', expected: ' . string(a:expected) . ')'
  endif
endfunction

function! KBTestAssertNear(got, expected, tolerance, msg)
  let l:diff = abs(a:got - a:expected)
  if l:diff <= a:tolerance
    let g:test_pass += 1
    echo '  ✅ PASS: ' . a:msg
  else
    let g:test_fail += 1
    echo '  ❌ FAIL: ' . a:msg . ' (got: ' . a:got . ', expected ~' . a:expected . ')'
  endif
endfunction

function! KBTestSkip(msg)
  let g:test_skip += 1
  echo '  ⏭️  SKIP: ' . a:msg
endfunction

function! KBTestSection(name)
  echo ''
  echo '─── ' . a:name . ' ───'
endfunction

" ---------- Summary ----------

" Stop pending timers (e.g. the plugin's 5-minute save timer) so headless runs
" exit cleanly, print the summary, and quit with the right exit code.
function! KBTestSummary()
  if exists('*timer_stopall')
    call timer_stopall()
  endif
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
