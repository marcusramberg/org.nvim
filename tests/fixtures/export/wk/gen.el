;;; gen.el --- the .txt files of this directory, written by ox-wk  -*- lexical-binding: nil; -*-
;;
;; OX_WK_DIR=~/src/ox-wk.el emacs --batch -Q -l gen.el
;;
;; Run it from this directory. Each FILE.org is exported as
;; ox-wk-export-to-wiki does, to FILE.txt in the dokuwiki style and to
;; FILE-creole.txt with ox-wk-style set to creole.
(add-to-list 'load-path (getenv "OX_WK_DIR"))
(require 'ox-wk)
(setq make-backup-files nil)
(defun gen (file out)
  (with-current-buffer (find-file-noselect file)
    (org-export-to-file 'wk out)
    (kill-buffer)))
(dolist (name '("elements" "low"))
  (gen (concat name ".org") (concat name ".txt"))
  (let ((ox-wk-style 'creole))
    (gen (concat name ".org") (concat name "-creole.txt"))))
(princ (format "org %s, emacs %s\n" (org-version) emacs-version))
