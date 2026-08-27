#!/usr/bin/env python3
"""The chartroom bridge: a minimal JSON/HTTP face over the Basilisk
astrodynamics engine (bsk wheel). Python-stdlib only, by design -- this
is the *side channel*; the Lisp-native channel is bsk-astro (CFFI).

Endpoints (all under /chartroom/):
  GET  ping        -> {"service": "bsk-bridge", "bsk": <version>}
  POST elem2rv     {"mu":.., "a":.., "e":.., "i":.., "Omega":.., "omega":.., "f":..}
                   -> {"r": [..], "v": [..]}      (units: caller's, consistent)
  POST rv2elem     {"mu":.., "r":[..], "v":[..]} -> element dict
  POST propagate   {"mu":.., "elements": {..}, "dt":..} -> element dict
  POST simulate    {"elements": {..}, "duration_s":.., "step_s":.., "n_samples":..}
                   -> {"t": [..], "r": [[..]..]}  (SI: meters; full C++ sim,
                   Earth point-mass central body)

Copyright (c) 2026 Gornskew Enterprises -- AGPL-3.0-or-later.
"""

import json
import traceback
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import Basilisk
from Basilisk.utilities import orbitalMotion as om

PORT = 9110


def make_elements(d):
    oe = om.ClassicElements()
    oe.a = float(d["a"])
    oe.e = float(d["e"])
    oe.i = float(d["i"])
    oe.Omega = float(d.get("Omega", 0.0))
    oe.omega = float(d.get("omega", 0.0))
    oe.f = float(d["f"])
    return oe


def elements_dict(oe):
    return {"a": oe.a, "e": oe.e, "i": oe.i, "Omega": oe.Omega,
            "omega": oe.omega, "f": oe.f, "rmag": oe.rmag,
            "rPeriap": oe.rPeriap, "rApoap": oe.rApoap}


def do_elem2rv(req):
    r, v = om.elem2rv(float(req["mu"]), make_elements(req))
    return {"r": list(map(float, r)), "v": list(map(float, v))}


def do_rv2elem(req):
    import numpy as np
    oe = om.rv2elem(float(req["mu"]),
                    np.array(req["r"], dtype=float),
                    np.array(req["v"], dtype=float))
    return elements_dict(oe)


def do_propagate(req):
    import math
    mu = float(req["mu"])
    oe = make_elements(req["elements"])
    dt = float(req["dt"])
    n = math.sqrt(mu / abs(oe.a) ** 3)
    if oe.e < 1.0:
        M = om.E2M(om.f2E(oe.f, oe.e), oe.e) + n * dt
        oe.f = om.E2f(om.M2E(M, oe.e), oe.e)
    else:
        N = om.H2N(om.f2H(oe.f, oe.e), oe.e) + n * dt
        oe.f = om.H2f(om.N2H(N, oe.e), oe.e)
    return elements_dict(oe)


def do_simulate(req):
    """Full Basilisk sim: spacecraft + Earth point-mass gravity,
    orbitalMotion-seeded initial state, recorded trajectory. SI units."""
    from Basilisk.utilities import SimulationBaseClass, macros, simIncludeGravBody
    from Basilisk.simulation import spacecraft

    duration = float(req["duration_s"])
    step = float(req.get("step_s", 10.0))
    n_samples = int(req.get("n_samples", 200))

    sim = SimulationBaseClass.SimBaseClass()
    proc = sim.CreateNewProcess("dyn")
    proc.addTask(sim.CreateNewTask("task", macros.sec2nano(step)))

    sc = spacecraft.Spacecraft()
    sc.ModelTag = "chartroom-sat"
    sim.AddModelToTask("task", sc)

    grav = simIncludeGravBody.gravBodyFactory()
    earth = grav.createEarth()
    earth.isCentralBody = True
    mu = earth.mu
    try:
        grav.addBodiesTo(sc)
    except AttributeError:  # older factory API
        sc.gravField.gravBodies = spacecraft.GravBodyVector(
            list(grav.gravBodies.values()))

    rN, vN = om.elem2rv(mu, make_elements(req["elements"]))
    sc.hub.r_CN_NInit = rN
    sc.hub.v_CN_NInit = vN

    sampling = macros.sec2nano(max(step, duration / n_samples))
    rec = sc.scStateOutMsg.recorder(sampling)
    sim.AddModelToTask("task", rec)

    sim.InitializeSimulation()
    sim.ConfigureStopTime(macros.sec2nano(duration))
    sim.ExecuteSimulation()

    times = [float(t) * macros.NANO2SEC for t in rec.times()]
    rs = [list(map(float, row)) for row in rec.r_BN_N]
    vs = [list(map(float, row)) for row in rec.v_BN_N]
    return {"mu": float(mu), "t": times, "r": rs, "v": vs}


HANDLERS = {"elem2rv": do_elem2rv, "rv2elem": do_rv2elem,
            "propagate": do_propagate, "simulate": do_simulate}


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, payload):
        body = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/chartroom/ping":
            self._send(200, {"service": "bsk-bridge",
                             "bsk": getattr(Basilisk, "__version__", "unknown")})
        else:
            self._send(404, {"error": "unknown path"})

    def do_POST(self):
        name = self.path.rsplit("/", 1)[-1]
        handler = HANDLERS.get(name)
        if handler is None or not self.path.startswith("/chartroom/"):
            self._send(404, {"error": "unknown path"})
            return
        try:
            length = int(self.headers.get("Content-Length", 0))
            req = json.loads(self.rfile.read(length) or b"{}")
            self._send(200, handler(req))
        except Exception as exc:
            self._send(500, {"error": str(exc),
                             "traceback": traceback.format_exc()})

    def log_message(self, fmt, *args):  # quiet container logs
        pass


if __name__ == "__main__":
    print(f"chartroom bridge listening on :{PORT}, "
          f"bsk {getattr(Basilisk, '__version__', 'unknown')}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
