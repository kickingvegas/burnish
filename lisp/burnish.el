;;; burnish.el --- Automate Org export and view  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Charles Y. Choi

;; Author: Charles Y. Choi <kickingvegas@gmail.com>
;; URL: https://github.com/kickingvegas/burnish
;; Keywords: tools
;; Package-Version: 1.1.1-rc.1
;; Package-Requires: ((emacs "30.1"))

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; Burnish is an Elisp package that automates the export and viewing of an Org
;; file. With Burnish, users can rapidly iterate and review changes to an Org
;; file.

;; INSTALL

;; Burnish is intended to be run as a minor mode (`burnish-mode') to Org mode.
;; It can be added as a hook to `org-mode-hook'. This will always enable
;; `burnish-mode' whenever an Org file is loaded.

;;    (add-hook 'org-mode-hook #'burnish-mode)

;; Alternately ‘burnish-mode’ can be invoked in an Org buffer as desired:

;;    M-x burnish-mode RET

;; With `burnish-mode', automated export of an Org file and viewing the
;; result is done on every file save.  If this behavior is not desired,
;; then an alternate install is to bind the command `burnish'.

;;    (keymap-set org-mode-map burnish-export-key #'burnish)

;; `burnish-export-key' is a customizable variable whose default value is
;; ‘C-<f5>’.


;;; Code:

(require 'info)
(require 'browse-url)
(require 'ox-html)
(require 'ox-md)


;; Customize Definitions

(defgroup burnish nil
  "Group settings for Burnish."
  :group 'convenience)

(defcustom burnish-export-functions '((html . burnish-export-html)
                                      (html-async . burnish-export-html-async)
                                      (md . burnish-export-md)
                                      (md-async . burnish-export-md-async)
                                      (odt . burnish-export-odt)
                                      (odt-async . burnish-export-odt-async)
                                      (info . burnish-export-info)
                                      (info-async . burnish-export-info-async)
                                      (latex-pdf . burnish-export-latex-pdf)
                                      (latex-pdf-async . burnish-export-latex-pdf-async))
  "Alist of export backends and their corresponding functions.
Each element is a cons cell (SYMBOL . FUNCTION) where SYMBOL is an
export backend and FUNCTION is its corresponding export function.

This customizable variable can be amended to support additional export
backends provided that an export function for the new backend is
defined. Similarly, an existing export function can be overridden with a
user-defined export function."
  :type '(alist :key-type symbol :value-type function)
  :group 'burnish)

(defcustom burnish-export-key "C-<f5>"
  "Key sequence to bind the command `burnish'."
  :type 'string
  :group 'burnish)

(defcustom burnish-browse-url-function #'browse-url
  "Browse URL function used by Burnish.

The command `burnish-browse-url' will call the value of this variable to
browse a URL. The signature of this function should match that of
`browse-url'.

Default value is `browse-url'."
  :type 'function
  :group 'burnish)


;; Variables

(defvar burnish-backend nil
  "Local file variable that must be set in an Org file for `burnish' to run.

It is recommended to use the command `burnish-select-backend' to edit
this variable in an Org file.

The values supported by `burnish-backend' are the keys of the alist
`burnish-export-functions'. By default these keys are:

html — export to HTML
md — export to Markdown
odt — export to Open Office Doc
info — export to Info via Texinfo
latex-pdf — export to LaTeX

Any changes to this variable in the Org file will require reloading it
with the `revert-buffer' command.

Async export support is provided with the following values:

html-async
md-async
odt-async
info-async
latex-pdf-async

It is strongly recommended that a deep reading of Info node `(org) The
Export Dispatcher' is done before using an async option. Non-compliance
with this guidance can result in undesired behavior")

(defvar-keymap burnish-mode-map
  :doc "Keymap for `burnish-mode'."
  burnish-export-key #'burnish)



;; Export Functions

(defun burnish--export-and-browse (cmd ext)
  "Export Org file to EXT using CMD and view."
  (let ((basename (file-name-sans-extension (buffer-file-name))))
    (funcall cmd)
    (burnish-browse-url (file-name-with-extension basename ext))))

(defun burnish-export-html ()
  "Export Org file to HTML and view."
  (burnish--export-and-browse #'org-html-export-to-html "html"))

(defun burnish-export-md ()
  "Export Org file to Markdown and view."
  (let ((basename (file-name-sans-extension (buffer-file-name))))
    (org-md-export-to-markdown)
    (find-file-other-window (file-name-with-extension basename "md"))))

(defun burnish-export-odt ()
  "Export Org file to ODT and view."
  (burnish--export-and-browse #'org-odt-export-to-odt "odt"))

(defun burnish-export-info ()
  "Export Org file to Info file (via Texinfo) and view."
  (let ((basename (file-name-sans-extension (buffer-file-name))))
    (org-texinfo-export-to-info)

    (if (get-buffer "*info*")
        (kill-buffer "*info*"))
    (info-other-window (file-name-with-extension basename "info"))
    (info-initialize)))

(defun burnish-export-latex-pdf ()
  "Export Org file to LaTeX PDF and view."
  (burnish--export-and-browse #'org-latex-export-to-pdf "pdf"))


;; Async Functions
(defun burnish--export-and-browse-async (cmd)
  "Async export Org file using CMD and view."
  (let ((basedir (file-name-directory buffer-file-name)))
    (org-export-async-start
        (lambda (output-file)
          (message "Exported “%s”" output-file)
          (burnish-browse-url (file-name-concat basedir output-file)))
      cmd)))

(defun burnish-export-html-async ()
  "Async export Org file to HTML and view."
  (burnish--export-and-browse-async '(org-html-export-to-html)))

(defun burnish-export-md-async ()
  "Async export Org file to Markdown and view."
  (let ((basedir (file-name-directory buffer-file-name)))
    (org-export-async-start
        (lambda (output-file)
          (message "Exported “%s”" output-file)
          (find-file-other-window (file-name-concat basedir output-file)))
      '(org-md-export-to-markdown))))

(defun burnish-export-odt-async ()
  "Async export Org file to Info file (via texinfo) and view."
  (burnish--export-and-browse-async '(org-odt-export-to-odt)))

(defun burnish-export-info-async ()
  "Async export Org file to Info and view."
  (let ((basedir (file-name-directory buffer-file-name)))
    (org-export-async-start
        (lambda (output-file)
          (message "Exported “%s”" output-file)
          (if (get-buffer "*info*")
              (kill-buffer "*info*"))
          (info-other-window (file-name-concat basedir output-file))
          (info-initialize))
      '(org-texinfo-export-to-info))))

(defun burnish-export-latex-pdf-async ()
  "Async export Org file to LaTeX PDF and view."
  (burnish--export-and-browse-async '(org-latex-export-to-pdf)))



;; Commands

;;;###autoload (autoload 'burnish "burnish" nil '(org-mode))
(defun burnish ()
  "Run the Org export and view function as specified by `burnish-backend'.

This function is governed by two variables:

- `burnish-backend' — local file variable specifying which export backend
  to use.

- `burnish-export-functions' — alist map whose pairs are (SYMBOL
  FUNCTION), where SYMBOL is a backend key and FUNCTION is its
  corresponding export function."
  (interactive nil org-mode)

  (when (and (derived-mode-p 'org-mode)
             (local-variable-if-set-p 'burnish-backend)
             burnish-backend)

    (if (map-contains-key burnish-export-functions burnish-backend)
        (let* ((fn (map-elt burnish-export-functions burnish-backend)))
          (funcall fn))

      (message
       "burnish-backend: %s is not in burnish-export-functions"
       burnish-backend))))

;;;###autoload (autoload 'burnish-select-backend "burnish" nil '(org-mode))
(defun burnish-select-backend (choice)
  "Set the file-local variable `burnish-backend' in an Org file.

When called interactively, prompt for a backend name with completion
from the keys in `burnish-export-functions'.  When called from Lisp,
pass the backend name as the string CHOICE.  Write the corresponding
symbol to the file-local variable and save the file.

This command will either add or update `burnish-backend' as detailed in
Info node `(emacs) Specifying File Variables'.

To load the updated value, call `revert-buffer'."
  (interactive (list (completing-read "Choose Target: "
                                      (map-keys burnish-export-functions)
                                      nil t))
               org-mode)
  (if (and (derived-mode-p 'org-mode)
           (not buffer-read-only))
      (save-excursion
        (add-file-local-variable 'burnish-backend (intern choice))
        (save-buffer))
    (user-error "Error: burnish-select-backend must be run in an Org file")))


;;;###autoload (autoload 'burnish-browse-url "burnish" nil)
(defun burnish-browse-url (url &rest args)
  "Browse URL using `burnish-browse-url-function' with ARGS."
  (interactive (browse-url-interactive-arg "URL: "))
  (unless (called-interactively-p 'interactive)
    (setq args (or args (list browse-url-new-window-flag))))
  (funcall-interactively burnish-browse-url-function url args))


;; Misc

(defun burnish-browse-url-macos-background (url &rest _)
  "Browse URL in background using macOS ‘open’."
  (process-lines "open" "-g" url))

(defun burnish-upgrade-export-functions-async (arg)
  "Upgrade `burnish-export-functions' to include async export functions.

If prefix ARG is set, then the variable `burnish-export-functions' will
be saved via `customize-save-variable'."
  (interactive "P")

  (let* ((async-db '((html-async . burnish-export-html-async)
                     (md-async . burnish-export-md-async)
                     (odt-async . burnish-export-odt-async)
                     (info-async . burnish-export-info-async)
                     (latex-pdf-async . burnish-export-latex-pdf-async)))
         (async-db-keys (map-keys async-db))
         (dirty nil))

    (mapc (lambda (key)
            (unless (map-contains-key burnish-export-functions key)
              (let ((fn (map-elt async-db key)))
                (setopt burnish-export-functions
                        (map-insert burnish-export-functions key fn))
                (setq dirty t))))
          async-db-keys)
    (if (and dirty (not arg))
        (customize-save-variable 'burnish-export-functions burnish-export-functions))))


;; Minor Mode

;;;###autoload (autoload 'burnish-mode "burnish" nil '(org-mode) t)
(define-minor-mode burnish-mode
  "Minor mode to enable automated Org file export and viewing of the result.

When `burnish-mode' is enabled:
- Automated export and view is triggered by a file save (`save-buffer').
- The key sequence `burnish-export-key' is bound to the command `burnish'.

Disabling `burnish-mode' undoes the above.

`burnish-mode' is identified on the mode line with the glyph ‘≛’."
  :init-value nil
  :lighter " ≛"
  :keymap burnish-mode-map
  (if (derived-mode-p 'org-mode)
      (if burnish-mode
          (add-hook 'after-save-hook #'burnish 0 t)
        (remove-hook 'after-save-hook #'burnish t))
    (user-error "Minor mode `burnish-mode' only supported for `org-mode'")))

(provide 'burnish)
;;; burnish.el ends here
