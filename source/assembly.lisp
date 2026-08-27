;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.

(in-package :chartroom)

(define-object assembly (base-object)

  :documentation
  (:description "The chartroom: the vessel's charting and navigation
chamber. Holds the central body and any number of charted orbits as
live Gendl geometry, with both instruments at hand -- the in-image
CFFI engine (bsk-astro) and the chamber's always-up service reached
over the ship network. Ask it for its report to see that both are
warm."
   :author "Gornskew Enterprises")

  :input-slots
  ((central-body :earth)

   (orbit-specs
    (list (list :name "station" :semi-major-axis 6778 :eccentricity 0.0005
                :inclination 51.6 :raan 30 :display-color :green)
          (list :name "molniya" :semi-major-axis 26600 :eccentricity 0.74
                :inclination 63.4 :argument-of-periapsis 270
                :display-color :orange)
          (list :name "geostationary" :semi-major-axis 42164 :eccentricity 0
                :inclination 0 :display-color :cyan)))

   (bridge-host *bridge-host*)
   (bridge-port *bridge-port*))

  :computed-slots
  ((gravitational-parameter (ecase (the central-body)
                              (:earth bsk-astro:+mu-earth+)
                              (:moon bsk-astro:+mu-moon+)
                              (:mars bsk-astro:+mu-mars+)
                              (:jupiter bsk-astro:+mu-jupiter+)
                              (:sun bsk-astro:+mu-sun+)))

   (body-radius (ecase (the central-body)
                  (:earth bsk-astro:+req-earth+)
                  (:moon bsk-astro:+req-moon+)
                  (:mars bsk-astro:+req-mars+)
                  (:jupiter bsk-astro:+req-jupiter+)
                  (:sun bsk-astro:+req-sun+)))

   (instrument-ready? (bsk-astro:library-loaded-p))

   (chamber-service
    (multiple-value-bind (reply error)
        (ignore-errors (remote-ping :host (the bridge-host)
                                    :port (the bridge-port)))
      (if error
          (list :status :dark :error (princ-to-string error))
          (list* :status :ready reply))))

   (report (list :central-body (the central-body)
                 :charted-orbits (mapcar (lambda (spec) (getf spec :name))
                                         (the orbit-specs))
                 :instrument-ready? (the instrument-ready?)
                 :chamber-service (the chamber-service))))

  :objects
  ((planet :type 'sphere
           :radius (the body-radius)
           :display-controls (list :color :blue :transparency 0.2))

   (orbits :type 'orbit
           :sequence (:size (length (the orbit-specs)))
           :spec (nth (the-child index) (the orbit-specs))
           :gravitational-parameter (the gravitational-parameter))))
