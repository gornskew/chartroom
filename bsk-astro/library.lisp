;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.

(in-package :bsk-astro)

(defvar *library-path*
  (or (uiop:getenv "BSK_ASTRO_LIB")
      ;; relative to this checkout, wherever it lives -- checkout
      ;; locations vary by host (namespace buckets vs flat layouts),
      ;; and a hardcoded bucketed path failed the first balaram
      ;; raising
      (ignore-errors
       (probe-file (asdf:system-relative-pathname
                    :bsk-astro "lib/libbskastro.so")))
      "/projects/gs/chartroom/lib/libbskastro.so")
  "Path to libbskastro.so, built by cbits/Makefile from the vendored
AVS Lab Basilisk tree. Resolved relative to this checkout; override
with the BSK_ASTRO_LIB env var when running outside a checkout.")

(defvar *library-loaded* nil)

(defun library-loaded-p () *library-loaded*)

(defun load-library (&optional (path *library-path*))
  "Load libbskastro.so. Idempotent; safe to call at image startup."
  (unless *library-loaded*
    (cffi:load-foreign-library path)
    (setq *library-loaded* t))
  *library-loaded*)

(load-library)
