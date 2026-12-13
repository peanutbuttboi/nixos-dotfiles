;;; -*- lexical-binding: t; -*-
(require 'peanut-power)

(peanut-emacs-keybind global-map
  ;; Commands for system management
  "C-c s" #'peanut-system-suspend
  "C-c q" #'peanut-system-shutdown
  "C-c r" #'peanut-system-reboot)

(unless (package-installed-p 'app-launcher)
  (package-vc-install "https://github.com/SebastienWae/app-launcher.git"))

(use-package app-launcher
  :ensure nil
  :bind
  ("M-<RET>" . app-launcher-run-app))

(defun peanut-run-launcher ()
  "Run programs using an emacsclient."
  (interactive)
  (with-selected-frame 
    (make-frame '((name . "peanut-run-launcher")
                  (minibuffer . only)
                  (fullscreen . 0) ; no fullscreen
                  (undecorated . t) ; remove title bar
                  (auto-raise . t) ; focus on this frame
                  ;;(tool-bar-lines . 0)
                  ;;(menu-bar-lines . 0)
                  (internal-border-width . 10)
                  (width . 80)
                  (height . 11)))
                  (unwind-protect
                    (app-launcher-run-app)
                    (delete-frame))))

(provide 'peanut-system)
