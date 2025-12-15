# ============================================================================
# Prepare Proof - Makefile
# ============================================================================
# Tool for generating and preparing STARK proofs for EVM verification
# ============================================================================

.PHONY: help setup clean \
	simple-flow cairo-run prove prove-only verify prepare \
	bootloader bootloader-pie bootloader-run bootloader-prove bootloader-verify bootloader-prepare bootloader-prepare-only \
	copy-cairo-files benchmark flow all bootloader-flow bootloader-all create-pie bootloader-cairo-run \
	update-examples

# ----------------------------------------------------------------------------
# Configuration
# ----------------------------------------------------------------------------

SHELL := /bin/bash

# Layout parameter (default: starknet)
LAYOUT ?= starknet

# Load environment variables from .env
include .env
export

# ----------------------------------------------------------------------------
# Help - Main entry point
# ----------------------------------------------------------------------------

help:
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║        Prepare Proof - Available Commands                      ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo ""
	@echo "📦 SETUP"
	@echo "  make setup                     - Initialize project structure"
	@echo "  make clean                     - Clean generated files"
	@echo ""
	@echo "🔹 SIMPLE CAIRO PROOF"
	@echo "  make simple-flow PROGRAM=fibonacci [LAYOUT=starknet]   - Complete simple proof flow"
	@echo "  make cairo-run PROGRAM=fibonacci [LAYOUT=starknet]     - Run Cairo program"
	@echo "  make prove PROGRAM=fibonacci [LAYOUT=starknet]         - Generate STARK proof"
	@echo "  make verify PROGRAM=fibonacci [LAYOUT=starknet]        - Verify proof with Stone"
	@echo "  make prepare PROGRAM=fibonacci [LAYOUT=starknet]       - Prepare proof for EVM"
	@echo ""
	@echo "🚀 BOOTLOADER PROOF"
	@echo "  make bootloader PROGRAM=factorial [LAYOUT=starknet]    - 🎯 Complete bootloader flow (ONE COMMAND!)"
	@echo "  make bootloader-pie PROGRAM=factorial [LAYOUT=starknet]     - Step 1: Create PIE"
	@echo "  make bootloader-run PROGRAM=factorial [LAYOUT=starknet]     - Step 2: Run bootloader"
	@echo "  make bootloader-prove PROGRAM=factorial [LAYOUT=starknet]   - Step 3: Generate proof"
	@echo "  make bootloader-prepare PROGRAM=factorial [LAYOUT=starknet] - Step 4: Prepare for EVM"
	@echo ""
	@echo "📦 GENERATE ALL EXAMPLES"
	@echo "  make generate-all-recursive    - Generate all examples for recursive_with_poseidon layout"
	@echo ""
	@echo "🔧 UTILITIES"
	@echo "  make benchmark                 - Run performance benchmarks"
	@echo "  make copy-cairo-files PROGRAM=fibonacci - Copy files from stone-prover"
	@echo "  make update-examples           - Update example input.json files"
	@echo ""

# ----------------------------------------------------------------------------
# Setup & Maintenance
# ----------------------------------------------------------------------------

setup:
	@echo "🔧 Setting up project structure..."
	@mkdir -p $(WORK_DIR)
	@mkdir -p bootloader
	@mkdir -p examples
	@if [ ! -f .env ]; then cp .env.example .env; echo "✓ Created .env file"; fi
	@echo "📦 Building Rust tools..."
	@cargo build --release --workspace 2>&1 | tail -1
	@echo "✅ Setup complete!"

