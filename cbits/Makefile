# Build libbskastro.so from the vendored AVS Lab Basilisk C utility layer.
#
# The C sources are compiled straight out of the vendored clone (ISC
# license, unmodified) — nothing is copied into this repo. Run inside
# any gcc container/host whose glibc is <= the engineer's (trixie 2.41):
#
#   docker run --rm -v /home/dcooper8/projects:/projects -w \
#     /projects/gs/chartroom/cbits gcc:13-bookworm make
#
# The result lands in ../lib/libbskastro.so, loadable from any container
# that mounts /projects.

BSK_SRC ?= /projects/github/avslab-basilisk/src
UTIL     = $(BSK_SRC)/architecture/utilities

CC      ?= gcc
CFLAGS  ?= -O2 -fPIC -Wall
INCLUDES = -I$(UTIL) -I$(BSK_SRC)

SRCS = $(UTIL)/orbitalMotion.c $(UTIL)/linearAlgebra.c $(UTIL)/rigidBodyKinematics.c
OUT  = ../lib/libbskastro.so

$(OUT): $(SRCS)
	mkdir -p ../lib
	$(CC) $(CFLAGS) $(INCLUDES) -shared -o $@ $(SRCS) -lm

clean:
	rm -f $(OUT)
