;; init.el -*- lexical-binding: t; -*-

;; Display startup time
(add-hook 'emacs-startup-hook
          (lambda ()
            (message "Emacs loaded in %s."
                     (emacs-init-time))))

;; Some basic settings
(setopt frame-title-format '("%b"))
(setopt use-short-answers t)
(setopt native-comp-async-report-warnings-errors 'silent) ; Emacs 28 with native compilation
(setopt native-compile-prune-cache t) ; Emacs 29
(setopt use-dialog-box nil)
(setopt initial-buffer-choice t)
(setopt initial-scratch-message ";; ( ._.) let's scratch.\n")

;; Add custom theme path
(add-to-list 'custom-theme-load-path (concat user-emacs-directory "themes"))

;; Auto-save location
(setq auto-save-file-name-transforms
          `((".*" ,(concat user-emacs-directory "auto-save/") t))) 

;; Disable the damn thing by making it disposable.
(setopt custom-file (make-temp-file "emacs-custom-"))

;;;; Packages
(require 'package)

(setopt package-quickstart t)

(setopt package-archives '(("melpa" . "https://melpa.org/packages/")
                           ("elpa-devel" . "https://elpa.gnu.org/devel/")
                           ("elpa" . "https://elpa.gnu.org/packages/")))

(package-initialize)
(unless package-archive-contents
  (package-refresh-contents))

;; Setup 'use-package'
(unless (package-installed-p 'use-package)
  (package-install 'use-package))

(require 'use-package)
(setopt use-package-always-ensure t)

;;; Setup 'no-littering' for cleaner emacs directory.
(use-package no-littering
  :config
  (no-littering-theme-backups))

;; Set the default face.
(add-hook 'emacs-startup-hook
          (lambda ()
            (custom-set-faces
             `(default ((t (:font "JetBrainsMono Nerd Font 11"))))
             `(fixed-pitch ((t (:inherit (default)))))
             `(fixed-pitch-serif ((t (:inherit (default)))))
             `(variable-pitch ((t (:inherit (default))))))))

(defmacro peanut-emacs-keybind (keymap &rest definitions)
  "Expand key binding DEFINITIONS for the given KEYMAP.
DEFINITIONS is a sequence of string and command pairs."
  (declare (indent 1))
  (unless (zerop (% (length definitions) 2))
    (error "Uneven number of key+command pairs"))
  (let ((keys (seq-filter #'stringp definitions))
        ;; We do accept nil as a definition: it unsets the given key.
        (commands (seq-remove #'stringp definitions)))
    `(when-let* (((keymapp ,keymap))
                (map ,keymap))
       ,@(mapcar
          (lambda (pair)
            (unless (and (null (car pair))
                         (null (cdr pair)))
              `(keymap-set map ,(car pair) ,(cdr pair))))
          (cl-mapcar #'cons keys commands)))))


;; Load modules
(dolist (path '("elisp" "modules"))
  (add-to-list 'load-path (locate-user-emacs-file path)))

(require 'peanut-essentials)
(require 'peanut-evil)
(require 'peanut-completion)
(require 'peanut-ui)
(require 'peanut-dired)
(require 'peanut-org)
(require 'peanut-langs)
(require 'peanut-system)

;;; init.el ends here
(put 'narrow-to-region 'disabled nil)
(put 'narrow-to-page 'disabled nil)
(put 'upcase-region 'disabled nil)
(put 'downcase-region 'disabled nil)
(put 'dired-find-alternate-file 'disabled nil)
