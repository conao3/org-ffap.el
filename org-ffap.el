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

(defvar org-ffap--sources (make-hash-table :test 'eq :weakness 'key)
  "Map copied kill ring strings to their source file and line range.")

(defun org-ffap--follow (path &optional _arg)
  "Follow PATH to a file line or a named Org source block."
  (unless (string-match "\\`\\(.*\\)::\\(.+\\)\\'" path)
    (user-error "Expected an ffap link of the form FILE::LINE or FILE::NAME"))
  (let* ((file (match-string 1 path))
         (target (match-string 2 path))
         (line (and (string-match-p "\\`[1-9][0-9]*\\'" target)
                    (string-to-number target)))
         (buffer (if (equal file "")
                     (current-buffer)
                   (unless (and (file-readable-p file)
                                (not (file-directory-p file)))
                     (user-error "Cannot read source file: %s" file))
                   (find-file-noselect file)))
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
        (puthash (car kill-ring)
                 (list file
                       (line-number-at-pos (min beg end) t)
                       (line-number-at-pos (1- (max beg end)) t))
                 org-ffap--sources)))))

(defun org-ffap--line-link (label file line)
  "Make an Org link labeled LABEL for FILE at LINE."
  (with-no-warnings
    (org-make-link-string (format "ffap:%s::%d" file line)
                          (format "%s %s:%d" label file line))))

(defun org-ffap--yank (yank &optional arg)
  "Call YANK with ARG and insert links above an eligible Org element."
  (let* ((element (and (derived-mode-p 'org-mode) (org-element-at-point)))
         (begin (and (memq (org-element-type element)
                           org-ffap-enable-env-alist)
                     (org-element-property :begin element))))
    (prog1 (funcall yank arg)
      (when begin
        (pcase (gethash (car kill-ring-yank-pointer) org-ffap--sources)
          (`(,file ,first-line ,last-line)
           (save-excursion
             (goto-char begin)
             (let ((start (point-marker))
                   (undo yank-undo-function))
               (insert (org-ffap--line-link org-ffap-begin-header file first-line)
                       "\n"
                       (org-ffap--line-link org-ffap-end-header file last-line)
                       "\n")
               (let ((end (point-marker)))
                 (setq yank-undo-function
                       (lambda (beg finish)
                         (funcall (or undo #'delete-region) beg finish)
                         (delete-region start end))))))))))))

;;;###autoload
(define-minor-mode org-ffap-mode
  "Record source links when yanking file snippets into Org blocks."
  :global t
  :group 'org-ffap
  (if org-ffap-mode
      (progn
        (advice-add 'kill-ring-save :around #'org-ffap--copy)
        (advice-add 'yank :around #'org-ffap--yank))
    (advice-remove 'kill-ring-save #'org-ffap--copy)
    (advice-remove 'yank #'org-ffap--yank)
    (clrhash org-ffap--sources)))

(org-link-set-parameters "ffap" :follow #'org-ffap--follow)

(provide 'org-src-ffap)
(provide 'org-ffap)
;;; org-ffap.el ends here
