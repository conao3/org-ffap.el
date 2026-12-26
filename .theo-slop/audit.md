# Stage 1 audit

Full review of org-ffap.el:1-234 and test/org-ffap-tests.el:1-329. All 13 ERT tests pass in each of ten processes. No deletion is proposed before independent verification.

## F1 A newline link can open the wrong file

`org-ffap.el:68-79,131-142` (bug)

In one directory create `"a\nb"` (a real LF) containing `"newline"` and `"a%0Ab"` containing `"literal"`. In an Org buffer there, insert `(org-ffap--line-link "Source" "a\nb" 1)` and run org-open-at-point on the link. Emacs 30.1 opens `"literal"`. Both names generate `[[ffap:a%0Ab::1][Source a%0Ab:1]]`. The literal path wins before decoding.

Test both links together. Preserve literal precedence for legacy links (tests 71-99). New links need an unambiguous representation for colliding names.

## F2 Three tests repeat the tracking fixture

`test/org-ffap-tests.el:101-200,207-223` (duplicated logic)

The copy, disabled-mode and yank-pop tests each bind the same four kill-ring and clipboard variables and unwind mode state. org-ffap-test-with-tracking provides that setup. Lines 144-147 and 178-181 also repeat org-ffap-test-copy-snippet.

Keep the second mode enable, explicit disable assertions, file cleanup and narrowed real-file copy. Only the shared setup and synthetic copies are candidates for reuse.

## F3 Both endpoint lookups scan the same buffer prefix

`org-ffap.el:127-128` (duplicated logic)

Each absolute line lookup counts from the start through at least the first copied character. See 10wh.md for paired measurements.

Compare the first absolute line plus the line offset to the last included character. Verify reversed bounds, narrowing, single characters and trailing newlines before adoption.

## Checks without findings

- **Tests that cannot fail**. All 13 have observable assertions. Even the custom-type checks can fail if the declared types change.
- **Redundant wrappers**. The yank adapter supplies point and matches the advice signature. The yank-pop adapter handles replacement and fallback.
- **Comments repeating code**. The inline notes explain delimiter selection, escaping and block boundaries.
- **Dead legacy paths**. Tests at lines 71-99 exercise percent decoding and literal precedence. The org-src-ffap feature is externally observable and has no evidence of disuse sufficient for removal.
- **Fixed sleeps**. No sleep or timeout fixtures in either file.
