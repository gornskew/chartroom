;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.

(in-package :chartroom)

(define-object orbit (base-object)

  :documentation
  (:description "A conic orbit, charted by the Basilisk astrodynamics
engine through the bsk-astro CFFI layer. Seed it either with classic
elements (angles in degrees, lengths in km) or with inertial state
vectors via position-vector/velocity-vector (km, km/s). The orbit's
path materializes as real Gendl curve geometry -- a surf:fitted-curve
NURBS on images carrying the surf kernel (the guild-master strains),
otherwise a chain of base-Gendl bezier-curve segments whose end
tangents are analytically exact: the engine's velocity output gives
dr/df = v * r^2/h directly, so each cubic is a true Hermite arc of
the conic, not a fit. Model units are km throughout."
   :author "Gornskew Enterprises")

  :input-slots
  (;; optional bundled override of the element inputs, convenient for
   ;; sequenced children: (:name ... :semi-major-axis ...)
   (spec nil)

   ;; mu of the central body [km^3/s^2]
   (gravitational-parameter (getf (the spec) :gravitational-parameter
                                  bsk-astro:+mu-earth+))
   (semi-major-axis (getf (the spec) :semi-major-axis 6778)) ; km
   (eccentricity (getf (the spec) :eccentricity 0.001))
   (inclination (getf (the spec) :inclination 0))            ; degrees
   (raan (getf (the spec) :raan 0))                          ; degrees
   (argument-of-periapsis (getf (the spec) :argument-of-periapsis 0)) ; degrees
   (true-anomaly (getf (the spec) :true-anomaly 0))          ; degrees

   ;; alternate seed: inertial state [km, km/s]; overrides the
   ;; element inputs when both vectors are given
   (position-vector (getf (the spec) :position-vector nil))
   (velocity-vector (getf (the spec) :velocity-vector nil))

   ;; drawn arc, in true anomaly [degrees]
   (start-anomaly (getf (the spec) :start-anomaly 0))
   (end-anomaly (getf (the spec) :end-anomaly 360))
   (point-count (getf (the spec) :point-count 120))
   (segment-count (getf (the spec) :segment-count 24))
   (display-color (getf (the spec) :display-color :cyan)))

  :computed-slots
  ((color (the display-color))

   (state-seeded? (and (the position-vector) (the velocity-vector)))

   ;; the canonical element set: plist, radians/km (from rv2elem when
   ;; state-seeded, else converted from the degree-valued inputs)
   (elements
    (if (the state-seeded?)
        (bsk-astro:rv2elem (the gravitational-parameter)
                           (the position-vector) (the velocity-vector))
        (list :a (coerce (the semi-major-axis) 'double-float)
              :e (coerce (the eccentricity) 'double-float)
              :i (deg->rad (the inclination))
              :big-omega (deg->rad (the raan))
              :little-omega (deg->rad (the argument-of-periapsis))
              :f (deg->rad (the true-anomaly)))))

   ;; (r v) -- inertial state at the current true anomaly, km and km/s
   (state (if (the state-seeded?)
              (list (the position-vector) (the velocity-vector))
              (multiple-value-list
               (apply #'bsk-astro:elem2rv (the gravitational-parameter)
                      (the elements)))))

   (state-position (first (the state)))
   (state-velocity (second (the state)))
   (speed (sqrt (reduce #'+ (mapcar (lambda (x) (* x x))
                                    (the state-velocity))))) ; km/s

   (period (when (< (getf (the elements) :e) 1)
             (bsk-astro:orbital-period (the gravitational-parameter)
                                       (getf (the elements) :a)))) ; s
   (period-minutes (when (the period) (/ (the period) 60)))

   (periapsis-radius (* (getf (the elements) :a)
                        (- 1 (getf (the elements) :e)))) ; km
   (apoapsis-radius (when (< (getf (the elements) :e) 1)
                      (* (getf (the elements) :a)
                         (+ 1 (getf (the elements) :e))))) ; km

   (arc-start-radians (if (the state-seeded?)
                          (getf (the elements) :f)
                          (deg->rad (the start-anomaly))))
   (arc-sweep-radians (deg->rad (- (the end-anomaly) (the start-anomaly))))

   ;; specific angular momentum h = |r x v| [km^2/s], constant on the
   ;; conic; converts the engine's velocities into d(position)/d(true
   ;; anomaly): dr/df = v * r^2/h
   (angular-momentum
    (let ((r (the state-position)) (v (the state-velocity)))
      (flet ((at (l k) (nth k l)))
        (sqrt (reduce #'+ (mapcar (lambda (x) (* x x))
                                  (list (- (* (at r 1) (at v 2))
                                           (* (at r 2) (at v 1)))
                                        (- (* (at r 2) (at v 0))
                                           (* (at r 0) (at v 2)))
                                        (- (* (at r 0) (at v 1))
                                           (* (at r 1) (at v 0))))))))))

   ;; does this image carry the surf NURBS kernel?
   (nurbs-capable? (and (find-class 'surf:fitted-curve nil) t))

   ;; the orbit arc sampled in true anomaly, as Gendl 3d-points [km];
   ;; feeds the NURBS fit on surf-capable images
   (sample-points
    (let* ((elements (the elements))
           (start (the arc-start-radians))
           (sweep (the arc-sweep-radians))
           (n (the point-count)))
      (loop for k from 0 to n
            collect
            ;; leftmost :f wins over the one inside elements
            (multiple-value-bind (r v)
                (apply #'bsk-astro:elem2rv (the gravitational-parameter)
                       (list* :f (+ start (* sweep (/ k n))) elements))
              (declare (ignore v))
              (make-point (first r) (second r) (third r))))))

   ;; cubic Hermite arcs of the conic as Bezier control quads:
   ;; P0/P3 on the orbit, P1 = P0 + (df/3) dr/df|0, P2 = P3 - (df/3)
   ;; dr/df|1, with dr/df = v r^2/h exact from the engine
   (bezier-control-point-sets
    (let* ((elements (the elements))
           (mu (the gravitational-parameter))
           (h (the angular-momentum))
           (start (the arc-start-radians))
           (sweep (the arc-sweep-radians))
           (n (the segment-count))
           (df (/ sweep n)))
      (flet ((state-at (f)
               (multiple-value-bind (r v)
                   (apply #'bsk-astro:elem2rv mu (list* :f f elements))
                 (let ((rmag2 (reduce #'+ (mapcar (lambda (x) (* x x)) r))))
                   (list r (mapcar (lambda (vx) (* vx (/ rmag2 h))) v)))))
             (pt (l) (make-point (first l) (second l) (third l)))
             (v+ (a b scale) (mapcar (lambda (x y) (+ x (* scale y))) a b)))
        (loop for k from 0 below n
              for s0 = (state-at (+ start (* k df)))
              for s1 = (state-at (+ start (* (1+ k) df)))
              collect (list (pt (first s0))
                            (pt (v+ (first s0) (second s0) (/ df 3)))
                            (pt (v+ (first s1) (second s1) (/ df -3)))
                            (pt (first s1))))))))

  :objects
  (;; the NURBS path, on surf-capable images only. The charts glow:
   ;; :emissive-color makes the x3d lens light the lines themselves
   ;; (x3dom draws line sets unlit); other lenses ignore it.
   (path :type (if (the nurbs-capable?) 'surf:fitted-curve 'null-part)
         :points (the sample-points)
         :display-controls (list :color (the display-color)
                                 :emissive-color (the display-color)
                                 :line-thickness 2))

   ;; the base-Gendl path: exact-tangent cubic Hermite segments
   (path-segments :type 'geom-base:bezier-curve
                  :sequence (:size (if (the nurbs-capable?) 0
                                       (the segment-count)))
                  :control-points (nth (the-child index)
                                       (the bezier-control-point-sets))
                  :display-controls (list :color (the display-color)
                                          :emissive-color (the display-color)
                                          :line-thickness 2))

   (current-position-marker
    :type 'sphere
    :radius (/ (getf (the elements) :a) 80)
    :center (let ((r (the state-position)))
              (make-point (first r) (second r) (third r)))
    :display-controls (list :color (the display-color)
                            :emissive-color (the display-color))))

  :functions
  (;; inertial (r v) after DT seconds of two-body motion from the
   ;; current true anomaly
   (position-at-time
    (dt)
    (multiple-value-list
     (apply #'bsk-astro:elem2rv (the gravitational-parameter)
            (bsk-astro:propagate-elements (the gravitational-parameter)
                                          (the elements) dt))))))
