;;; org-ffap-tests.el --- Org FFAP regression tests  -*- lexical-binding: t; -*-

(require 'ert)
(require 'org-ffap)

(ert-deftest org-ffap-test-follow-local-block ()
  (with-temp-buffer
    (org-mode)
    (insert "[[ffap:::hello][Jump]]\n\n* Heading\n"
            "#+name: hello\n#+begin_src emacs-lisp\n(message \"hi\")\n#+end_src\n")
    (goto-char (point-min))
    (org-open-at-point)
    (should (looking-at "#\\+begin_src"))
    (org-mark-ring-goto)
    (should (= (point) (point-min)))))

(ert-deftest org-ffap-test-follow-external-block ()
  (let ((file (make-temp-file "org-ffap " nil ".org" "#+name: hello\n#+begin_src text\nhi\n#+end_src\n")))
    (unwind-protect
        (save-window-excursion
          (with-temp-buffer
            (org-mode)
            (setq default-directory (file-name-directory file))
            (insert (format "[[ffap:%s::hello]]" (file-name-nondirectory file)))
            (goto-char (point-min))
            (org-open-at-point)
            (with-current-buffer (window-buffer)
              (should (equal buffer-file-name file))
              (should (looking-at "#\\+begin_src")))))
      (when (get-file-buffer file)
        (kill-buffer (get-file-buffer file)))
      (delete-file file))))

(ert-deftest org-ffap-test-missing-block-preserves-position ()
  (with-temp-buffer
    (org-mode)
    (insert "[[ffap:::missing][Jump]]\n\n#+name: missing\n#+begin_example\nhi\n#+end_example\n")
    (goto-char (point-min))
    (let ((origin (point))
          (buffer (current-buffer)))
      (should-error (org-open-at-point) :type 'user-error)
      (should (= (point) origin))
      (should (eq (current-buffer) buffer)))))

(ert-deftest org-ffap-test-follow-percent-escaped-file ()
  (let* ((file (make-temp-file "org-ffap [日本] " nil ".txt" "one\ntwo\n"))
         (encoded (url-hexify-string (file-name-nondirectory file)))
         (literal (expand-file-name encoded (file-name-directory file))))
    (unwind-protect
        (save-window-excursion
          (with-temp-buffer
            (org-mode)
            (setq default-directory (file-name-directory file))
            (save-current-buffer
              (insert (format "[[ffap:./%s::2]]" encoded))
              (goto-char (point-min))
              (org-open-at-point)
              (with-current-buffer (window-buffer)
                (should (equal buffer-file-name file))
                (should (looking-at "two"))))
            (write-region "first\nliteral\n" nil literal nil 'silent)
            (erase-buffer)
            (insert (org-ffap--line-link "Source" literal 2))
            (goto-char (point-min))
            (org-open-at-point)
            (with-current-buffer (window-buffer)
              (should (equal buffer-file-name literal))
              (should (looking-at "literal")))))
      (dolist (path (list file literal))
        (when (get-file-buffer path)
          (kill-buffer (get-file-buffer path)))
        (when (file-exists-p path)
          (delete-file path))))))

(ert-deftest org-ffap-test-copy-yank-and-follow ()
  (let ((file (make-temp-file "org-ffap [source] " nil ".txt" "one\ntwo\nthree\nfour\n"))
        (kill-ring nil)
        (kill-ring-yank-pointer nil)
        (interprogram-cut-function nil)
        (interprogram-paste-function nil))
    (unwind-protect
        (save-window-excursion
          (org-ffap-mode 1)
          (with-current-buffer (find-file-noselect file)
            (narrow-to-region 5 (point-max))
            (kill-ring-save 15 5)
            (widen))
          (with-temp-buffer
            (org-mode)
            (insert "#+name: snippet\n#+begin_src text\n\n#+end_src\n")
            (goto-char (point-min))
            (forward-line 2)
            (yank)
            (should (equal (buffer-substring-no-properties (mark) (point)) "two\nthree\n"))
            (goto-char (point-min))
            (should (string-suffix-p "::2" (org-element-property :path (org-element-context))))
            (forward-line 1)
            (should (string-suffix-p "::3" (org-element-property :path (org-element-context))))
            (org-open-at-point)
            (with-current-buffer (window-buffer)
              (should (equal buffer-file-name file))
              (should (looking-at "three")))))
      (org-ffap-mode -1)
      (when (get-file-buffer file)
        (kill-buffer (get-file-buffer file)))
      (delete-file file))))

(ert-deftest org-ffap-test-disabled-and-untracked-yanks ()
  (let ((kill-ring nil)
        (kill-ring-yank-pointer nil)
        (interprogram-cut-function nil)
        (interprogram-paste-function nil)
        (snippet "#+begin_example\n\n#+end_example\n"))
    (unwind-protect
        (progn
          (org-ffap-mode 1)
          (org-ffap-mode 1)
          (with-temp-buffer
            (setq buffer-file-name "/tmp/example.txt")
            (insert "tracked")
            (kill-ring-save (point-min) (point-max)))
          (with-temp-buffer
            (org-mode)
            (insert snippet)
            (goto-char (point-min))
            (forward-line 1)
            (kill-new "untracked")
            (yank)
            (should (equal (buffer-string) "#+begin_example\nuntracked\n#+end_example\n"))
            (erase-buffer)
            (org-ffap-mode -1)
            (should-not (advice-member-p #'org-ffap--copy 'kill-ring-save))
            (should-not (advice-member-p #'org-ffap--yank 'yank))
            (should-not (advice-member-p #'org-ffap--yank-pop 'yank-pop))
            (insert snippet)
            (goto-char (point-min))
            (forward-line 1)
            (yank 2)
            (should (equal (buffer-string) "#+begin_example\ntracked\n#+end_example\n"))))
      (org-ffap-mode -1))))

(ert-deftest org-ffap-test-yank-pop-updates-links ()
  (let ((kill-ring nil)
        (kill-ring-yank-pointer nil)
        (interprogram-cut-function nil)
        (interprogram-paste-function nil))
    (unwind-protect
        (progn
          (org-ffap-mode 1)
          (kill-new "untracked")
          (dolist (name '("older" "newer"))
            (with-temp-buffer
              (setq buffer-file-name (format "/tmp/%s.txt" name))
              (insert name)
              (kill-ring-save (point-min) (point-max))))
          (with-temp-buffer
            (org-mode)
            (insert "#+begin_example\n\n#+end_example\n")
            (goto-char (point-min))
            (forward-line 1)
            (yank)
            (let ((last-command 'yank))
              (dolist (name '("newer" "older" "untracked" "newer"))
                (let ((body (format "#+begin_example\n%s\n#+end_example\n" name))
                      (file (format "/tmp/%s.txt" name)))
                  (should (equal (buffer-string)
                                 (if (equal name "untracked")
                                     body
                                   (concat
                                    (org-ffap--line-link org-ffap-begin-header file 1) "\n"
                                    (org-ffap--line-link org-ffap-end-header file 1) "\n"
                                    body)))))
                (yank-pop 1)))))
      (org-ffap-mode -1))))

(ert-deftest org-ffap-test-custom-types ()
  (should (eq (get 'org-ffap-begin-header 'custom-type) 'string))
  (should (eq (get 'org-ffap-end-header 'custom-type) 'string))
  (should (equal (get 'org-ffap-enable-env-alist 'custom-type) '(repeat symbol))))

;;; org-ffap-tests.el ends here
