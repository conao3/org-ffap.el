<p align="center"><img src="docs/assets/banner.png" alt="org-ffap.el: Record the file and line numbers of code you paste into Org mode" width="880"></p>
<p align="center"><strong>Record the file and line numbers of code you paste into Org mode</strong></p>
<p align="center"><a href="https://elispore.conao3.com/?q=repo:conao3/org-ffap.el"><img src="https://img.shields.io/static/v1?label=elispore&message=org-ffap.el&color=c96442" alt="Elispore"></a> <a href="https://github.com/conao3/org-ffap.el/stargazers"><img src="https://img.shields.io/github/stars/conao3/org-ffap.el?style=flat" alt="GitHub stars"></a></p>
<p align="center"><a href="#installation">Install</a> | <a href="#usage">Usage</a> | <a href="#configuration">Configuration</a> | <a href="#license">License</a></p>
<h1>org-ffap.el</h1>

Pasting code snippets into Org mode notes strips away their origin, making it hard to trace excerpts back to source files later. `org-ffap.el` records `ffap:` file and line-number headers automatically whenever you yank code copied with `M-w` into Org `src` or `example` blocks.

Package `org-ffap` (v0.1.0) requires Emacs 26.1+ and Org 9.1+.

## Installation

`org-ffap.el` is installed from GitHub rather than MELPA.

On Emacs 29+:

```emacs-lisp
(package-vc-install "https://github.com/conao3/org-ffap.el")
```

Or clone the repository and add it to `load-path`:

```emacs-lisp
(add-to-list 'load-path "/path/to/org-ffap.el")
(require 'org-ffap)
(add-hook 'org-mode-hook #'org-ffap-mode)
```

## Usage

Enable `org-ffap-mode` in Org buffers. Copy a region from any file buffer with `M-w`, then yank it inside a `#+begin_src` or `#+begin_example` block. `org-ffap-mode` inserts `#+source-bgn:` and `#+source-end:` links above the block:

```org
#+source-bgn: [[ffap:src/app.el::12]]
#+source-end: [[ffap:src/app.el::24]]
#+begin_src emacs-lisp
(defun example ()
  t)
#+end_src
```

- Press `C-c C-o` on a `ffap:` link to jump directly to the recorded file and line number.
- Press `M-y` after yanking to cycle the kill ring and update the `#+source-bgn:` / `#+source-end:` links to match.
- Link to named Org blocks with `[[ffap:FILE::NAME]]`.

## Configuration

| Variable | Description |
| --- | --- |
| `org-ffap-begin-header` | Keyword inserted for the starting line link (`#+source-bgn:` by default) |
| `org-ffap-end-header` | Keyword inserted for the ending line link (`#+source-end:` by default) |
| `org-ffap-enable-env-alist` | Org block environments where source headers are inserted |
| `org-ffap-relative-links` | Store file paths relative to the current Org file when non-nil |

## License

Licensed under the GNU General Public License v3.0 (GPL-3.0).
