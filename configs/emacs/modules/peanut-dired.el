;;; -*- lexical-binding: t; -*-
;;; Dired file manager and prot-dired.el extras
(use-package dired
  :ensure nil
  :custom
  (dired-recursive-copies 'always)
  (dired-recursive-deletes 'always)
  (delete-by-moving-to-trash t)
  (dired-listing-switches
        "-AGFhlv --group-directories-first --time-style=long-iso")
  (dired-dwim-target t)
  (dired-auto-revert-buffer #'dired-directory-changed-p) ; also see `dired-do-revert-buffer'
  (dired-make-directory-clickable t) ; Emacs 29.1
  (dired-free-space nil) ; Emacs 29.1
  (dired-mouse-drag-files t) ; Emacs 29.1
  :hook
  (dired-mode . dired-hide-details-mode)
  (dired-mode . hl-line-mode))

(use-package dired-aux
  :ensure nil
  :custom
  (dired-isearch-filenames 'dwim)
  (dired-create-destination-dirs 'ask) ; Emacs 27
  (dired-vc-rename-file t)             ; Emacs 27
  (dired-do-revert-buffer (lambda (dir) (not (file-remote-p dir)))) ; Emacs 28
  (dired-create-destination-dirs-on-trailing-dirsep t) ; Emacs 29
  :bind
  (:map dired-mode-map
       ("C-+" . dired-create-empty-file)))

(use-package dired-x
  :ensure nil
  :custom
  (dired-clean-up-buffers-too t)
  (dired-clean-confirm-killing-deleted-buffers t)
  (dired-x-hands-off-my-keys t)    ; easier to show the keys I use
  (dired-bind-man nil)
  (dired-bind-info nil)
  :bind
  (:map dired-mode-map
        ("I" . dired-do-info)))

(use-package dired-subtree
  :custom
  (dired-subtree-use-backgrounds nil)
  :bind
  (:map dired-mode-map
        (("<tab>" . dired-subtree-toggle)
         ("<backtab>" . dired-subtree-remove))))

(use-package dired-hide-dotfiles
  :custom
  (dired-hide-dotfiles-verbose nil)
  :hook
  (dired-mode . dired-hide-dotfiles-mode)
  :config
  (with-eval-after-load 'evil-collection
    (evil-collection-define-key 'normal 'dired-mode-map
      "H" 'dired-hide-dotfiles-mode)))

(use-package all-the-icons-dired
  :hook
  (dired-mode . all-the-icons-dired-mode))

(provide 'peanut-dired)
