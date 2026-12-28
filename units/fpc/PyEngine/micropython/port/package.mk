# Generates the headers of genhdr; run by src/micropython_package.sh.
# Variables: MICROPYTHON_TOP, PORT (this directory), BUILD.
include $(MICROPYTHON_TOP)/py/mkenv.mk
include $(TOP)/py/py.mk
MICROPY_ROM_TEXT_COMPRESSION = 0
CFLAGS += -I$(PORT) -I$(TOP) -I$(BUILD) -Wall -std=gnu99
SRC_QSTR += $(PORT)/pasmp.c $(TOP)/shared/runtime/gchelper_generic.c
.PHONY: headers
headers: $(addprefix $(BUILD)/genhdr/,moduledefs.h mpversion.h qstrdefs.generated.h root_pointers.h)
include $(TOP)/py/mkrules.mk
