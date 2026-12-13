;;; -*- lexical-binding: t; -*-
;;;; Minibuffer configurations
;; (setq completion-styles '(basic substring initials flex orderless)) ; also see `completion-category-overrides'
;; (setq completion-category-defaults nil)
;; (setq completion-category-overrides
;;       ;; I am adding `basic' because it works better as a
;;       ;; default for some contexts. 
;;       ;;
;;       ;; `partial-completion' is a killer app for files, because it
;;       ;; can expand ~/.l/s/fo to ~/.local/share/fonts.
;;       ;;
;;       ;; If `basic' cannot match my current input, Emacs tries the
;;       ;; next completion style in the given order.  In other words,
;;       ;; `orderless' kicks in as soon as I input a space or one of its
;;       ;; style dispatcher characters.
;;       '((file (styles . (basic partial-completion orderless)))
;;         (bookmark (styles . (basic substring)))
;;         (library (styles . (basic substring)))
;;         (embark-keybinding (styles . (basic substring)))
;;         (imenu (styles . (basic substring orderless)))
;;         (consult-location (styles . (basic substring orderless)))
;;         (kill-ring (styles . (emacs22 orderless)))
;;         (eglot (styles . (emacs22 substring orderless)))))

(setq completion-ignore-case t)
(setq read-buffer-completion-ignore-case t)
(setq read-file-name-completion-ignore-case t)
(setq-default case-fold-search t)   ; For general regexp

(setq enable-recursive-minibuffers t)
;; Allow Emacs to resize mini windows, otherwise this does not work:
;;   (setq org-use-fast-todo-selection 'expert)
(setq resize-mini-windows t)
(setq read-answer-short t) ; also check `use-short-answers' for Emacs28
(setq echo-keystrokes 0.25)
(setq kill-ring-max 60)               ; Keep it small

;; Do not allow the cursor to move inside the minibuffer prompt.  I
;; got this from the documentation of Daniel Mendler's Vertico
;; package: <https://github.com/minad/vertico>.
(setq minibuffer-prompt-properties
      '(read-only t cursor-intangible t face minibuffer-prompt))

(add-hook 'minibuffer-setup-hook #'cursor-intangible-mode)

(file-name-shadow-mode 1)
(minibuffer-depth-indicate-mode 1)
(minibuffer-electric-default-mode 1)

;;;; `savehist' (minibuffer and related histories)
(setq history-length 500)
(setq history-delete-duplicates t)
(setq savehist-save-minibuffer-history t)
(setq savehist-additional-variables '(register-alist kill-ring))
(savehist-mode 1)

;;; Orderless completion style
(use-package orderless
  :custom
  (completion-styles '(orderless basic))
  (completion-category-overrides '((file (styles partial-completion))))
  (orderless-component-separator " +")
  (orderless-matching-styles
        '(orderless-prefixes orderless-regexp))
  :config
  ;; SPC should never complete: use it for `orderless' groups.
  ;; The `?' is a regexp construct.
  (let ((map minibuffer-local-completion-map))
    (define-key map (kbd "SPC") nil)
    (define-key map (kbd "?") nil)))

;;; Extended minibuffer actions and more (embark.el)
(use-package embark
  :bind
  (("C-." . embark-act)
   ("M-." . embark-dwim)
   ("C-;" . embark-become)
   ("C-h B" . embark-bindings))
  :custom
  (embark-indicators '(embark-minimal-indicator embark-highlight-indicator))
  (prefix-help-command #'embark-prefix-help-command)
  :hook
  (eldoc-documentation-functions . embark-eldoc-first-target)
  :config
  (add-to-list 'display-buffer-alist
               '("\\`\\*Embark Collect \\(Live\\|Completions\\)\\*"
                 nil
                 (window-parameters (mode-line-format . none)))))

;; Needed for correct exporting while using Embark with Consult commands.
(use-package embark-consult)

;;; In-buffer completion popup (corfu.el)
(use-package corfu
  :init
  (global-corfu-mode)
  (corfu-popupinfo-mode) ; shows documentation after `corfu-popupinfo-delay'
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.2)
  (corfu-popupinfo-delay 1)
  (corfu-preview-current nil)
  (corfu-cycle t)  ; Enable cycling
  (corfu-separator ?\s) ; Orderless field separator
  :bind
  (:map corfu-map
        ("TAB" . corfu-next)
        ([tab] . corfu-next)
        ("S-TAB" . corfu-previous)
        ([backtab] . corfu-previous))
  :config
  ;; Adapted from Corfu's manual.
  (defun contrib/corfu-enable-always-in-minibuffer ()
    "Enable Corfu in the minibuffer if Vertico is not active.
Useful for prompts such as `eval-expression' and `shell-command'."
    (unless (bound-and-true-p vertico--input)
      (corfu-mode 1)))
  (set-face-background 'corfu-current "grey17")
  :hook
  (minibuffer-setup . contrib/corfu-enable-always-in-minibuffer))

;;; Extra completion-at-point backends (cape.el)
(use-package cape
  :custom
  (cape-elisp-symbol-wrapper
        '((org-mode ?~ ?~)
          (markdown-mode ?` ?`)
          (log-edit-mode ?' ?')
          (message-mode ?' ?')))
  :config
  (dolist (backend '(cape-elisp-symbol cape-keyword cape-file cape-history cape-dabbrev))
    (add-to-list 'completion-at-point-functions backend)))

;;; Enhanced minibuffer commands (consult.el)
(use-package consult
  :custom
  (consult-line-numbers-widen t)
  ;; (completion-in-region-function #'consult-completion-in-region)
  (consult-async-min-input 3)
  (consult-async-input-debounce 0.5)
  (consult-async-input-throttle 0.8)
  (consult-narrow-key nil)
  (register-preview-delay 0.8
        register-preview-function #'consult-register-format)
  (consult-find-args
        (concat "find . -not ( "
                "-path */.git* -prune "
                "-or -path */.cache* -prune )"))
  (consult-preview-key 'any)
  :config
  (require 'consult-imenu) ; the `imenu' extension is in its own file
  :hook
  (completion-list-mode . consult-preview-at-point-mode)
  :bind
  (("M-g M-g" . consult-goto-line)
   ("M-K"     . consult-keep-lines)
   ("M-F"     . consult-focus-lines)
   ("M-s M-b" . consult-buffer)
   ("M-s M-f" . consult-find)
   ("M-s M-g" . consult-grep)
   ("M-s M-h" . consult-history)
   ("M-s M-i" . consult-imenu)
   ("M-s M-l" . consult-line)
   ("M-s M-m" . consult-mark)
   ("M-s M-y" . consult-yank-pop)
   ("M-s M-s" . consult-outline)
   :map minibuffer-local-map
   ("C-s"     . consult-history)))

;;; Detailed completion annotations (marginalia.el)
(use-package marginalia
  :custom
  (marginalia-max-relative-age 0) ; absolute time
  ;; (marginalia-annotators '(marginalia-annotators-heavy marginalia-annotators-light nil))
  :init
  (marginalia-mode 1))

;;; Vertical completion layout (vertico.el)
(use-package vertico
  :init
  (vertico-mode)
  :custom
  (vertico-scroll-margin 0)
  (vertico-count 10)
  (vertico-resize nil)
  (vertico-cycle t)
  :hook
  (rfn-eshadow-update-overlay . vertico-directory-tidy))

(provide 'peanut-completion)
