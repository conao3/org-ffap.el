# org-ffap.el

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
(require 'org-src-ffap)
```

### use-package

```elisp
(use-package org-src-ffap
  :load-path "/path/to/org-ffap.el")
```

## Usage

Once loaded, org-ffap works automatically:

1. Copy code from any file using `kill-ring-save` (M-w)
2. Navigate to an Org mode buffer
3. Position cursor inside a source block
4. Yank with `yank` (C-y)

The package inserts headers above the pasted content indicating the source location:

```org
#+source-bgn: /path/to/file.el:10
#+source-end: /path/to/file.el:25
#+begin_src elisp
(your copied code here)
#+end_src
```

## Configuration

### Custom Headers

Modify the header format:

```elisp
(setq org-ffap-begin-header "#+source-bgn:")
(setq org-ffap-end-header "#+source-end:")
```

### Supported Environments

Control which block types trigger source tracking:

```elisp
(setq org-ffap-enable-env-alist '(src-block example-block))
```

## Requirements

- Emacs 24.1 or later
- Org mode

## License

GPL-3.0

## Author

Naoya Yamashita
