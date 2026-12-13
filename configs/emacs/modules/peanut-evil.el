;;; -*- lexical-binding: t; -*-
(use-package evil
  :config
  (evil-global-set-key 'motion "j" 'evil-next-visual-line)
  (evil-global-set-key 'motion "k" 'evil-previous-visual-line)
  (dolist (mode '(custom-mode
                  eshell-mode
                  term-mode))
    (add-to-list 'evil-emacs-state-modes mode))
  (when (featurep 'vertico)
    (keymap-set vertico-map "C-j" #'vertico-next)
    (keymap-set vertico-map "C-k" #'vertico-previous)
    (keymap-set vertico-map "M-h" #'vertico-directory-up))
  :custom
  (evil-want-integration t)
  (evil-want-keybinding nil)
  (evil-want-C-u-scroll t)
  (evil-want-Y-yank-to-eol t)
  (evil-want-fine-undo t)
  (evil-respect-visual-line-mode t)
  :bind
  (("C-M-u" . universal-argument)
   :map evil-normal-state-map
   ("C-." . embark-act)
   ("M-." . embark-dwim)
   ("C-;" . embark-become)
   ("C-h B" . embark-bindings)
   :map evil-insert-state-map
   ("C-g" . evil-normal-state))
  :init
  (evil-mode 1))

(use-package evil-collection
  :init
  (evil-collection-init))

(use-package evil-nerd-commenter
  :init
  (evilnc-default-hotkeys))

(provide 'peanut-evil)
