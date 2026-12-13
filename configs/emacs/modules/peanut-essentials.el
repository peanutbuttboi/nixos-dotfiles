;;; -*- lexical-binding: t; -*-
;;; Require my simple functions
(require 'peanut-simple)

;;; General settings and common custom functions
(setopt help-window-select t)
(setopt disabled-command-function nil)
(setopt next-error-recenter '(4)) ; center of the window
(setopt find-library-include-other-files nil) ; Emacs 29
(setopt save-interprogram-paste-before-kill t)
(setopt mode-require-final-newline 'visit-save)
(setopt confirm-kill-emacs 'y-or-n-p)
(setopt truncate-partial-width-windows nil)

;;; Keybindings
(peanut-emacs-keybind global-map
  ;; General
  "C-z" nil
  "C-x M-c" #'restart-emacs
  ;; Commands for lines
  "M-k" #'peanut-simple-kill-line-backward
  "C-S-n" #'peanut-simple-multi-line-next
  "C-S-p" #'peanut-simple-multi-line-prev
  "C-<return>" #'peanut-simple-new-line-below
  "C-S-<return>" #'peanut-simple-new-line-above
  ;; Commands for text manipulation
  "M-c" #'capitalize-dwim
  "M-l" #'downcase-dwim
  "M-u" #'upcase-dwim)

;;;; Emacs server (allow emacsclient to connect to running session)
(setopt server-client-instructions nil)
(server-start)

;; Make scrolling less stuttered.
(setopt auto-window-vscroll nil)
(setopt fast-but-imprecise-scrolling t)
(setopt scroll-conservatively 101)
(setopt scroll-margin 0)
(setopt scroll-preserve-screen-position t)

;;;; Auto revert mode
(setopt auto-revert-verbose t)
(setopt global-auto-revert-non-file-buffers t)
(global-auto-revert-mode 1)

;; Turn on recentf mode.
(recentf-mode 1)

;; Typed text replaces the selection if the selection is active,
;; pressing delete or backspace deletes the selection.
(delete-selection-mode)

;;;; `man' (manpages)
(setopt Man-notify-method 'pushy) ; does not obey `display-buffer-alist'

;;;; `proced' (process monitor, similar to `top')
(setopt proced-auto-update-flag t)
(setopt proced-enable-color-flag t) ; Emacs 29
(setopt proced-auto-update-interval 5)
(setopt proced-descend t)
(setopt proced-filter 'user)

;;;; Don't show dot files in the completion...
(require 'cl-lib) ; Needed for cl-remove-if-not

;; Return non-nil for files that should be shown in completion.
(defun my-file-match (str)
  (and (not (cl-remove-if-not (lambda (x) (string-suffix-p x str))
                              completion-ignored-extensions))
       (not (string-prefix-p "." str))))

(defun peanut-completion--ignore-backups (orig &rest args)
  "Filter dot files and ignored extensions from ORIG's result."
  (let ((result (apply orig args)))
    (if (and (listp result)
             (stringp (car result))
             (cdr result))
        (let ((filtered (cl-remove-if-not #'my-file-match result)))
          ;; If there are no qualifiers, list everything.
          (if (cdr filtered) filtered result))
      result)))

(advice-add 'completion-file-name-table :around
            #'peanut-completion--ignore-backups)

;;;; Tooltips (tooltip-mode)
(setopt tooltip-delay 0.5
      tooltip-short-delay 0.5
      x-gtk-use-system-tooltips nil
      tooltip-frame-parameters
      '((name . "tooltip")
        (internal-border-width . 10)
        (border-width . 0)
        (no-special-glyphs . t)))

(autoload #'tooltip-mode "tooltip")
(tooltip-mode 1)

;;; More helpful describe commands (helpful.el)
(use-package helpful
  :disabled
  :bind
  (("C-h v" . helpful-variable)
   ("C-h f" . helpful-callable)
   ("C-h F" . helpful-function)
   ("C-h x" . helpful-command)
   ("C-h o" . helpful-symbol)
   ("C-h k" . helpful-key)))

;;; Emacs lisp demo (elisp-demos.el)
(use-package elisp-demos
  :config
  ;; also add some examples.
  ;; (advice-add 'helpful-update :after #'elisp-demos-advice-helpful-update)
  (advice-add 'describe-function-1 :after #'elisp-demos-advice-describe-function-1))

;;; Better search and replace (substitute.el)
(use-package substitute
  :config
  ;; If you want a message reporting the matches that changed in the
  ;; given context.  We don't do it by default.
  (add-hook 'substitute-post-replace-functions #'substitute-report-operation)
  :bind
  (("M-# s" . substitute-target-below-point)
   ("M-# r" . substitute-target-above-point)
   ("M-# d" . substitute-target-in-defun)
   ("M-# b" . substitute-target-in-buffer)))

;;; Better window management (ace-window.el)
(use-package ace-window
  :custom
  (aw-dispatch-always t)
  :bind
  ("M-o" . ace-window))

;;; A shell written in Emacs Lisp (Eshell)
(use-package eshell
  :ensure nil
  :custom
  (eshell-history-size 1000)
  (eshell-buffer-maximum-lines 1000)
  (eshell-scroll-to-bottom-on-input t)
  (eshell-banner-message "")
  :bind
  ("<f1>" . eshell)
  :config
  (add-to-list 'display-buffer-alist
               '("\\`\\*eshell\\*"
                 (display-buffer-in-side-window)
                 (height . 0.3)
                 (side . bottom)
                 (slot . 0))))

;;; Better terminal emulation (libvterm)
(use-package vterm
  :bind
  ("<f2>" . vterm)
  :config
  (add-to-list 'display-buffer-alist
               '("\\`\\*vterm\\*"
                 (display-buffer-in-side-window)
                 (height . 0.3)
                 (side . bottom)
                 (slot . 0))))

(provide 'peanut-essentials)
