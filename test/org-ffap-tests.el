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

(ert-deftest org-ffap-test-roundtrip-local-block-name ()
  (with-temp-buffer
    (org-mode)
    (insert "[[ffap:::build::test]]\n\n"
            "#+name: build::test\n#+begin_src text\nhi\n#+end_src\n")
    (goto-char (point-min))
    (org-open-at-point)
    (should (looking-at "#\\+begin_src"))))

(ert-deftest org-ffap-test-roundtrip-newline-file ()
  (let ((file (make-temp-file "::org-ffap%20\nsource" nil ".txt" "one\ntwo\n")))
    (unwind-protect
        (save-window-excursion
          (with-temp-buffer
            (org-mode)
            (setq default-directory (file-name-directory file))
            (insert (org-ffap--line-link "Source" (file-relative-name file) 2))
            (goto-char (point-min))
            (org-open-at-point)
            (with-current-buffer (window-buffer)
              (should (equal buffer-file-name file))
              (should (looking-at "two")))))
      (when (get-file-buffer file)
        (kill-buffer (get-file-buffer file)))
      (delete-file file))))

(ert-deftest org-ffap-test-newline-and-literal-percent-files ()
  (let* ((directory (file-name-as-directory (make-temp-file "org-ffap-" t)))
         (files (mapcar (lambda (name) (expand-file-name name directory))
                        '("a\nb" "a%0Ab"))))
    (unwind-protect
        (save-window-excursion
          (dolist (file files)
            (write-region "one\ntwo\n" nil file nil 'silent))
          (dolist (file files)
            (dolist (path (list file (file-relative-name file directory)))
              (with-temp-buffer
                (org-mode)
                (setq default-directory directory)
                (insert (org-ffap--line-link "Source" path 2))
                (goto-char (point-min))
                (save-current-buffer
                  (org-open-at-point)
                  (with-current-buffer (window-buffer)
                    (should (equal buffer-file-name file))
                    (should (looking-at "two")))))))
          ;; Links made before the trailing slash still use the fallback.
          (kill-buffer (get-file-buffer (nth 1 files)))
          (delete-file (nth 1 files))
          (with-current-buffer (org-ffap--source-file (nth 1 files))
            (should (equal buffer-file-name (car files)))))
      (dolist (file files)
        (when (get-file-buffer file)
          (kill-buffer (get-file-buffer file))))
      (delete-directory directory t))))

(ert-deftest org-ffap-test-copy-records-absolute-lines ()
  (let ((text "x\nα\n\nb\nz\n")
        (org-ffap--sources (make-hash-table :test 'eq :weakness 'key))
        (kill-ring nil)
        (kill-ring-yank-pointer nil)
        (interprogram-cut-function nil)
        (interprogram-paste-function nil))
    (with-temp-buffer
      (setq buffer-file-name "/tmp/sample.txt")
      (insert text)
      (dotimes (i (length text))
        (dotimes (j (length text))
          (let* ((low (1+ (min i j)))
                 (high (+ 2 (max i j)))
                 (reversed (> i j))
                 (expected (list buffer-file-name
                                 (line-number-at-pos low t)
                                 (line-number-at-pos (1- high) t))))
            (save-restriction
              (narrow-to-region low (point-max))
              (goto-char (point-max))
              (should (eq (org-ffap--copy
                           (lambda (&rest _) (kill-new (string ?a)) 'copied)
                           (if reversed high low) (if reversed low high))
                          'copied))
              (should (equal (gethash (car kill-ring) org-ffap--sources) expected))
              (should (= (point) (point-max) (1+ (length text))))
              (should (= (point-min) low)))))))))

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

(defmacro org-ffap-test-with-tracking (&rest body)
  "Run BODY with tracking enabled and an isolated kill ring."
  (declare (indent 0) (debug t))
  `(let ((kill-ring nil)
         (kill-ring-yank-pointer nil)
         (interprogram-cut-function nil)
         (interprogram-paste-function nil))
     (unwind-protect
         (progn (org-ffap-mode 1) ,@body)
       (org-ffap-mode -1))))

(defun org-ffap-test-copy-snippet (file snippet)
  "Copy synthetic SNIPPET from a buffer visiting FILE."
  (with-temp-buffer
    (setq buffer-file-name file)
    (insert snippet)
    (kill-ring-save (point-min) (point-max))))

(ert-deftest org-ffap-test-yank-only-tracks-block-body ()
  (org-ffap-test-with-tracking
    (org-ffap-test-copy-snippet "/tmp/sample.txt" "code")
    (dolist (block '("src text" "example"))
      (let* ((type (car (split-string block)))
             (template (format "#+name: sample\n#+begin_%s\n\n#+end_%s\n \n" block type)))
        (dolist (line '(0 1 3 4))
          (with-temp-buffer
            (org-mode)
            (insert template)
            (goto-char (point-min))
            (forward-line line)
            (let ((expected (concat (buffer-substring (point-min) (point))
                                    "code" (buffer-substring (point) (point-max)))))
              (yank)
              (should (equal (buffer-string) expected)))))
        (with-temp-buffer
          (org-mode)
          ;; A closing delimiter without a final newline still bounds the body.
          (insert (format "#+begin_%s\n\n#+end_%s" block type))
          (goto-char (point-min))
          (forward-line 1)
          (yank)
          (should (equal (buffer-substring (mark) (point)) "code"))
          (goto-char (point-min))
          (should (eq (org-element-type (org-element-context)) 'link)))))))

(ert-deftest org-ffap-test-yank-keeps-block-in-list ()
  (org-ffap-test-with-tracking
    (kill-new "replacement")
    (org-ffap-test-copy-snippet "/tmp/sample.txt" "code")
    (with-temp-buffer
      (org-mode)
      (insert "- List item\n  #+name: snippet\n  #+begin_example\n  \n  #+end_example\n- Next item\n")
      (goto-char (point-min))
      (forward-line 3)
      (end-of-line)
      (yank)
      (save-excursion
        (goto-char (point-min))
        (forward-line 1)
        (should (looking-at-p "  \\[\\[ffap:"))
        (forward-line 1)
        (should (looking-at-p "  \\[\\[ffap:")))
      (let* ((tree (org-element-parse-buffer))
             (block (org-element-map tree 'example-block #'identity nil t)))
        (should (equal (org-element-property :name block) "snippet"))
        (should (eq (org-element-type (org-element-property :parent block)) 'item))
        (should (= (length (org-element-map tree 'plain-list #'identity)) 1)))
      (let ((last-command 'yank))
        (yank-pop 1))
      (should (equal (buffer-string)
                     "- List item\n  #+name: snippet\n  #+begin_example\n  replacement\n  #+end_example\n- Next item\n")))))

(ert-deftest org-ffap-test-relative-links-follow-after-project-moves ()
  (let* ((root (make-temp-file "org-ffap-" t))
         (project (expand-file-name "project" root))
         (moved (expand-file-name "moved" root))
         (notes (expand-file-name "notes/" project))
         (source (expand-file-name "example [sample].txt" project))
         (destination (expand-file-name "notes/notes.org" moved))
         (moved-source (expand-file-name (file-name-nondirectory source) moved))
         (org-ffap-relative-links t)
         rendered)
    (unwind-protect
        (save-window-excursion
          (make-directory notes t)
          (write-region "first\nsecond\n" nil source nil 'silent)
          (org-ffap-test-with-tracking
            (with-current-buffer (find-file-noselect source)
              (goto-char (point-min))
              (forward-line 1)
              (kill-ring-save (point) (point-max)))
            (kill-buffer (get-file-buffer source))
            (dolist (file-backed '(nil t))
              (with-temp-buffer
                (org-mode)
                (setq default-directory notes
                      buffer-file-name (when file-backed (expand-file-name "notes.org" notes)))
                (insert "#+begin_src text\n\n#+end_src\n")
                (goto-char (point-min))
                (forward-line 1)
                (yank)
                (goto-char (point-min))
                (should (equal (url-unhex-string
                                (org-element-property :path (org-element-context)))
                               (concat (if file-backed "../example [sample].txt" source) "::2")))
                (when file-backed
                  (setq rendered (buffer-string))))))
          (rename-file project moved)
          (with-temp-buffer
            (org-mode)
            (setq default-directory (file-name-directory destination)
                  buffer-file-name destination)
            (insert rendered)
            (goto-char (point-min))
            (org-open-at-point)
            (with-current-buffer (window-buffer)
              (should (equal buffer-file-name moved-source))
              (should (looking-at "second")))))
      (when (get-file-buffer moved-source)
        (kill-buffer (get-file-buffer moved-source)))
      (delete-directory root t))))

;;; org-ffap-tests.el ends here
