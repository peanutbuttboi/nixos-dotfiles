;;; early-init.el -*- lexical-binding: t; -*-

;; Temporarily increase the garbage collection threshold.  These
;; changes help shave off about half a second of startup time.
(defvar peanut-emacs--gc-cons-threshold gc-cons-threshold)

(setopt gc-cons-threshold most-positive-fixnum)

;; Same idea as above for the `file-name-handler-alist'.
(defvar peanut-emacs--file-name-handler-alist file-name-handler-alist)

(setopt file-name-handler-alist nil)

(add-hook 'emacs-startup-hook
          (lambda ()
            (setopt gc-cons-threshold peanut-emacs--gc-cons-threshold
                  file-name-handler-alist peanut-emacs--file-name-handler-alist)))

;; Do not initialise installed packages at this early stage.
;; (setopt package-enable-at-startup t)

;; Change native compilation cache directory.
(when (fboundp 'startup-redirect-eln-cache)
  (startup-redirect-eln-cache
   (convert-standard-filename
    (expand-file-name  "var/eln-cache/" user-emacs-directory))))

;; Remove some unneeded UI elements.
(menu-bar-mode -1)
(scroll-bar-mode -1)
(tool-bar-mode -1)

;; Disable splash screen
(setopt inhibit-splash-screen t)
;; (setopt window-resize-pixelwise t)

;; Avoid the blinding flash by loading a dark theme.
(load-theme 'wombat t)

;;; early-init.el ends here
