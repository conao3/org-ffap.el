<p align="center"><img src="docs/assets/banner.png" alt="org-ffap.el: Record the file and line numbers of code you paste into Org mode" width="880"></p>
<p align="center"><strong>Record the file and line numbers of code you paste into Org mode</strong></p>
<p align="center"><a href="https://elispore.conao3.com/?q=repo:conao3/org-ffap.el"><img src="https://img.shields.io/static/v1?label=elispore&message=org-ffap.el&color=c96442" alt="Elispore"></a> <a href="https://github.com/conao3/org-ffap.el/stargazers"><img src="https://img.shields.io/github/stars/conao3/org-ffap.el?style=flat" alt="GitHub stars"></a></p>
<p align="center"><a href="#installation">Install</a> | <a href="#usage">Usage</a> | <a href="#configuration">Configuration</a> | <a href="#license">License</a></p>
<h1>org-ffap.el</h1>

Track source file origins for code snippets in Org mode.

## Overview

org-ffap automatically records the file path and line numbers when you paste code into Org mode source blocks. This makes it easy to trace where code snippets originated from, enabling quick navigation back to the original source.

## Features

- Automatically captures file path and line numbers when copying code
- Inserts source location headers when pasting into Org source blocks
- Works with `src-block` and `example-block` environments
- Configurable header format

## Installation

### Manual

Clone the repository and add it to your load path:

```elisp
(add-to-list 'load-path "/path/to/org-ffap.el")
(require 'org-ffap)
(org-ffap-mode 1)
```

### use-package

```elisp
(use-package org-ffap
  :load-path "/path/to/org-ffap.el"
  :config
  (org-ffap-mode 1))
```

## Usage

With `org-ffap-mode` enabled:

1. Copy code from any file using `kill-ring-save` (M-w)
2. Navigate to an Org mode buffer
3. Put the cursor in the body of a source or example block, between its opening and closing lines
4. Yank with `yank` (C-y)

The package inserts two links above the block. Use `C-c C-o` on either link to open the corresponding line in the original file.
Use `M-y` to replace the pasted text and update its source links.

```org
[[ffap:/path/to/file.el::10][#+source-bgn: /path/to/file.el:10]]
[[ffap:/path/to/file.el::25][#+source-end: /path/to/file.el:25]]
#+begin_src elisp
(your copied code here)
#+end_src
```

Link directly to a named Org source block with `[[ffap:::greeting]]`
in the same buffer or `[[ffap:examples.org::greeting]]` in another file.
The target block must have a `#+name: greeting` line. A missing block
reports an error at the original link.

Use `M-x org-ffap-mode` to toggle source tracking. Existing links can be
followed whenever the package is loaded.

## Configuration

### Custom Headers

Modify the header format:

```elisp
(setq org-ffap-begin-header "#+source-bgn:")
(setq org-ffap-end-header "#+source-end:")
```

### Relative paths

Set `org-ffap-relative-links` to `t` to keep source links portable when you
move an Org note and its source files together. Paths are relative to the
Org buffer's default directory, normally the directory containing the note.
The default is to use absolute paths; buffers that don't visit a file also
keep absolute paths.

### Supported Environments

Control which block types trigger source tracking:

```elisp
(setq org-ffap-enable-env-alist '(src-block example-block))
```

## Requirements

- Emacs 26.1 or later
- Org 9.1 or later

Run `make check` with Emacs and Keg on your PATH to lint, build, and test.

## License

GPL-3.0

## Author

Naoya Yamashita
