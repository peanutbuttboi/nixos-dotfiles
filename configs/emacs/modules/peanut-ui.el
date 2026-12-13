;;; -*- lexical-binding: t; -*-
;;; Line numbers
(setq display-line-numbers-grow-only t
      display-line-numbers-type t
      display-line-numbers-width 2)

(defun peanut-ui-enable-line-numbers ()
  "Enable line numbers in the current buffer."
  (display-line-numbers-mode 1))

(dolist (mode '(prog-mode text-mode))
  (add-hook (intern (format "%s-hook" mode))
            #'peanut-ui-enable-line-numbers))

;;; Pulse line after a major point movement (pulsar.el)
(use-package pulsar
  :custom
  (pulsar-face 'pulsar-blue)
  :hook
  ;; there are convenience functions/commands which pulse the line using
  ;; a specific colour: `pulsar-pulse-line-red' is one of them.
  (next-error-hook . pulsar-pulse-line-red)
  :config
  (pulsar-global-mode 1)
  :bind
  (("C-x l" . pulsar-pulse-line) ; override `count-lines-page'
   ("C-x L" . pulsar-highlight-temporarily))) ; or use `pulsar-highlight-line'

;; Add padding to Emacs frames and windows (spacious-padding.el)
(use-package spacious-padding
  :custom
  (spacious-padding-subtle-mode-line t)
  (spacious-padding-widths
   '(:internal-border-width 10 :right-divider-width 10 :scroll-bar-width 8))
  :config
  (spacious-padding-mode 1))

;; Fantastic collection of themes (doom-themes.el)
(use-package doom-themes
  :init
  (load-theme 'noctalia t))

;; A more modern modeline (doom-modeline.el)
(use-package doom-modeline
  :custom
  (doom-modeline-bar-width 4)
  ;; (doom-modeline-icon t)
  ;; (doom-modeline-height 25)
  :init
  (column-number-mode)
  (doom-modeline-mode))

(provide 'peanut-ui)
