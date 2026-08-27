# The Chartroom

Every Basilisk-class vessel carries a chartroom on his books: the
chamber where the Basilisk astrodynamics engine runs at all times, as
a service, ready for any charting or navigation request. Its resident
is the **Navigator**, and his berth is elective — the residence runs
heavy, so he signs on only where a ship invites him aboard. These are
the chamber's own readable plans, published so any ship may inspect
the room before opting in. This repository is that chamber, twice
over:

- **The Lisp-native instrument**: `:bsk-astro`, a plain-CL CFFI package
  over `lib/libbskastro.so`, compiled unmodified from the vendored
  [AVS Lab Basilisk](https://avslab.github.io/basilisk/) C utility
  layer (ISC license; clone at `/projects/github/avslab-basilisk`).
  Loads in bare SBCL — no Gendl required.
- **The Gendl face**: `:chartroom` — `orbit`, `hohmann-transfer`, and
  the `assembly`. Orbits are seeded from classic elements (degrees/km)
  or inertial state vectors, and materialize as real Gendl curves, so
  charts compose with any other Gendl geometry and render through the
  standard drawing pipeline.
- **The chamber itself**: the room `chartroom` (image
  `gornskew/chartroom:trial`, from `docker/`). Aboard ship the
  container wears a crew name minted fresh at each raising, while
  the ship's lines hail the room by its plain type — the bridge
  answers at `chartroom:9110`, running the prebuilt `bsk` wheel
  behind a stdlib-only JSON bridge, in-network only. This is the
  *side channel*: cross-checks, benchmarking, a full C++ simulation
  endpoint, and an interactive Python REPL for humans
  (`docker exec -it $(docker ps -qf label=basilisk.module=chartroom | head -1) ipython`).

## Quick start (in the engine room or any Gendl room with CFFI)

```lisp
(dolist (f '("package" "library" "bindings" "api"))
  (load (format nil "/projects/gs/chartroom/bsk-astro/~a.lisp" f)))
(dolist (f '("package" "orbit" "transfer" "http-channel" "assembly"))
  (load (format nil "/projects/gs/chartroom/source/~a.lisp" f)))

(defparameter cr (make-object 'chartroom:assembly))
(the-object cr report)  ;; both instruments should report warm
(the-object cr (orbits 1) period-minutes)  ;; the Molniya, ~719.6

(gdl-user::generate-single-view-drawing
 :format :png :object-roots (list cr) :projection-vector :trimetric
 :output-file "/tmp/chart.png")
```

Verification: `(load "tests/smoke.lisp")` then `(chartroom-tests:run)` —
8 checks covering round-trips, textbook values, both channels agreeing
at machine epsilon, and the chamber's full C++ RK4 simulation matching
in-image Kepler propagation at matched epoch.

## Rebuilding the pieces

- `lib/libbskastro.so`: see `cbits/Makefile` header (one `docker run`
  against the vendored tree).
- The chamber: `docker build -t gornskew/chartroom:trial docker/`,
  then run per the Dockerfile header comment (attach to the ship's
  network).
