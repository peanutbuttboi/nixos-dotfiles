;;; -*- lexical-binding: t; -*-
;; One of the most compeling features of Emacs
(use-package org
  :custom
  ;; Return or left-click with mouse follows link.
  (org-return-follows-link t)
  (org-mouse-1-follows-link t)
  (org-link-descriptive t)      ; Display links as the description provided
  (org-hide-emphasis-markers t) ; Hide markup markers
  (org-hide-leading-stars t)    ; Only show last heading star
  :hook
  ;; Enable 'org-indent-mode' in every org buffer.
  (org-mode . org-indent-mode))

(provide 'peanut-org)
