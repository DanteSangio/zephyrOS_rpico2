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
EXTRA_CONF    ?= debug.conf
EXTRA_OVERLAY ?=
BUILD_DIR     ?= build
BAUD          ?= 115200
# Stable by-id paths for the Pico 2's two serial channels (see list_usb.sh).
CONSOLE_PORT ?= $(shell ls /dev/serial/by-id/usb-Zephyr_Project_pico2-app_console_*-if00 2>/dev/null | head -n1)
LOG_PORT     ?= $(shell ls /dev/serial/by-id/usb-FTDI_TTL232R-3V3_*-if00-port0 2>/dev/null | head -n1)

ifeq ($(strip $(EXTRA_CONF)),)
CONF_ARGS :=
else
CONF_ARGS := -DEXTRA_CONF_FILE=$(EXTRA_CONF)
endif

ifneq ($(strip $(EXTRA_OVERLAY)),)
OVERLAY_ARGS := -DEXTRA_DTC_OVERLAY_FILE=$(EXTRA_OVERLAY)
else
OVERLAY_ARGS :=
endif

# Quote in the recipe: a fragment list such as "debug.conf;usb-only.conf"
# contains a semicolon, which the shell would otherwise split.
BUILD_EXTRA_ARGS = $(if $(CONF_ARGS),"$(CONF_ARGS)") $(OVERLAY_ARGS)

.PHONY: all build flash debug attach rtt monitor monit ports menuconfig pristine ram-report rom-report clean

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

monit:
	@set -e; \
	if [ -z "$(CONSOLE_PORT)" ]; then echo "Pico USB console not found; is the board plugged in?"; exit 1; fi; \
	if [ -z "$(LOG_PORT)" ]; then echo "UART0 log adapter not found; is the FTDI adapter plugged in?"; exit 1; fi; \
	tmux kill-session -t pico2-monit 2>/dev/null || true; \
	tmux new-session -d -s pico2-monit "tio $(CONSOLE_PORT) -b $(BAUD)"; \
	tmux select-pane -t pico2-monit:0.0 -T "Pico console (USB)"; \
	tmux split-window -h -t pico2-monit "tio $(LOG_PORT) -b $(BAUD)"; \
	tmux select-pane -t pico2-monit:0.1 -T "UART0 logs"; \
	tmux select-layout -t pico2-monit even-horizontal; \
	tmux attach -t pico2-monit

# Simple single-port monitor (like ESP32's `make monitor`). Opens just the USB
# console; use `make monit` to get both console and UART0 logs side by side.
# Kills any previous tio holding the port so re-running `make monitor` works.
monitor:
	@if [ -z "$(CONSOLE_PORT)" ]; then echo "Pico USB console not found; is the board plugged in?"; exit 1; fi
	@pid=$$(fuser $(CONSOLE_PORT) 2>/dev/null | tr -d ' '); \
	if [ -n "$$pid" ]; then \
		echo "Killing previous tio (PID $$pid) on $(CONSOLE_PORT)"; \
		kill $$pid 2>/dev/null; sleep 0.3; \
	fi
	tio $(CONSOLE_PORT) -b $(BAUD)

ports:
	../util_scripts/list_usb.sh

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
