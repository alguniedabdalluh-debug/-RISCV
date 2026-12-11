CROSS_COMPILE ?= riscv64-unknown-elf-
CC       = $(CROSS_COMPILE)gcc
OBJCOPY  = $(CROSS_COMPILE)objcopy
OBJDUMP  = $(CROSS_COMPILE)objdump
READELF  = $(CROSS_COMPILE)readelf
PYTHON   ?= python3

BUILD_DIR ?= build/c_baremetal
ELF       := $(BUILD_DIR)/rv32im_c_demo.elf
IMEM_BIN  := $(BUILD_DIR)/imem.bin
DMEM_BIN  := $(BUILD_DIR)/dmem.bin
IMEM_HEX  := $(BUILD_DIR)/imem.hex
DMEM_HEX  := $(BUILD_DIR)/dmem.hex
DISASM    := $(BUILD_DIR)/rv32im_c_demo.dis
ELF_INFO  := $(BUILD_DIR)/elf_header.txt

ARCH_FLAGS := -march=rv32im_zicsr -mabi=ilp32 -mno-relax -msmall-data-limit=0
COMMON_FLAGS := $(ARCH_FLAGS) -ffreestanding -fno-builtin -fno-pic -fno-pie \
                -fno-stack-protector -fno-common -ffunction-sections -fdata-sections \
                -Wall -Wextra -Werror -Os
CFLAGS  ?= $(COMMON_FLAGS)
ASFLAGS ?= $(ARCH_FLAGS)
LDFLAGS := $(ARCH_FLAGS) -nostdlib -nostartfiles -nodefaultlibs \
           -Wl,--no-relax -Wl,--build-id=none -Wl,--gc-sections \
           -Wl,-T,firmware/c_baremetal/linker.ld -Wl,-Map,$(BUILD_DIR)/rv32im_c_demo.map

.PHONY: all clean verify
all: verify

$(BUILD_DIR):
	mkdir -p $@

$(ELF): firmware/c_baremetal/start.S firmware/c_baremetal/main.c firmware/c_baremetal/linker.ld | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c firmware/c_baremetal/start.S -o $(BUILD_DIR)/start.o
	$(CC) $(CFLAGS) -c firmware/c_baremetal/main.c -o $(BUILD_DIR)/main.o
	$(CC) $(LDFLAGS) $(BUILD_DIR)/start.o $(BUILD_DIR)/main.o -o $@

$(IMEM_BIN): $(ELF)
	$(OBJCOPY) -O binary --only-section=.text $< $@

$(DMEM_BIN): $(ELF)
	$(OBJCOPY) -O binary --only-section=.rodata --only-section=.data $< $@

$(IMEM_HEX): $(IMEM_BIN)
	$(PYTHON) scripts/bin_to_memhex.py $< $@ --words 128 --fill 0x00000013 --require-aligned

$(DMEM_HEX): $(DMEM_BIN)
	$(PYTHON) scripts/bin_to_memhex.py $< $@ --words 64 --fill 0x00000000

$(DISASM): $(ELF)
	$(OBJDUMP) -d -M no-aliases $< > $@

$(ELF_INFO): $(ELF)
	$(READELF) -h -S -l $< > $@

verify: $(ELF) $(IMEM_HEX) $(DMEM_HEX) $(DISASM) $(ELF_INFO)
	$(PYTHON) scripts/check_rv32_baremetal_image.py \
		--elf-info $(ELF_INFO) --disassembly $(DISASM) \
		--imem $(IMEM_HEX) --dmem $(DMEM_HEX)
	@echo "PASS RV32IM bare-metal cross-build: $(ELF) (CC=$(CC))"

clean:
	rm -rf $(BUILD_DIR)
