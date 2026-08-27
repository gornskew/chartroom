;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.
;;;; Raw defcfuns mirroring orbitalMotion.h. Keep 1:1 with the header;
;;;; lispy conveniences live in api.lisp.

(in-package :bsk-astro)

(defcstruct classic-elements
  (a       :double)   ; semi-major axis [km]
  (e       :double)   ; eccentricity
  (i       :double)   ; inclination [rad]
  (omega-an :double)  ; Omega, RAAN [rad]
  (omega-p :double)   ; omega, argument of periapsis [rad]
  (f       :double)   ; true anomaly [rad]
  (rmag    :double)   ; |r| (output extra)
  (alpha   :double)   ; 1/a (output extra)
  (r-periap :double)  ; radius of periapsis (output extra)
  (r-apoap :double))  ; radius of apoapsis (output extra)

;; anomaly conversions (radians in, radians out)
(defcfun ("E2f" %e2f) :double (ecc-anom :double) (e :double))
(defcfun ("E2M" %e2m) :double (ecc-anom :double) (e :double))
(defcfun ("f2E" %f2e) :double (true-anom :double) (e :double))
(defcfun ("M2E" %m2e) :double (mean-anom :double) (e :double))
(defcfun ("f2H" %f2h) :double (true-anom :double) (e :double))
(defcfun ("H2f" %h2f) :double (hyp-anom :double) (e :double))
(defcfun ("H2N" %h2n) :double (hyp-anom :double) (e :double))
(defcfun ("N2H" %n2h) :double (mean-hyp-anom :double) (e :double))

;; element/state conversions
(defcfun ("elem2rv" %elem2rv) :void
  (mu :double) (elements (:pointer (:struct classic-elements)))
  (r-vec (:pointer :double)) (v-vec (:pointer :double)))

(defcfun ("rv2elem" %rv2elem) :void
  (mu :double) (r-vec (:pointer :double)) (v-vec (:pointer :double))
  (elements (:pointer (:struct classic-elements))))

;; hill (orbit-relative) frame
(defcfun ("rv2hill" %rv2hill) :void
  (rc-n (:pointer :double)) (vc-n (:pointer :double))
  (rd-n (:pointer :double)) (vd-n (:pointer :double))
  (rho-h (:pointer :double)) (rho-prime-h (:pointer :double)))

(defcfun ("hill2rv" %hill2rv) :void
  (rc-n (:pointer :double)) (vc-n (:pointer :double))
  (rho-h (:pointer :double)) (rho-prime-h (:pointer :double))
  (rd-n (:pointer :double)) (vd-n (:pointer :double)))

;; environment
(defcfun ("atmosphericDensity" %atmospheric-density) :double
  (alt-km :double))
