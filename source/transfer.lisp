;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.

(in-package :chartroom)

(define-object hohmann-transfer (base-object)

  :documentation
  (:description "A two-impulse Hohmann transfer between coplanar
circular orbits, with the burn magnitudes computed analytically and
the three conics (initial, transfer, final) materialized as orbit
children -- so the whole maneuver is one displayable Gendl assembly."
   :author "Gornskew Enterprises")

  :input-slots
  ((gravitational-parameter bsk-astro:+mu-earth+)
   (initial-radius 6778)
   (final-radius 42164)
   (inclination 0)
   (raan 0))

  :computed-slots
  ((transfer-semi-major-axis (/ (+ (the initial-radius) (the final-radius)) 2))
   (transfer-eccentricity (/ (abs (- (the final-radius) (the initial-radius)))
                             (+ (the initial-radius) (the final-radius))))

   (raising? (> (the final-radius) (the initial-radius)))

   (initial-speed (sqrt (/ (the gravitational-parameter)
                           (the initial-radius))))
   (final-speed (sqrt (/ (the gravitational-parameter)
                         (the final-radius))))

   (first-burn-delta-v
    (abs (- (sqrt (* (/ (the gravitational-parameter) (the initial-radius))
                     (/ (* 2 (the final-radius))
                        (+ (the initial-radius) (the final-radius)))))
            (the initial-speed))))

   (second-burn-delta-v
    (abs (- (the final-speed)
            (sqrt (* (/ (the gravitational-parameter) (the final-radius))
                     (/ (* 2 (the initial-radius))
                        (+ (the initial-radius) (the final-radius))))))))

   (total-delta-v (+ (the first-burn-delta-v) (the second-burn-delta-v)))

   (transfer-time (/ (bsk-astro:orbital-period
                      (the gravitational-parameter)
                      (the transfer-semi-major-axis))
                     2))
   (transfer-time-hours (/ (the transfer-time) 3600)))

  :objects
  ((initial-orbit :type 'orbit
                  :gravitational-parameter (the gravitational-parameter)
                  :semi-major-axis (the initial-radius)
                  :eccentricity 0
                  :inclination (the inclination)
                  :raan (the raan)
                  :display-color :green)

   (transfer-orbit :type 'orbit
                   :gravitational-parameter (the gravitational-parameter)
                   :semi-major-axis (the transfer-semi-major-axis)
                   :eccentricity (the transfer-eccentricity)
                   :inclination (the inclination)
                   :raan (the raan)
                   ;; periapsis sits at the inner radius; a raising
                   ;; transfer departs there (f: 0 -> 180)
                   :argument-of-periapsis 0
                   :start-anomaly (if (the raising?) 0 180)
                   :end-anomaly (if (the raising?) 180 360)
                   :true-anomaly (if (the raising?) 0 180)
                   :display-color :orange)

   (final-orbit :type 'orbit
                :gravitational-parameter (the gravitational-parameter)
                :semi-major-axis (the final-radius)
                :eccentricity 0
                :inclination (the inclination)
                :raan (the raan)
                :display-color :blue)))
