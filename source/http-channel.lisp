;;;; -*- coding: utf-8 -*-
;;;; Copyright © 2026 Gornskew Enterprises -- AGPL-3.0-or-later.
;;;;
;;;; The side channel: same charting operations, answered by the
;;;; chartroom chamber's Python-hosted engine over the ship network
;;;; instead of the in-image CFFI instrument. Exists for cross-checks,
;;;; benchmarking, and operations the C utility layer doesn't cover
;;;; (remote-simulate drives the full C++ sim architecture).

(in-package :chartroom)

(defparameter *bridge-host* "chartroom")
(defparameter *bridge-port* 9110)

;; JSON emission is hand-rolled (flat numeric objects only) so the
;; wire keys stay byte-exact -- "Omega" and "omega" are distinct keys
;; in the bridge's schema, which symbol-based encoders can mangle.

(defun jnum (x)
  (let ((*read-default-float-format* 'double-float))
    (princ-to-string (coerce x 'double-float))))

(defun jvec (values) (format nil "[~{~a~^,~}]" (mapcar #'jnum values)))

(defun jobj (&rest pairs)
  (format nil "{~{~a~^,~}}"
          (loop for (key value) on pairs by #'cddr
                collect (format nil "\"~a\":~a" key value))))

(defun jref (alist name)
  "Look up NAME (case-sensitive string) in a decoded-JSON alist."
  (cdr (find name alist
             :key (lambda (cell) (symbol-name (car cell)))
             :test #'string=)))

(defun remote-call (path &optional content
                    &key (host *bridge-host*) (port *bridge-port*))
  (multiple-value-bind (body code)
      (net.aserve.client:do-http-request
          (format nil "http://~a:~a/chartroom/~a" host port path)
        :method (if content :post :get)
        :content content
        :content-type "application/json")
    (let ((decoded (let ((json:*json-identifier-name-to-lisp* #'identity))
                     (json:decode-json-from-string body))))
      (unless (eql code 200)
        (error "chartroom bridge ~a -> ~a: ~a" path code (jref decoded "error")))
      decoded)))

(defun remote-ping (&rest args)
  "Is the chamber's engine hot? Returns (:service ... :bsk-version ...)."
  (let ((reply (apply #'remote-call "ping" nil args)))
    (list :service (jref reply "service") :bsk-version (jref reply "bsk"))))

(defun %elements-json (mu elements)
  (jobj "mu" (jnum mu)
        "a" (jnum (getf elements :a))
        "e" (jnum (getf elements :e))
        "i" (jnum (getf elements :i))
        "Omega" (jnum (getf elements :big-omega 0))
        "omega" (jnum (getf elements :little-omega 0))
        "f" (jnum (getf elements :f))))

(defun %alist-elements (reply)
  (list :a (jref reply "a") :e (jref reply "e") :i (jref reply "i")
        :big-omega (jref reply "Omega") :little-omega (jref reply "omega")
        :f (jref reply "f")
        :rmag (jref reply "rmag")
        :r-periap (jref reply "rPeriap") :r-apoap (jref reply "rApoap")))

(defun remote-elem2rv (mu &rest elements &key a e i big-omega little-omega f
                       &allow-other-keys)
  "Bridge-side elem2rv; same contract as bsk-astro:elem2rv."
  (declare (ignore a e i big-omega little-omega f))
  (let ((reply (remote-call "elem2rv" (%elements-json mu elements))))
    (values (jref reply "r") (jref reply "v"))))

(defun remote-rv2elem (mu r v)
  "Bridge-side rv2elem; same contract as bsk-astro:rv2elem."
  (%alist-elements
   (remote-call "rv2elem" (jobj "mu" (jnum mu) "r" (jvec r) "v" (jvec v)))))

(defun remote-propagate (mu elements dt)
  "Bridge-side two-body propagation; contract of bsk-astro:propagate-elements."
  (%alist-elements
   (remote-call "propagate"
                (jobj "mu" (jnum mu)
                      "elements" (%elements-json mu elements)
                      "dt" (jnum dt)))))

(defun remote-simulate (elements duration-seconds
                        &key (step-seconds 10) (n-samples 100))
  "Run a full Basilisk C++ simulation in the chamber: spacecraft +
Earth point-mass gravity, seeded from ELEMENTS (bsk-astro plist,
km/radians). Returns a plist :mu [km^3/s^2] :times [s] :positions
:velocities (lists of 3-lists, km and km/s)."
  (let* ((m-elements (list* :a (* (getf elements :a) 1000)
                            (loop for (key value) on elements by #'cddr
                                  unless (eq key :a)
                                    append (list key value))))
         (reply (remote-call
                 "simulate"
                 (jobj "elements" (%elements-json 0 m-elements)
                       "duration_s" (jnum duration-seconds)
                       "step_s" (jnum step-seconds)
                       "n_samples" (princ-to-string n-samples)))))
    (flet ((km (rows scale) (mapcar (lambda (row)
                                      (mapcar (lambda (x) (/ x scale)) row))
                                    rows)))
      (list :mu (/ (jref reply "mu") 1d9)
            :times (jref reply "t")
            :positions (km (jref reply "r") 1000)
            :velocities (km (jref reply "v") 1000)))))

;;; ------------------------------------------------------------------
;;; Verification and measurement: the two channels against each other.

(defun cross-check (&key (mu bsk-astro:+mu-earth+)
                      (elements (list :a 6778d0 :e 0.0005d0 :i 0.9d0
                                      :big-omega 0.5d0 :little-omega 0.7d0
                                      :f 0.35d0)))
  "Compare the CFFI instrument against the chamber's engine on the
same element set. Returns max absolute deviations; both sides run the
identical upstream C, so these should sit at float-printing noise."
  (multiple-value-bind (r-local v-local) (apply #'bsk-astro:elem2rv mu elements)
    (multiple-value-bind (r-remote v-remote) (apply #'remote-elem2rv mu elements)
      (let ((local-back (bsk-astro:rv2elem mu r-local v-local))
            (remote-back (remote-rv2elem mu r-remote v-remote))
            (local-prop (bsk-astro:propagate-elements mu elements 1234.5d0))
            (remote-prop (remote-propagate mu elements 1234.5d0)))
        (flet ((max-dev (a b) (reduce #'max (mapcar (lambda (x y) (abs (- x y)))
                                                    a b))))
          (list :elem2rv-r-km (max-dev r-local r-remote)
                :elem2rv-v-kms (max-dev v-local v-remote)
                :rv2elem (loop for key in '(:a :e :i :big-omega :little-omega :f)
                               maximize (abs (- (getf local-back key)
                                                (getf remote-back key))))
                :propagate-f-rad (abs (- (getf local-prop :f)
                                         (getf remote-prop :f)))))))))

(defun benchmark (&key (n-ffi 100000) (n-http 300)
                    (mu bsk-astro:+mu-earth+)
                    (elements (list :a 6778d0 :e 0.0005d0 :i 0.9d0
                                    :big-omega 0.5d0 :little-omega 0.7d0
                                    :f 0.35d0)))
  "Microseconds per elem2rv through each channel."
  (flet ((wall (thunk n)
           (let ((start (get-internal-real-time)))
             (dotimes (k n) (funcall thunk))
             (/ (* 1d6 (- (get-internal-real-time) start))
                internal-time-units-per-second n))))
    (list :ffi-microseconds-per-call
          (wall (lambda () (apply #'bsk-astro:elem2rv mu elements)) n-ffi)
          :http-microseconds-per-call
          (wall (lambda () (apply #'remote-elem2rv mu elements)) n-http)
          :n-ffi n-ffi :n-http n-http)))
