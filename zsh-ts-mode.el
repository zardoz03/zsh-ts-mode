;;; zsh-ts-mode.el --- zsh treesit mode  -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2025 zardoz03
;;
;; Author: zardoz03 <zardoz030@gmail.com>
;; Maintainer: zardoz03 <zardoz030@gmail.com>
;; Created: December 29, 2025
;; Modified: December 29, 2025
;; Version: 0.0.1
;; Keywords: progmodes
;; Homepage: https://github.com/zardoz03/zsh-ts-mode
;; Package-Requires: ((emacs "30.1"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;; this is mostly just me copying `bash-ts-mode' from emacs source btw.
;; i am only doing this to get access to the treesitter tree in a ZSH
;; buffer
;;; Code:
(require 'treesit)
(require 'sh-script)

(defun zsh-ts-mode--initial-setup ()
  (unless (treesit-language-available-p 'zsh)
    (let ((treesit-language-source-alist
           ;; this is the one i am using for this library, but if you
           ;; have another use it.
           (cons '(zsh "https://github.com/georgeharker/tree-sitter-zsh")
                 treesit-language-source-alist)))
      (treesit-install-language-grammar 'zsh))))

;;;###autoload
(define-derived-mode zsh-ts-mode sh-base-mode "ZSH[ts]"
  "Major mode for editing ZSH shell scripts.
This mode automatically falls back to `bash-ts-mode' if the buffer is
not written in ZSH."
  :syntax-table sh-mode-syntax-table
  (when (treesit-ready-p 'zsh)
    (sh-set-shell "zsh" nil nil)
    (add-hook 'flymake-diagnostic-functions #'sh-shellcheck-flymake nil t)
    (add-hook 'hack-local-variables-hook
              #'sh-after-hack-local-variables nil t)
    (treesit-parser-create 'zsh)
    (setq-local treesit-font-lock-feature-list
                '(( comment function)
                  ( command declaration-command keyword string)
                  ( builtin-variable constant heredoc number
                    string-interpolation variable)
                  ( bracket delimiter misc-punctuation operator)))
    (setq-local treesit-font-lock-settings zsh-ts-mode--treesit-settings)
    (setq-local treesit-thing-settings
                `((zsh
                   (sentence ,(regexp-opt '("comment"
                                            "heredoc_start"
                                            "heredoc_body"))))))
    (setq-local treesit-defun-type-regexp "function_definition")
    (treesit-major-mode-setup)))

(derived-mode-add-parents 'zsh-ts-mode '(sh-mode))

(advice-add 'zsh-ts-mode :around #'zsh-ts-mode--redirect-bash-ts-mode
            ;; Give it lower precedence than normal advice, so other
            ;; advices take precedence over it.
            '((depth . 50)))

(defvar zsh-ts-mode--redirect-recursing nil)
(defun zsh-ts-mode--redirect-bash-ts-mode (oldfn)
  "Redirect to `sh-mode' if the current file is not written in zsh.
OLDFN should be `bash-ts-mode'."
  (let ((zsh-ts-mode--redirect-recursing zsh-ts-mode--redirect-recursing))
    (funcall (if (or delay-mode-hooks zsh-ts-mode--redirect-recursing)
                 oldfn
               (setq zsh-ts-mode--redirect-recursing t)
               (if (member (file-name-base (sh--guess-shell)) '("zsh"))
                   oldfn
                 #'bash-ts-mode)))))

(defvar zsh-ts-mode--treesit-settings
  (treesit-font-lock-rules
   :feature 'comment
   :language 'zsh
   '((comment) @font-lock-comment-face)

   :feature 'function
   :language 'zsh
   '((function_definition name: (word) @font-lock-function-name-face))

   :feature 'string
   :language 'zsh
   '([(string) (raw_string)] @font-lock-string-face)

   :feature 'string-interpolation
   :language 'zsh
   :override t
   '((command_substitution) @sh-quoted-exec
     (string (expansion (variable_name) @font-lock-variable-use-face)))

   :feature 'heredoc
   :language 'zsh
   '([(heredoc_start) (heredoc_body)] @sh-heredoc)

   :feature 'variable
   :language 'zsh
   '((variable_name) @font-lock-variable-name-face)

   :feature 'keyword
   :language 'zsh
   `(;; keywords
     [ ,@sh-mode--treesit-keywords ] @font-lock-keyword-face
     ;; reserved words
     (command_name
      ((word) @font-lock-keyword-face
       (:match
        ,(rx-to-string
          `(seq bol
                (or ,@(sh-mode--treesit-other-keywords))
                eol))
        @font-lock-keyword-face))))

   :feature 'command
   :language 'zsh
   `(;; builtin commands
     ;; this has to come first for it to color properly
     (command_name
      ;; using constant-face wrong here in order to get it be a
      ;; different color to keywords in order to stand out
      ((word) @font-lock-constant-face
       (:match ,(let ((builtins
                       (sh-feature sh-builtins)))
                  (rx-to-string
                   `(seq bol
                         (or ,@builtins)
                         eol)))
               @font-lock-constant-face)))
     ;; function/non-builtin command calls
     (command_name (word) @font-lock-function-name-face))

   :feature 'declaration-command
   :language 'zsh
   `([,@sh-mode--treesit-declaration-commands] @font-lock-keyword-face)

   :feature 'constant
   :language 'zsh
   '((case_item value: (word) @font-lock-constant-face)
     (file_descriptor) @font-lock-constant-face)

   :feature 'operator
   :language 'zsh
   `([,@sh-mode--treesit-operators] @font-lock-operator-face)

   :feature 'builtin-variable
   :language 'zsh
   `(((special_variable_name) @font-lock-builtin-face
      (:match ,(let ((builtin-vars (sh-feature sh-variables)))
                 (rx-to-string
                  `(seq bol
                        (or ,@builtin-vars)
                        eol)))
              @font-lock-builtin-face)))

   :feature 'number
   :language 'zsh
   `(((word) @font-lock-number-face
      (:match "\\`[0-9]+\\'" @font-lock-number-face)))

   :feature 'bracket
   :language 'zsh
   '((["(" ")" "((" "))" "[" "]" "[[" "]]" "{" "}"]) @font-lock-bracket-face)

   :feature 'delimiter
   :language 'zsh
   '(([";" ";;"]) @font-lock-delimiter-face)

   :feature 'misc-punctuation
   :language 'zsh
   '((["$"]) @font-lock-misc-punctuation-face))
  "Tree-sitter font-lock settings for ZSH.")
