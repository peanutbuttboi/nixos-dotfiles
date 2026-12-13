;;; -*- lexical-binding: t; -*-
;;; General language/editing settings
;;;; Tabs, indentation, and the TAB key
(setq-default tab-always-indent 'complete
              tab-first-completion 'word-or-paren-or-punct ; Emacs 27
              tab-width 4
              indent-tabs-mode nil)

;;;; Configure 'electric' behaviour
(setq electric-pair-inhibit-predicate 'electric-pair-conservative-inhibit)
(setq electric-pair-preserve-balance t)
(setq electric-pair-pairs
      '((8216 . 8217)
        (8220 . 8221)
        (171 . 187)))
(setq electric-pair-skip-self 'electric-pair-default-skip-self)
(setq electric-pair-skip-whitespace nil)
(setq electric-pair-skip-whitespace-chars '(9 10 32))
(setq electric-quote-context-sensitive t)
(setq electric-quote-paragraph t)
(setq electric-quote-string nil)
(setq electric-quote-replace-double t)
(electric-pair-mode +1)
(electric-quote-mode +1)

;; I don't like auto indents in Org and related.  They are okay for programming.
(electric-indent-mode -1)
(add-hook 'prog-mode-hook #'electric-indent-local-mode)

;;;; Parentheses (show-paren-mode)
(setq show-paren-style 'parenthesis)
(setq show-paren-when-point-in-periphery nil)
(setq show-paren-when-point-inside-paren nil)
(setq show-paren-context-when-offscreen 'overlay) ; Emacs 29
(add-hook 'after-init-hook #'show-paren-mode)

;;;; Plain text (text-mode)
(setq sentence-end-double-space t)
(setq sentence-end-without-period nil)
(setq colon-double-space nil)
(setq use-hard-newlines nil)

;;;; Handle performance for very long lines (so-long.el)
(global-so-long-mode 1)

;;;; built-in (since Emacs 29) LSP for programming (eglot.el)
(use-package eglot
  :ensure nil
  :custom
  (eglot-autoshutdown t)
  :bind
  (:map prog-mode-map
        ("C-c e n" . flymake-goto-next-error)
        ("C-c e p" . flymake-goto-prev-error)))

;;;; Syntax highliting using tree-sitter (tree-sitter.el)
(defun peanut-tree-sitter-hl-maybe ()
  "Enable `tree-sitter-hl-mode' if the current mode has a grammar."
  (when (alist-get major-mode
                   (bound-and-true-p tree-sitter-major-mode-language-alist))
    (tree-sitter-hl-mode)))

(use-package tree-sitter
  :init
  (global-tree-sitter-mode)
  :hook
  (prog-mode . peanut-tree-sitter-hl-maybe))

(use-package tree-sitter-langs)

;;;; A template system for Emacs (yasnippet.el)
(use-package yasnippet
  :hook
  (prog-mode . yas-minor-mode))

(use-package yasnippet-snippets)

;;;; Show indentation guides (highlight-indent-guides.el)
(use-package highlight-indent-guides
  :config
  (set-face-foreground 'highlight-indent-guides-character-face "gray17")
  (set-face-foreground 'highlight-indent-guides-top-character-face "gray34")
  :custom
  (highlight-indent-guides-auto-enabled nil)
  (highlight-indent-guides-responsive 'top)
  (highlight-indent-guides-delay 0)
  (highlight-indent-guides-method 'character)
  :hook
  (prog-mode . highlight-indent-guides-mode))

;;;; Shell scripts (sh-mode)
;; Make shebang (#!) file executable when saved.
(add-hook 'after-save-hook #'executable-make-buffer-file-executable-if-script-p)

;;;; C (c-mode)
(add-hook 'c-mode-hook #'eglot-ensure)
;; (add-hook 'c-mode-hook '(lambda () (c-set-style "linux")))
;; (add-hook 'c-mode-hook '(lambda () (setq c-basic-offset 4)))

;;;; Rust (rust-mode)
(use-package rust-mode
  :hook
  (rust-mode . eglot-ensure))

(provide 'peanut-langs)
