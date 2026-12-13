;;; -*- lexical-binding: t; -*-
;;; Functions to suspend, shutdown and reboot the system

;;;###autoload
(defun peanut-system-suspend ()
  "Put system to sleep."
  (interactive)
  (when (y-or-n-p "Suspend the system?")
    (shell-command "systemctl suspend")
    (message "See you later.")))

;;;###autoload
(defun peanut-system-shutdown ()
  "Shutdown the system."
  (interactive)
  (when (y-or-n-p "Shutdown the system?")
    (shell-command "systemctl poweroff")
    (message "You’ll be back right?")))

;;;###autoload
(defun peanut-system-reboot ()
  "Reboot the system."
  (interactive)
  (when (y-or-n-p "Reboot the system?")
    (shell-command "systemctl reboot")
    (message "Waitin’ for you.")))

(provide 'peanut-power)
