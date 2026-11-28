# SPDX-License-Identifier: Apache-2.0
#
# Thin wrapper around west. `west` is installed in the workspace venv, so this
# file uses that binary directly when the venv is not activated. Activating it
# is still handy for other tools:
#   source ~/zephyrproject/.venv/bin/activate
#
# EXTRA_CONF is merged *on top of* prj.conf. Leave it empty for a release
# build:  make build EXTRA_CONF=
# (Do not use Zephyr's CONF_FILE variable here: it replaces prj.conf.)

# The workspace venv holds west and esptool; put it first on PATH so the build
# shells out to the same versions.
VENV_BIN ?= $(HOME)/zephyrproject/.venv/bin
export PATH := $(VENV_BIN):$(PATH)

# Prefer `west` from PATH, else the workspace venv's copy.
WEST ?= $(shell command -v west 2>/dev/null || echo "$(VENV_BIN)/west")

BOARD      ?= rpi_pico2/rp2350a/m33_0
RUNNER     ?= jlink
EXTRA_CONF ?= debug.conf
BUILD_DIR  ?= build

ifeq ($(strip $(EXTRA_CONF)),)
EXTRA_ARGS :=
else
EXTRA_ARGS := -DEXTRA_CONF_FILE=$(EXTRA_CONF)
endif

# Quote in the recipe: a fragment list such as "debug.conf;usb-only.conf"
# contains a semicolon, which the shell would otherwise split.
BUILD_EXTRA_ARGS = $(if $(EXTRA_ARGS),"$(EXTRA_ARGS)")

.PHONY: all build flash debug attach rtt menuconfig pristine ram-report rom-report clean

all: build

build:
	$(WEST) build -p always -d $(BUILD_DIR) -b $(BOARD) . -- \
		$(BUILD_EXTRA_ARGS) \
		-DCMAKE_EXPORT_COMPILE_COMMANDS=ON

flash:
	$(WEST) flash -d $(BUILD_DIR) --runner $(RUNNER)

debug:
	$(WEST) debug -d $(BUILD_DIR) --runner $(RUNNER) --tui

attach:
	$(WEST) attach -d $(BUILD_DIR) --runner $(RUNNER)

rtt:
	$(WEST) rtt -d $(BUILD_DIR) --runner $(RUNNER)

menuconfig:
	$(WEST) build -d $(BUILD_DIR) -t menuconfig

pristine:
	$(WEST) build -d $(BUILD_DIR) -t pristine

ram-report:
	$(WEST) build -d $(BUILD_DIR) -t ram_report

rom-report:
	$(WEST) build -d $(BUILD_DIR) -t rom_report

clean:
	rm -rf $(BUILD_DIR)
