#!/usr/bin/env python3
"""
Create bootloader input for the full bootloader with BootloaderConfig.
"""
import json
import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(BASE_DIR)

# Paths
TASK_PROGRAM_PATH = os.path.join(PROJECT_DIR, "examples/factorial/factorial_compiled.json")
BOOTLOADER_INPUT_PATH = os.path.join(BASE_DIR, "bootloader_input.json")
FACT_TOPOLOGIES_PATH = os.path.join(BASE_DIR, "fact_topologies.json")

# Load verifier hashes from cairo-lang-latest
VERIFIER_HASHES_PATH = "/home/michal/Documents/cairo-lang-latest/src/starkware/cairo/bootloaders/bootloader/supported_verifier_hashes.json"

# Simple bootloader program hash (need to compute this)
# This is the poseidon hash of the simple bootloader program
SIMPLE_BOOTLOADER_HASH = "0x5ab580b04e3532b6b18f81c6c3b4a28e6b1e4f3e5e6e7e8e9e0e1e2e3e4e5e6"  # placeholder

# Applicative bootloader hash (placeholder)
APPLICATIVE_BOOTLOADER_HASH = "0x0"


def main():
    # Load task program
    with open(TASK_PROGRAM_PATH) as f:
        task_program = json.load(f)

    # Load verifier hashes
    with open(VERIFIER_HASHES_PATH) as f:
        verifier_hashes = json.load(f)

    # Create bootloader input for full bootloader
    # The full bootloader expects:
    # - bootloader_config with simple_bootloader_hash, verifier_hashes, applicative_hash
    # - tasks (same as simple bootloader)
    # - packed_outputs (for unpacking recursive tasks)
    # - fact_topologies_path
    # - single_page

    bootloader_input = {
        "bootloader_config": {
            "simple_bootloader_program_hash": SIMPLE_BOOTLOADER_HASH,
            "supported_cairo_verifier_program_hashes": verifier_hashes,
            "applicative_bootloader_program_hash": APPLICATIVE_BOOTLOADER_HASH,
        },
        "packed_outputs": [{}],  # PlainPackedOutput for non-recursive task
        "tasks": [
            {
                "type": "RunProgramTask",
                "program": task_program,
                "program_input": {"factorial_n": 10},
                "use_poseidon": True,
            }
        ],
        "fact_topologies_path": FACT_TOPOLOGIES_PATH,
        "single_page": False,
    }

    with open(BOOTLOADER_INPUT_PATH, "w") as f:
        json.dump(bootloader_input, f, indent=2)

    print(f"Full bootloader input created: {BOOTLOADER_INPUT_PATH}")
    print(f"Using {len(verifier_hashes)} supported verifier hashes")


if __name__ == "__main__":
    main()
