# Stage 2 independent disproof

Reviewed `a8898ade61cdfcf386af95ff1b7cc7b52a86842f` on Debian 13, Emacs 30.1, Org 9.7.11. All 13 unchanged source-loaded ERT tests passed. The three audit findings yielded two survivors and one rejection. The separate CI estimate is outside these counts.

## F1 (survived) Newline and literal percent filenames collide

`org-ffap.el:68-93,131-162`

I created two readable sibling files named "a\nb" (actual LF) and "a%0Ab". With org-ffap-mode enabled, I used kill-ring-save on the first character of each, yanked into separate example blocks in file-backed Org buffers and followed each first header with org-open-at-point. Both relative links had path a%0Ab::1. Both absolute links added the same directory. All four opened the literal percent file.

The generator escapes LF only for names containing LF. The reader prefers the readable literal path. Tests at lines 26-41 and 71-99 cover each behavior separately. Distinguish newly generated targets and test both files together. Decoding first would break existing literal links. Old identical strings cannot recover their intended target.

## F2 (disproved) Fixture reuse does not clear the cleanup threshold

`test/org-ffap-tests.el:101-200,207-223`

The four dynamic bindings recur, but each isolates live global state. The first case needs a real file, window restoration, reversed narrowed copy and cleanup. The second exercises repeated enable and explicit advice removal. The third needs a specific kill order and replacement cycle.

The existing tracking macro and synthetic copy helper could shorten setup, but neither removes a redundant test or copy operation. The macro also appears after these tests and would need earlier definition for reliable expansion. No correctness or deterministic runtime gain justifies this refactor.

## F3 (survived) Avoid a second absolute line scan for short late selections

`org-ffap.el:118-129`

The two absolute lookups repeat the prefix scan. I compared them with one absolute lookup at the lower bound plus the relative line at max(beg,end) - 1 minus one, narrowed between those positions. With save-excursion around save-restriction, all 990 ordered nonempty ranges across all nonempty restrictions of "x\n<U+03B1>\n\nb\nz\n" matched and retained point at the original restriction end and both bounds. This includes reversed, single-character and newline-ending copies.

The bare Stage 1 narrowing moved point from 15 to 8 for bounds 5 and 9 in "one\ntwo\nthree\n". Preserve point and narrowing around the calculation after the copy callback. Preserve the callback result, kill-ring guards and absolute inclusive line metadata consumed by org-ffap--insert-source-links.

Repeated the 10wh.md million-line workload with reversed bounds (point-max and point-max minus 203), alternating AB and BA for 12 pairs, starting AB. Each arm calculated five ranges and checked (999990 1000000). B includes point restoration. Paired geometric mean 2.020355x, lower endpoint of the same two-sided 95% log t interval 1.992353x. This measures endpoint calculation only. No claim for typical buffers or total copy time. Raw paired seconds are in `disproof.json`.

## CI and compatibility

Disproved as a measured saving. The seven-version matrix runs make check on pushes and pull requests. The 7.95 runner-second projection assumes all seven stale ERT steps can be skipped at one local rate. There is no observed overlap or hosted timing. Keep both triggers and the matching action pins. No workflow lock update is needed.

Keep both org-ffap and org-src-ffap features, the org-ffap group, global org-ffap-mode command and variable, and all defaults and types for org-ffap-begin-header, org-ffap-end-header, org-ffap-enable-env-alist and org-ffap-relative-links. Keep kill-ring-save, yank and yank-pop advice behavior and mode-independent ffap registration for local and external lines and named blocks. Preserve relative project moves, legacy escapes and literal precedence.

No child sleeps, timeout victims or cancellation fixtures occur in the source or tests. No veto applies.
