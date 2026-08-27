;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.

(asdf:defsystem #:bsk-astro
  :description
  "CFFI bindings to the AVS Lab Basilisk astrodynamics C utility layer
(libbskastro.so, built by cbits/Makefile from the vendored upstream
tree). Plain CL -- no Gendl dependency; the chartroom system layers
Gendl primitives on top."
  :author "Gornskew Enterprises"
  :license "AGPL-3.0-or-later (bindings); upstream C code ISC"
  :serial t
  :version "20260820"
  :depends-on (:cffi)
  :components
  ((:file "bsk-astro/package")
   (:file "bsk-astro/library")
   (:file "bsk-astro/bindings")
   (:file "bsk-astro/api")))
