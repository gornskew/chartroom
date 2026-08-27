;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.
;;;; Lispy face over the raw bindings: elements travel as plists,
;;;; vectors as 3-element lists of double-floats.

(in-package :bsk-astro)

;; astroConstants.h values, verbatim
(defconstant +mu-sun+     132712440023.310d0 "km^3/s^2")
(defconstant +mu-earth+   398600.436d0       "km^3/s^2")
(defconstant +mu-moon+    4902.799d0         "km^3/s^2")
(defconstant +mu-mars+    42828.314d0        "km^3/s^2")
(defconstant +mu-jupiter+ 126712767.881d0    "km^3/s^2")
(defconstant +req-sun+    695000.0d0   "km")
(defconstant +req-earth+  6378.1366d0  "km, from SPICE")
(defconstant +req-moon+   1737.4d0     "km")
(defconstant +req-mars+   3396.19d0    "km")
(defconstant +req-jupiter+ 71492.0d0   "km")
(defconstant +au+ 149597870.693d0 "km")

(defmacro %df (x) `(coerce ,x 'double-float))

;; anomaly conversions, elliptic and hyperbolic
(defun eccentric->true (ecc-anom e) (%e2f (%df ecc-anom) (%df e)))
(defun true->eccentric (true-anom e) (%f2e (%df true-anom) (%df e)))
(defun eccentric->mean (ecc-anom e) (%e2m (%df ecc-anom) (%df e)))
(defun mean->eccentric (mean-anom e) (%m2e (%df mean-anom) (%df e)))
(defun true->hyperbolic (true-anom e) (%f2h (%df true-anom) (%df e)))
(defun hyperbolic->true (hyp-anom e) (%h2f (%df hyp-anom) (%df e)))
(defun hyperbolic->mean (hyp-anom e) (%h2n (%df hyp-anom) (%df e)))
(defun mean->hyperbolic (mean-hyp-anom e) (%n2h (%df mean-hyp-anom) (%df e)))

(defun %write-elements (ptr a e i big-omega little-omega f)
  (macrolet ((set-slot (name val)
               `(setf (foreign-slot-value ptr '(:struct classic-elements) ',name)
                      (%df ,val))))
    (set-slot a a) (set-slot e e) (set-slot i i)
    (set-slot omega-an big-omega) (set-slot omega-p little-omega)
    (set-slot f f)
    (set-slot rmag 0) (set-slot alpha 0) (set-slot r-periap 0) (set-slot r-apoap 0)))

(defun %read-vec3 (ptr)
  (list (mem-aref ptr :double 0) (mem-aref ptr :double 1) (mem-aref ptr :double 2)))

(defun %write-vec3 (ptr list)
  (loop for x in list for j from 0
        do (setf (mem-aref ptr :double j) (%df x))))

(defun elem2rv (mu &key a e i big-omega little-omega f &allow-other-keys)
  "Classic elements -> inertial position and velocity.
Returns (values r v), each a list (x y z) in km and km/s.
Angles in radians; A in km; MU in km^3/s^2."
  (with-foreign-objects ((elems '(:struct classic-elements))
                         (r :double 3) (v :double 3))
    (%write-elements elems a e i (or big-omega 0) (or little-omega 0) f)
    (%elem2rv (%df mu) elems r v)
    (values (%read-vec3 r) (%read-vec3 v))))

(defun rv2elem (mu r v)
  "Inertial position/velocity (3-lists, km and km/s) -> classic
elements as a plist: :a :e :i :big-omega :little-omega :f, plus the
derived :rmag :r-periap :r-apoap."
  (with-foreign-objects ((elems '(:struct classic-elements))
                         (rp :double 3) (vp :double 3))
    (%write-vec3 rp r)
    (%write-vec3 vp v)
    (%rv2elem (%df mu) rp vp elems)
    (macrolet ((slot (name)
                 `(foreign-slot-value elems '(:struct classic-elements) ',name)))
      (list :a (slot a) :e (slot e) :i (slot i)
            :big-omega (slot omega-an) :little-omega (slot omega-p)
            :f (slot f)
            :rmag (slot rmag) :r-periap (slot r-periap) :r-apoap (slot r-apoap)))))

(defun mean-motion (mu a)
  "Mean motion n [rad/s] for semi-major axis A [km]."
  (sqrt (/ (%df mu) (expt (abs (%df a)) 3))))

(defun orbital-period (mu a)
  "Orbital period [s]; only meaningful for elliptic orbits (a > 0)."
  (/ (* 2 pi) (mean-motion mu a)))

(defun propagate-elements (mu elements dt)
  "Two-body propagation: advance ELEMENTS (plist as from RV2ELEM, or
at minimum :a :e :i :big-omega :little-omega :f) by DT seconds.
Returns a fresh elements plist with the advanced true anomaly.
Handles elliptic (e<1) and hyperbolic (e>1) orbits."
  (destructuring-bind (&key a e i big-omega little-omega f &allow-other-keys)
      elements
    (let* ((e (%df e))
           (new-f
             (if (< e 1d0)
                 (let* ((m0 (eccentric->mean (true->eccentric f e) e))
                        (m1 (+ m0 (* (mean-motion mu a) (%df dt)))))
                   (eccentric->true (mean->eccentric m1 e) e))
                 (let* ((n0 (hyperbolic->mean (true->hyperbolic f e) e))
                        (n1 (+ n0 (* (mean-motion mu a) (%df dt)))))
                   (hyperbolic->true (mean->hyperbolic n1 e) e)))))
      (list :a (%df a) :e e :i (%df i)
            :big-omega (%df big-omega) :little-omega (%df little-omega)
            :f new-f))))

(defun rv2hill (rc vc rd vd)
  "Chief and deputy inertial states -> deputy position/velocity in the
chief's Hill (orbit) frame. Returns (values rho rho-prime)."
  (with-foreign-objects ((rcp :double 3) (vcp :double 3)
                         (rdp :double 3) (vdp :double 3)
                         (rho :double 3) (rhop :double 3))
    (%write-vec3 rcp rc) (%write-vec3 vcp vc)
    (%write-vec3 rdp rd) (%write-vec3 vdp vd)
    (%rv2hill rcp vcp rdp vdp rho rhop)
    (values (%read-vec3 rho) (%read-vec3 rhop))))

(defun hill2rv (rc vc rho rho-prime)
  "Chief inertial state + deputy Hill-frame state -> deputy inertial
position/velocity. Returns (values rd vd)."
  (with-foreign-objects ((rcp :double 3) (vcp :double 3)
                         (rhop :double 3) (rhopp :double 3)
                         (rd :double 3) (vd :double 3))
    (%write-vec3 rcp rc) (%write-vec3 vcp vc)
    (%write-vec3 rhop rho) (%write-vec3 rhopp rho-prime)
    (%hill2rv rcp vcp rhop rhopp rd vd)
    (values (%read-vec3 rd) (%read-vec3 vd))))

(defun atmospheric-density (alt-km)
  "Exponential-model Earth atmospheric density [kg/m^3] at ALT-KM."
  (%atmospheric-density (%df alt-km)))
