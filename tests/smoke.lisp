;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.
;;;;
;;;; The chartroom's smoke suite. Load the systems (or the files in
;;;; the .asd's order), then (chartroom-tests:run). Every check
;;;; returns its measured numbers so a failing tolerance is
;;;; diagnosable from the report alone. First-run reference results
;;;; (engineer, 2026-08-20) in PLAN.md.

(in-package :gdl-user)

(defpackage :chartroom-tests (:use :cl) (:export #:run))
(in-package :chartroom-tests)

(defparameter *iss-ish*
  (list :a 6778d0 :e 0.0005d0 :i 0.9d0 :big-omega 0.5d0
        :little-omega 0.7d0 :f 0.35d0))

(defun check (name value pass?)
  (list name (if pass? :pass :FAIL) value))

(defun run (&key (skip-remote nil))
  (let* ((mu bsk-astro:+mu-earth+)
         (results '()))
    ;; 1. element -> state -> element round trip at double precision
    (multiple-value-bind (r v) (apply #'bsk-astro:elem2rv mu *iss-ish*)
      (let* ((back (bsk-astro:rv2elem mu r v))
             (dev (loop for key in '(:a :e :i :big-omega :little-omega :f)
                        maximize (abs (- (getf back key) (getf *iss-ish* key))))))
        (push (check :element-round-trip dev (< dev 1d-9)) results))
      ;; 2. LEO speed sanity via vis-viva
      (let ((speed (sqrt (reduce #'+ (mapcar (lambda (x) (* x x)) v)))))
        (push (check :leo-speed-km/s speed (< 7.5 speed 7.8)) results)))
    ;; 3. propagation closes after one period
    (let* ((period (bsk-astro:orbital-period mu (getf *iss-ish* :a)))
           (prop (bsk-astro:propagate-elements mu *iss-ish* period))
           (dev (abs (- (mod (getf prop :f) (* 2 pi))
                        (mod (getf *iss-ish* :f) (* 2 pi))))))
      (push (check :propagate-one-period dev (< dev 1d-6)) results))
    ;; 4. hohmann leo->geo textbook total delta-v
    (let ((xfer (gdl:make-object 'chartroom:hohmann-transfer)))
      (push (check :hohmann-total-dv (gdl:the-object xfer total-delta-v)
                   (< 3.8 (gdl:the-object xfer total-delta-v) 3.95))
            results))
    ;; 5. the assembly builds path geometry appropriate to the image:
    ;; a NURBS fitted-curve where surf lives, else the exact-tangent
    ;; bezier chain from base Gendl
    (let* ((assembly (gdl:make-object 'chartroom:assembly))
           (orb (gdl:the-object assembly (orbits 0))))
      (if (gdl:the-object orb nurbs-capable?)
          (push (check :assembly-path (list :nurbs-fitted-curve
                                            :degree (gdl:the-object orb path degree))
                       (= (gdl:the-object orb path degree) 3))
                results)
          (push (check :assembly-path
                       (list :bezier-segments
                             (gdl:the-object orb path-segments number-of-elements))
                       (= (gdl:the-object orb path-segments number-of-elements)
                          24))
                results))
      ;; bezier Hermite arcs stay within interpolation-error distance
      ;; of the true conic at segment midpoint (O(df^4), ~0.1 km here)
      (let* ((quad (first (gdl:the-object orb bezier-control-point-sets)))
             (mid (mapcar (lambda (p0 p1 p2 p3)
                            (/ (+ p0 (* 3 p1) (* 3 p2) p3) 8))
                          (coerce (first quad) 'list)
                          (coerce (second quad) 'list)
                          (coerce (third quad) 'list)
                          (coerce (fourth quad) 'list)))
             (elements (gdl:the-object orb elements))
             (df (/ (gdl:the-object orb arc-sweep-radians)
                    (gdl:the-object orb segment-count)))
             (exact (multiple-value-list
                     (apply #'bsk-astro:elem2rv
                            (gdl:the-object orb gravitational-parameter)
                            (list* :f (+ (gdl:the-object orb arc-start-radians)
                                         (/ df 2))
                                   elements))))
             (dev (reduce #'max (mapcar (lambda (b e) (abs (- b e)))
                                        mid (first exact)))))
        (push (check :bezier-midpoint-error-km dev (< dev 0.5)) results)))
    (unless skip-remote
      ;; 6. the chamber answers and the channels agree
      (let ((ping (gdl:the-object (gdl:make-object 'chartroom:assembly)
                                  chamber-service)))
        (push (check :chamber-service ping (eq (getf ping :status) :ready))
              results))
      (let ((deviations (chartroom:cross-check :elements *iss-ish*)))
        (push (check :channel-agreement deviations
                     (and (< (getf deviations :elem2rv-r-km) 1d-6)
                          (< (getf deviations :rv2elem) 1d-6)))
              results))
      ;; 7. full C++ sim vs kepler at matched epoch
      (let* ((period (bsk-astro:orbital-period mu (getf *iss-ish* :a)))
             (sim (chartroom:remote-simulate *iss-ish* period
                                             :step-seconds 1.0 :n-samples 50))
             (t-last (car (last (getf sim :times))))
             (kepler (multiple-value-list
                      (apply #'bsk-astro:elem2rv mu
                             (bsk-astro:propagate-elements mu *iss-ish* t-last))))
             (dev (reduce #'max
                          (mapcar (lambda (s k) (abs (- s k)))
                                  (car (last (getf sim :positions)))
                                  (first kepler)))))
        (push (check :simulation-vs-kepler-km dev (< dev 1d-6)) results)))
    (let ((failures (remove :pass (reverse results) :key #'second)))
      (list :passed (- (length results) (length failures))
            :failed (length failures)
            :results (reverse results)))))
