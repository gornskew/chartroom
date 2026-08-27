;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises
;;;; AGPL-3.0-or-later. Binds (does not copy) ISC-licensed code from
;;;; AVS Lab Basilisk (github.com/AVSLab/basilisk).

(defpackage :bsk-astro
  (:use :common-lisp :cffi)
  (:documentation
   "Plain-CL CFFI bindings to libbskastro.so -- the C utility layer of
the AVS Lab Basilisk astrodynamics framework (orbitalMotion.c,
linearAlgebra.c, rigidBodyKinematics.c). No Gendl dependency; the
Gendl chartroom wraps this, smlib-style. Units follow upstream:
km, km/s, km^3/s^2, radians.")
  (:export
   ;; library control
   #:*library-path* #:load-library #:library-loaded-p
   ;; constants (from astroConstants.h)
   #:+mu-sun+ #:+mu-earth+ #:+mu-moon+ #:+mu-mars+ #:+mu-jupiter+
   #:+req-sun+ #:+req-earth+ #:+req-moon+ #:+req-mars+ #:+req-jupiter+
   #:+au+
   ;; anomaly conversions
   #:eccentric->true #:true->eccentric #:eccentric->mean #:mean->eccentric
   #:true->hyperbolic #:hyperbolic->true #:hyperbolic->mean #:mean->hyperbolic
   ;; element/state conversions
   #:elem2rv #:rv2elem
   ;; propagation
   #:propagate-elements #:orbital-period #:mean-motion
   ;; hill frame
   #:rv2hill #:hill2rv
   ;; environment
   #:atmospheric-density))