clean:
	@echo "🧹 Cleaning generated files..."
	@rm -rf $(WORK_DIR)/*
	@rm -rf bootloader/*.bin bootloader/*_input.json bootloader/*_public_input.json
	@rm -f annotated_proof.json input.json
	@echo "✅ Clean complete!"

# ----------------------------------------------------------------------------
# Simple Cairo Proof Workflow
# ----------------------------------------------------------------------------

# Complete simple proof flow in one command
simple-flow:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set. Use: make simple-flow PROGRAM=fibonacci"; exit 1; fi
	@echo "🚀 Starting simple proof flow for: $(PROGRAM)"
	@$(MAKE) setup
	@if [ -f "$(WORK_DIR)/$(PROGRAM)/$(PROGRAM)_private_input.json" ]; then \
		echo "📁 Cairo files found, skipping cairo-run..."; \
		$(MAKE) prove-only PROGRAM=$(PROGRAM); \
	else \
		echo "▶️  Running Cairo program..."; \
		$(MAKE) prove PROGRAM=$(PROGRAM); \
	fi
	@$(MAKE) prepare PROGRAM=$(PROGRAM)
	@echo ""
	@echo "✅ Simple proof flow complete!"
	@echo "   📄 Proof: $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_proof.json"
	@echo "   📄 EVM Input: $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/input.json"

# Step 1: Run Cairo program to generate trace/memory
cairo-run:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@echo "▶️  Running Cairo program: $(PROGRAM) with layout: $(LAYOUT)"
	@mkdir -p $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)
	$(CAIRO_RUN) \
		--program=examples/$(PROGRAM)/$(PROGRAM)_compiled.json \
		--layout=$(LAYOUT) \
		--program_input=examples/$(PROGRAM)/$(PROGRAM)_input.json \
		--air_public_input=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_public_input.json \
		--air_private_input=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_private_input.json \
		--trace_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_trace.bin \
		--memory_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_memory.bin \
		--print_output \
		--proof_mode

# Step 2: Generate STARK proof (with Cairo run)
prove: cairo-run
	@$(MAKE) prove-only PROGRAM=$(PROGRAM)

# Calculate FRI parameters for the specific layout
calculate-fri-params:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@if [ ! -f "$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_public_input.json" ]; then \
		echo "❌ Error: Public input not found. Run 'make cairo-run PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT)' first"; \
		exit 1; \
	fi
	@echo "📐 Calculating FRI parameters for $(PROGRAM) with layout $(LAYOUT)..."
	@mkdir -p $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)
	@cargo run --package calculate-fri-steps --bin calculate-fri-steps -- \
		--params-file $(PROVER_PARAMS) \
		--public-input $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_public_input.json \
		--output $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/cpu_air_params.json
	@echo "✅ FRI parameters calculated: $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/cpu_air_params.json"

# Step 2b: Generate STARK proof (skip Cairo run)
prove-only: calculate-fri-params
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@if [ ! -f "$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_private_input.json" ]; then \
		echo "❌ Error: Cairo files not found. Run 'make cairo-run PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT)' first"; \
		exit 1; \
	fi
	@echo "🔐 Generating STARK proof for: $(PROGRAM) with layout: $(LAYOUT)"
	@if [ ! -f "$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/cpu_air_params.json" ]; then \
		echo "⚠️  Warning: Layout-specific params not found, using default"; \
		PARAMS_FILE="$(PROVER_PARAMS)"; \
	else \
		echo "✓ Using layout-specific FRI parameters"; \
		PARAMS_FILE="$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/cpu_air_params.json"; \
	fi; \
	$(CPU_AIR_PROVER) \
		--out_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_proof.json \
		--private_input_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_private_input.json \
		--public_input_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_public_input.json \
		--prover_config_file=$(PROVER_CONFIG) \
		--parameter_file=$$PARAMS_FILE \
		--generate_annotations true
	@echo "✅ Proof generated: $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_proof.json"

# Step 3: Verify proof with Stone verifier
verify:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@echo "🔍 Verifying STARK proof for: $(PROGRAM) with layout: $(LAYOUT)"
	$(CPU_AIR_VERIFIER) \
		--in_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_proof.json \
		--extra_output_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_extra_output.json \
		--annotation_file=$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_annotation_file.json
	@echo "✅ Verification complete!"

# Step 4: Prepare proof for EVM
prepare: verify
	@echo "📦 Preparing proof for EVM (layout: $(LAYOUT))..."
	$(STARK_EVM_ADAPTER) gen-annotated-proof \
		--stone-proof-file $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_proof.json \
		--stone-annotation-file $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_annotation_file.json \
		--stone-extra-annotation-file $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/$(PROGRAM)_extra_output.json \
		--output $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/annotated_proof.json
	@cargo run --package prepare-input --bin prepare-input \
		$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/annotated_proof.json \
		$(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/input.json
	@echo "✅ EVM proof ready: $(WORK_DIR)/$(PROGRAM)-$(LAYOUT)/input.json"

# ----------------------------------------------------------------------------
# Bootloader Proof Workflow
# ----------------------------------------------------------------------------

# 🎯 ONE COMMAND - Complete bootloader flow!
bootloader:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set. Use: make bootloader PROGRAM=factorial [LAYOUT=starknet]"; exit 1; fi
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║         🚀 Starting BOOTLOADER PROOF workflow                  ║"
	@echo "║            Program: $(PROGRAM)                                 ║"
	@echo "║            Layout: $(LAYOUT)                                   ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo ""
	@# Step 1: Create PIE if needed
	@if [ ! -f "bootloader/$(LAYOUT)/$(PROGRAM).zip" ]; then \
		echo "📦 Step 1/4: Creating PIE..."; \
		$(MAKE) bootloader-pie PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT); \
	else \
		echo "✓ Step 1/4: PIE already exists"; \
	fi
	@# Step 2: Run bootloader if needed
	@if [ ! -f "bootloader/$(LAYOUT)/$(PROGRAM)_private_input.json" ]; then \
		echo "▶️  Step 2/4: Running bootloader..."; \
		$(MAKE) bootloader-run PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT); \
	else \
		echo "✓ Step 2/4: Bootloader execution files exist"; \
	fi
	@# Step 3: Generate proof if needed
	@if [ ! -f "$(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_proof.json" ]; then \
		echo "🔐 Step 3/4: Generating proof..."; \
		$(MAKE) bootloader-prove PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT); \
	else \
		echo "✓ Step 3/4: Proof already exists"; \
	fi
	@# Step 4: Verify and prepare (this is fast)
	@echo "📦 Step 4/4: Verifying and preparing for EVM..."
	@$(MAKE) bootloader-prepare PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT)
	@echo ""
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║                  ✅ BOOTLOADER PROOF READY!                    ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo "📄 Files:"
	@echo "   PIE: bootloader/$(LAYOUT)/$(PROGRAM).zip"
	@echo "   Proof: $(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_proof.json"
	@echo "   EVM Input: $(WORK_DIR)/bootloader-$(LAYOUT)/input.json"

# Step 1: Generate PIE from a Cairo program
bootloader-pie:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@if [ ! -f "examples/$(PROGRAM)/$(PROGRAM)_compiled.json" ]; then \
		echo "❌ Error: Program not found: examples/$(PROGRAM)/$(PROGRAM)_compiled.json"; \
		exit 1; \
	fi
	@echo "📦 Creating PIE from $(PROGRAM) with layout: $(LAYOUT)..."
	@mkdir -p bootloader/$(LAYOUT)
	@cd $(STONE_PROVER_DIR) && \
		source $(VENV_NAME)/bin/activate && \
		cairo-run \
			--cairo_pie_output=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM).zip \
			--program=$(CURDIR)/examples/$(PROGRAM)/$(PROGRAM)_compiled.json \
			--layout=$(LAYOUT) \
			--program_input=$(CURDIR)/examples/$(PROGRAM)/$(PROGRAM)_input.json
	@echo "📝 Creating bootloader_input.json..."
	@python3 scripts/create_bootloader_input.py \
		examples/$(PROGRAM)/$(PROGRAM)_compiled.json \
		examples/$(PROGRAM)/$(PROGRAM)_input.json \
		bootloader/$(LAYOUT)/bootloader_input.json
	@echo "✅ PIE created: bootloader/$(LAYOUT)/$(PROGRAM).zip"

# Step 2: Run bootloader with PIE
bootloader-run:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@if [ ! -f "bootloader/$(LAYOUT)/bootloader_input.json" ]; then \
		echo "❌ Error: bootloader_input.json not found. Run 'make bootloader-pie PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT)' first"; \
		exit 1; \
	fi
	@echo "▶️  Running bootloader for: $(PROGRAM) with layout: $(LAYOUT)"
	@mkdir -p bootloader/$(LAYOUT)
	@if [ -n "$(CAIRO_LANG_DIR)" ] && [ -d "$(CAIRO_LANG_DIR)" ]; then \
		echo "   Using cairo-lang from: $(CAIRO_LANG_DIR)"; \
		cd $(CAIRO_LANG_DIR) && \
		source $(CAIRO_LANG_VENV)/bin/activate && \
		python src/starkware/cairo/lang/scripts/cairo-run \
			--program=$(CURDIR)/bootloader/bootloader.json \
			--layout=$(LAYOUT) \
			--program_input=$(CURDIR)/bootloader/$(LAYOUT)/bootloader_input.json \
			--print_output \
			--print_info \
			--air_public_input=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_public_input.json \
			--air_private_input=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_private_input.json \
			--trace_file=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_trace.bin \
			--memory_file=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_memory.bin \
			--proof_mode; \
	else \
		echo "   Using stone-prover"; \
		cd $(STONE_PROVER_DIR) && \
		source $(VENV_NAME)/bin/activate && \
		python src/starkware/cairo/lang/scripts/cairo-run \
			--program=$(CURDIR)/bootloader/bootloader.json \
			--layout=$(LAYOUT) \
			--program_input=$(CURDIR)/bootloader/$(LAYOUT)/bootloader_input.json \
			--print_output \
			--print_info \
			--air_public_input=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_public_input.json \
			--air_private_input=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_private_input.json \
			--trace_file=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_trace.bin \
			--memory_file=$(CURDIR)/bootloader/$(LAYOUT)/$(PROGRAM)_memory.bin \
			--proof_mode; \
	fi
	@echo "✅ Bootloader execution complete"

# Calculate FRI parameters for bootloader
calculate-bootloader-fri-params:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@if [ ! -f "bootloader/$(LAYOUT)/$(PROGRAM)_public_input.json" ]; then \
		echo "❌ Error: Bootloader public input not found. Run 'make bootloader-run PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT)' first"; \
		exit 1; \
	fi
	@echo "📐 Calculating FRI parameters for bootloader $(PROGRAM) with layout $(LAYOUT)..."
	@mkdir -p $(WORK_DIR)/bootloader-$(LAYOUT)
	@cargo run --package calculate-fri-steps --bin calculate-fri-steps -- \
		--params-file $(PROVER_PARAMS) \
		--public-input bootloader/$(LAYOUT)/$(PROGRAM)_public_input.json \
		--output $(WORK_DIR)/bootloader-$(LAYOUT)/cpu_air_params.json
	@echo "✅ FRI parameters calculated: $(WORK_DIR)/bootloader-$(LAYOUT)/cpu_air_params.json"

# Step 3: Generate STARK proof from bootloader
bootloader-prove: calculate-bootloader-fri-params
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@if [ ! -f "bootloader/$(LAYOUT)/$(PROGRAM)_private_input.json" ]; then \
		echo "❌ Error: Bootloader files not found. Run 'make bootloader-run PROGRAM=$(PROGRAM) LAYOUT=$(LAYOUT)' first"; \
		exit 1; \
	fi
	@echo "🔐 Generating STARK proof from bootloader for: $(PROGRAM) with layout: $(LAYOUT)"
	@mkdir -p $(WORK_DIR)/bootloader-$(LAYOUT)
	@if [ ! -f "$(WORK_DIR)/bootloader-$(LAYOUT)/cpu_air_params.json" ]; then \
		echo "⚠️  Warning: Layout-specific params not found, using default"; \
		PARAMS_FILE="$(PROVER_PARAMS)"; \
	else \
		echo "✓ Using layout-specific FRI parameters"; \
		PARAMS_FILE="$(WORK_DIR)/bootloader-$(LAYOUT)/cpu_air_params.json"; \
	fi; \
	$(CPU_AIR_PROVER) \
		--out_file=$(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_proof.json \
		--private_input_file=bootloader/$(LAYOUT)/$(PROGRAM)_private_input.json \
		--public_input_file=bootloader/$(LAYOUT)/$(PROGRAM)_public_input.json \
		--prover_config_file=$(PROVER_CONFIG) \
		--parameter_file=$$PARAMS_FILE \
		--generate_annotations true
	@echo "✅ Bootloader proof generated: $(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_proof.json"

# Step 4: Verify bootloader proof
bootloader-verify:
	@if [ -z "$(PROGRAM)" ]; then echo "❌ Error: PROGRAM not set"; exit 1; fi
	@echo "🔍 Verifying bootloader STARK proof for: $(PROGRAM) with layout: $(LAYOUT)"
	$(CPU_AIR_VERIFIER) \
		--in_file=$(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_proof.json \
		--extra_output_file=$(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_extra_output.json \
		--annotation_file=$(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_annotation_file.json
	@echo "✅ Bootloader verification complete!"

# Step 5: Prepare bootloader proof for EVM
bootloader-prepare: bootloader-verify bootloader-prepare-only

bootloader-prepare-only:
	@echo "📦 Preparing bootloader proof for EVM (layout: $(LAYOUT))..."
	$(STARK_EVM_ADAPTER) gen-annotated-proof \
		--stone-proof-file $(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_proof.json \
		--stone-annotation-file $(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_annotation_file.json \
		--stone-extra-annotation-file $(WORK_DIR)/bootloader-$(LAYOUT)/$(PROGRAM)_extra_output.json \
		--output $(WORK_DIR)/bootloader-$(LAYOUT)/annotated_proof.json
	@cargo run --package prepare-input --bin prepare-input \
		$(WORK_DIR)/bootloader-$(LAYOUT)/annotated_proof.json \
		$(WORK_DIR)/bootloader-$(LAYOUT)/input.json
	@echo "✅ Bootloader EVM proof ready: $(WORK_DIR)/bootloader-$(LAYOUT)/input.json"

# ----------------------------------------------------------------------------
# Utilities
# ----------------------------------------------------------------------------

copy-cairo-files:
	@if [ -z "$(PROGRAM)" ] || [ -z "$(STONE_PROVER_DIR)" ]; then \
		echo "❌ Error: PROGRAM or STONE_PROVER_DIR not set"; \
		exit 1; \
	fi
	@echo "📁 Copying Cairo files from stone-prover..."
	@mkdir -p $(WORK_DIR)/$(PROGRAM)
	@cp $(STONE_PROVER_DIR)/e2e_test/CairoZero/$(PROGRAM)_*.json $(WORK_DIR)/$(PROGRAM)/ 2>/dev/null || true
	@cp $(STONE_PROVER_DIR)/e2e_test/CairoZero/$(PROGRAM)_*.bin $(WORK_DIR)/$(PROGRAM)/ 2>/dev/null || true
	@echo "✅ Files copied!"

benchmark:
	@echo "⚡ Running benchmarks..."
	@./scripts/benchmark.sh 10 100 1000 10000 100000 1000000

# Generate all examples for recursive_with_poseidon layout
generate-all-recursive:
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║   Generating all examples for recursive_with_poseidon layout    ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo ""
	@echo "1️⃣  Generating fibonacci (recursive_with_poseidon)..."
	@$(MAKE) simple-flow PROGRAM=fibonacci LAYOUT=recursive_with_poseidon
	@echo ""
	@echo "2️⃣  Generating factorial (recursive_with_poseidon)..."
	@$(MAKE) simple-flow PROGRAM=factorial LAYOUT=recursive_with_poseidon
	@echo ""
	@echo "3️⃣  Generating bootloader fibonacci (recursive_with_poseidon)..."
	@$(MAKE) bootloader PROGRAM=fibonacci LAYOUT=recursive_with_poseidon
	@echo ""
	@echo "4️⃣  Generating bootloader factorial (recursive_with_poseidon)..."
	@$(MAKE) bootloader PROGRAM=factorial LAYOUT=recursive_with_poseidon
	@echo ""
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║                  ✅ ALL EXAMPLES GENERATED!                    ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo ""
	@echo "📁 Generated files:"
	@echo "   • work/fibonacci-recursive_with_poseidon/input.json"
	@echo "   • work/factorial-recursive_with_poseidon/input.json"
	@echo "   • work/bootloader-recursive_with_poseidon/input.json (last prepared program)"
	@echo ""
	@echo "▶️  To test in ethereum_verifier, copy the input.json files to examples/"

# Update example files from work directory
update-examples:
	@echo "📦 Updating example files..."
	@if [ -f "$(WORK_DIR)/fibonacci-starknet/input.json" ]; then \
		mkdir -p examples/fibonacci-starknet && \
		cp $(WORK_DIR)/fibonacci-starknet/input.json examples/fibonacci-starknet/input.json && \
		echo "✅ Updated examples/fibonacci-starknet/input.json"; \
	fi
	@if [ -f "$(WORK_DIR)/factorial-starknet/input.json" ]; then \
		mkdir -p examples/factorial-starknet && \
		cp $(WORK_DIR)/factorial-starknet/input.json examples/factorial-starknet/input.json && \
		echo "✅ Updated examples/factorial-starknet/input.json"; \
	fi
	@if [ -f "$(WORK_DIR)/fibonacci-recursive_with_poseidon/input.json" ]; then \
		mkdir -p examples/fibonacci-recursive_with_poseidon && \
		cp $(WORK_DIR)/fibonacci-recursive_with_poseidon/input.json examples/fibonacci-recursive_with_poseidon/input.json && \
		echo "✅ Updated examples/fibonacci-recursive_with_poseidon/input.json"; \
	fi
	@if [ -f "$(WORK_DIR)/factorial-recursive_with_poseidon/input.json" ]; then \
		mkdir -p examples/factorial-recursive_with_poseidon && \
		cp $(WORK_DIR)/factorial-recursive_with_poseidon/input.json examples/factorial-recursive_with_poseidon/input.json && \
		echo "✅ Updated examples/factorial-recursive_with_poseidon/input.json"; \
	fi
	@echo "📦 Preparing bootloader examples..."
	@if [ -f "$(WORK_DIR)/bootloader-starknet/factorial_proof.json" ]; then \
		$(MAKE) bootloader-prepare-only PROGRAM=factorial LAYOUT=starknet > /dev/null 2>&1 && \
		mkdir -p examples/factorial-bootloader-starknet && \
		cp $(WORK_DIR)/bootloader-starknet/input.json examples/factorial-bootloader-starknet/input.json && \
		echo "✅ Updated examples/factorial-bootloader-starknet/input.json"; \
	fi
	@if [ -f "$(WORK_DIR)/bootloader-starknet/fibonacci_proof.json" ]; then \
		$(MAKE) bootloader-prepare-only PROGRAM=fibonacci LAYOUT=starknet > /dev/null 2>&1 && \
		mkdir -p examples/fibonacci-bootloader-starknet && \
		cp $(WORK_DIR)/bootloader-starknet/input.json examples/fibonacci-bootloader-starknet/input.json && \
		echo "✅ Updated examples/fibonacci-bootloader-starknet/input.json"; \
	fi
	@if [ -f "$(WORK_DIR)/bootloader-recursive_with_poseidon/factorial_proof.json" ]; then \
		$(MAKE) bootloader-prepare-only PROGRAM=factorial LAYOUT=recursive_with_poseidon > /dev/null 2>&1 && \
		mkdir -p examples/factorial-bootloader-recursive_with_poseidon && \
		cp $(WORK_DIR)/bootloader-recursive_with_poseidon/input.json examples/factorial-bootloader-recursive_with_poseidon/input.json && \
		echo "✅ Updated examples/factorial-bootloader-recursive_with_poseidon/input.json"; \
	fi
	@if [ -f "$(WORK_DIR)/bootloader-recursive_with_poseidon/fibonacci_proof.json" ]; then \
		$(MAKE) bootloader-prepare-only PROGRAM=fibonacci LAYOUT=recursive_with_poseidon > /dev/null 2>&1 && \
		mkdir -p examples/fibonacci-bootloader-recursive_with_poseidon && \
		cp $(WORK_DIR)/bootloader-recursive_with_poseidon/input.json examples/fibonacci-bootloader-recursive_with_poseidon/input.json && \
		echo "✅ Updated examples/fibonacci-bootloader-recursive_with_poseidon/input.json"; \
	fi
	@echo "✅ Examples updated!"

# ----------------------------------------------------------------------------
# Backward compatibility aliases
# ----------------------------------------------------------------------------

flow: simple-flow
all: simple-flow
bootloader-flow: bootloader
bootloader-all: bootloader
create-pie: bootloader-pie
bootloader-cairo-run: bootloader-run

