;;; org-ffap.el --- Follow Org source locations  -*- lexical-binding: t; -*-

;; Copyright (C) 2018  Naoya Yamashita

;; Author: Naoya Yamashita <conao3@gmail.com>
;; Keywords: outlines
;; Version: 0.1.0
;; Package-Requires: ((emacs "26.1") (org "9.1"))
;; URL: https://github.com/conao3/org-ffap.el

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;; Commentary:

;; Enable `org-ffap-mode' to record where snippets copied with
;; `kill-ring-save' came from when yanking them into Org source or
;; example blocks.  Follow the generated links with \[org-open-at-point].
;; To link to a named Org source block, use [[ffap:FILE::NAME]] or,
;; within the same buffer, [[ffap:::NAME]].

;;; Code:

(require 'org)
(require 'org-element)
(require 'ob-core)
(require 'url-util)

(defgroup org-ffap nil
  "Follow source locations in Org."
  :group 'org)

(defcustom org-ffap-begin-header "#+source-bgn:"
  "Label for the link to the first copied line."
  :type 'string
  :group 'org-ffap)

(defcustom org-ffap-end-header "#+source-end:"
  "Label for the link to the last copied line."
  :type 'string
  :group 'org-ffap)

(defcustom org-ffap-enable-env-alist '(src-block example-block)
  "Org element types in which yanking records the source location."
  :type '(repeat symbol)
  :group 'org-ffap)

(defcustom org-ffap-relative-links nil
  "Whether generated links in file-backed Org buffers use relative paths.
Paths are relative to the destination buffer's \`default-directory'.
Keep absolute paths in buffers that do not visit a file."
  :type 'boolean
  :group 'org-ffap)

(defvar org-ffap--sources (make-hash-table :test 'eq :weakness 'key)
  "Map copied kill ring strings to their source file and line range.")

(defun org-ffap--source-file (file)
  "Open FILE, accepting the percent escapes used by older Org links.
A trailing slash marks an escaped name from `org-ffap--line-link'."
  (let ((decoded (when (string-match-p "%[[:xdigit:]][[:xdigit:]]" file)
                   (decode-coding-string
                    (url-unhex-string
                     (encode-coding-string (directory-file-name file) 'utf-8) t)
                    'utf-8-unix))))
    (cond
     ((and (file-readable-p file) (not (file-directory-p file)))
      (find-file-noselect file))
     ((and decoded (file-readable-p decoded) (not (file-directory-p decoded)))
      (find-file-noselect decoded))
     (t (user-error "Cannot read source file: %s" file)))))

(defun org-ffap--follow (path &optional _arg)
  "Follow PATH to a file line or a named Org source block."
  ;; A leading separator leaves the entire local block name intact.
  (unless (or (string-match "\\`\\(\\)::\\(.+\\)\\'" path)
              (string-match "\\`\\(.*\\)::\\(.+\\)\\'" path))
    (user-error "Expected an ffap link of the form FILE::LINE or FILE::NAME"))
  (let* ((file (match-string 1 path))
         (target (match-string 2 path))
         (line (and (string-match-p "\\`[1-9][0-9]*\\'" target)
                    (string-to-number target)))
         (buffer (if (equal file "")
                     (current-buffer)
                   (org-ffap--source-file file)))
         (destination
          (with-current-buffer buffer
            (org-with-wide-buffer
             (cond
              (line
               (goto-char (point-min))
               (when (and (= (forward-line (1- line)) 0)
                          (or (= line 1) (< (point) (point-max))))
                 (point)))
              ((derived-mode-p 'org-mode)
               (org-babel-find-named-block target)))))))
    (unless destination
      (if line
          (user-error "Source line %d not found" line)
        (user-error "Source block %s not found" target)))
    (org-mark-ring-push)
    (unless (eq buffer (current-buffer))
      (switch-to-buffer buffer))
    (unless (<= (point-min) destination (point-max))
      (widen))
    (goto-char destination)
    (when (derived-mode-p 'org-mode)
      (org-reveal))))

(defun org-ffap--copy (copy beg end &optional region)
  "Call COPY with BEG, END and REGION and record the copied location."
  (let ((previous (car kill-ring))
        (file buffer-file-name))
    (prog1 (funcall copy beg end region)
      (when (and file beg end (/= beg end)
                 (car kill-ring) (not (eq previous (car kill-ring))))
        (let* ((first (min beg end))
               (last (1- (max beg end)))
               (first-line (line-number-at-pos first t))
               ;; Count from FIRST to avoid scanning the preceding text again.
               (last-line (save-excursion
                            (save-restriction
                              (narrow-to-region first last)
                              (+ first-line -1 (line-number-at-pos last))))))
          (puthash (car kill-ring) (list file first-line last-line)
                   org-ffap--sources))))))

(defun org-ffap--line-link (label file line)
  "Make an Org link labeled LABEL for FILE at LINE."
  (when (string-prefix-p "::" file)
    (setq file (concat "./" file)))
  ;; Org folds line breaks in link paths into spaces.  Preserve literal
  ;; percent escapes when using the legacy decoding fallback.  A regular
  ;; file cannot be opened with a trailing slash, so adding one keeps the
  ;; escaped name from matching a file literally named "a%0Ab".
  (when (string-match-p "\n" file)
    (setq file (concat (replace-regexp-in-string
                        "\n" "%0A" (replace-regexp-in-string "%" "%25" file))
                       "/")))
  (with-no-warnings
    (org-make-link-string (format "ffap:%s::%d" file line)
                          (format "%s %s:%d" label file line))))

(defun org-ffap--insert-source-links (position)
  "Insert source links for the current kill ring entry at POSITION."
  (pcase (gethash (car kill-ring-yank-pointer) org-ffap--sources)
    (`(,file ,first-line ,last-line)
     (save-excursion
       (goto-char position)
       (let ((line-beginning (line-beginning-position)))
         (skip-chars-forward " \t")
         (let* ((padding (if (= line-beginning position)
                             (buffer-substring-no-properties position (point))
                           (make-string (current-column) ?\s)))
                (start (point-marker))
                (undo yank-undo-function)
                (path (if (and org-ffap-relative-links buffer-file-name)
                          (file-relative-name file default-directory)
                        file)))
           (insert (org-ffap--line-link org-ffap-begin-header path first-line)
                   "\n" padding
                   (org-ffap--line-link org-ffap-end-header path last-line)
                   "\n" padding)
           (let ((end (point-marker)))
             (setq yank-undo-function
                   (lambda (beg finish)
                     (funcall (or undo #'delete-region) beg finish)
                     (delete-region start end))))))))))

(defun org-ffap--block-body-p (element position)
  "Return non-nil if POSITION is in the body of source or example ELEMENT."
  (save-excursion
    (let ((opening (org-element-property :post-affiliated element))
          (end (org-element-property :end element)))
      (goto-char opening)
      (let ((body-start (line-beginning-position 2)))
        (when (<= body-start position)
          ;; The element ends after any trailing blank lines.  Start on the
          ;; last character it owns, also when the closing line has no newline.
          (goto-char (1- end))
          (beginning-of-line)
          (while (and (> (point) opening) (looking-at-p "[ \t\r]*$"))
            (forward-line -1))
          (< position (point)))))))

(defun org-ffap--yank-at (yank arg position)
  "Call YANK with ARG and link the eligible Org element at POSITION."
  (let ((begin (when (derived-mode-p 'org-mode)
                 (save-excursion
                   (goto-char position)
                   (let ((element (org-element-at-point)))
                     (when (and (memq (org-element-type element)
                                      org-ffap-enable-env-alist)
                                (or (not (memq (org-element-type element)
                                               '(src-block example-block)))
                                    (org-ffap--block-body-p element position)))
                       (copy-marker (org-element-property :begin element))))))))
    (unwind-protect
        (prog1 (funcall yank arg)
          (when begin
            (org-ffap--insert-source-links begin)))
      (when begin
        (set-marker begin nil)))))

(defun org-ffap--yank (yank &optional arg)
  "Call YANK with ARG and record the pasted source."
  (org-ffap--yank-at yank arg (point)))

(defun org-ffap--yank-pop (yank-pop &optional arg)
  "Call YANK-POP with ARG and update links when replacing a yank."
  (if (and (eq last-command 'yank) (mark t))
      (org-ffap--yank-at yank-pop arg (min (point) (mark t)))
    (funcall yank-pop arg)))

;;;###autoload
(define-minor-mode org-ffap-mode
  "Record source links when yanking file snippets into Org blocks."
  :global t
  :group 'org-ffap
  (if org-ffap-mode
      (progn
        (advice-add 'kill-ring-save :around #'org-ffap--copy)
        (advice-add 'yank :around #'org-ffap--yank)
        (advice-add 'yank-pop :around #'org-ffap--yank-pop))
    (advice-remove 'kill-ring-save #'org-ffap--copy)
    (advice-remove 'yank #'org-ffap--yank)
    (advice-remove 'yank-pop #'org-ffap--yank-pop)
    (clrhash org-ffap--sources)))

(org-link-set-parameters "ffap" :follow #'org-ffap--follow)

(provide 'org-src-ffap)
(provide 'org-ffap)
;;; org-ffap.el ends here
