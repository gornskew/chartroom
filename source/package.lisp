;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.

(in-package :gdl-user)

(gwl:define-package :chartroom
  (:export #:assembly
           #:orbit
           #:hohmann-transfer
           ;; the side channel (HTTP to the chamber)
           #:remote-ping
           #:remote-elem2rv
           #:remote-rv2elem
           #:remote-propagate
           #:remote-simulate
           ;; verification & measurement
           #:cross-check
           #:benchmark))

(in-package :chartroom)

(defun deg->rad (degrees) (* degrees (/ pi 180)))
(defun rad->deg (radians) (* radians (/ 180 pi)))
