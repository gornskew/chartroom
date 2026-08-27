# The chartroom: always-up Basilisk astrodynamics engine + JSON bridge.
#
# Uses the prebuilt manylinux bsk wheel from PyPI (minutes) rather than
# upstream's full source build (an hour); upstream's own Dockerfile in
# the vendored clone remains the route to opNav/MuJoCo builds.
#
#   docker build -t gornskew/chartroom:trial /projects/gs/chartroom/docker
#   docker run -d --name chartroom --network-alias chartroom \
#     --network <the-ships-network> -v ~/projects:/projects gornskew/chartroom:trial
#
# Aboard a Basilisk ship the yard raises this room itself: the
# container wears a crew name minted at the raising, and the ship's
# lines hail the room by its plain type, so the bridge is hailed at
# chartroom:9110 -- the room is the address, the Navigator answers.
# In-network only, no published ports (lisply discipline): bridge on
# :9110; interactive python for humans via
#   docker exec -it <container> ipython

FROM python:3.13-slim

RUN pip install --no-cache-dir bsk numpy matplotlib ipython

RUN useradd --create-home --shell /bin/bash navigator
COPY bridge.py /opt/chartroom/bridge.py

USER navigator
WORKDIR /home/navigator

EXPOSE 9110
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s \
  CMD python -c "import urllib.request as u; u.urlopen('http://localhost:9110/chartroom/ping', timeout=3)"

CMD ["python", "/opt/chartroom/bridge.py"]
