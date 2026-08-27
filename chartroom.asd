;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.

(asdf:defsystem #:chartroom
  :description
  "The chartroom -- Basilisk-class vessels' charting and navigation
chamber: AVS Lab Basilisk astrodynamics as first-class Gendl objects
(orbits are real NURBS curves), over the bsk-astro CFFI layer, with an
HTTP side channel to the always-up chartroom container."
  :author "Gornskew Enterprises"
  :license "AGPL-3.0-or-later"
  :serial t
  :version "20260820"
  :depends-on (:bsk-astro)
  :components
  ((:file "source/package")
   (:file "source/orbit")
   (:file "source/transfer")
   (:file "source/http-channel")
   (:file "source/assembly")))
