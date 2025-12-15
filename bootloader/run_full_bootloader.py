#!/usr/bin/env python3
"""
Run the full bootloader with BootloaderConfig for GPS verifier compatibility.
Uses ciaro-lang-latest which has inline hints (no macros).
"""
import json
import subprocess
import sys
import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(BASE_DIR)

# Paths
BOOTLOADER_PROGRAM_PATH = os.path.join(BASE_DIR, "compiled_full_bootloader.json")
BOOTLOADER_INPUT_PATH = os.path.join(BASE_DIR, "bootloader_input.json")
FACT_TOPOLOGIES_PATH = os.path.join(BASE_DIR, "fact_topologies.json")

# Output paths
MEMORY_FILE = os.path.join(BASE_DIR, "factorial_memory.bin")
TRACE_FILE = os.path.join(BASE_DIR, "factorial_trace.bin")
PUBLIC_INPUT_PATH = os.path.join(BASE_DIR, "factorial_public_input.json")
PRIVATE_INPUT_PATH = os.path.join(BASE_DIR, "factorial_private_input.json")


def create_bootloader_input():
    """Create bootloader input with BootloaderConfig."""
    # Load the task program
    task_program_path = os.path.join(PROJECT_DIR, "examples/factorial/factorial_compiled.json")
    with open(task_program_path) as f:
        task_program = json.load(f)

    # Bootloader config values - must match GpsStatementVerifier deployment
    # These are from CairoBootloaderProgram.sol
    simple_bootloader_hash = 2837065596727015720211588542358388273918703458440061085859263118820688767610

    hashed_supported_verifiers = [
    0x745ab4450ef1f99adb8644c2b090e5a2ea8f69b04464d48845b1fb748e80ace,
    0x61c11afd38632dff896210a02dd5076c3687cde3333bc6cbaa1342021056ba4,
    0x4aee9450be3604b86bad7ba71065828eb873e4829254e19d14722a7de826267,
    0xe22fd33aaafa9c00ed99e4b93812fd89322f5e93d8430f682b3ac3db474ea6,
    0x6100cc6edeab0b76a1a817ec9e02355dd293b765930db39ec4ff99ced6df1ee,
    0x43c5c4cc37c4614d2cf3a833379052c3a38cd18d688b617e2c720e8f941cb8,
    0xdc0adeac36bf57f45fcb356cc90663baa7ef4f9a7e1df4577d99675af76a5,
    0x327339603551dcba54af54efd1258c97909de639d74ac5c57039b2dd7eae742,
    0x193ed5f6244450b811e8488ae521245689f8748097ff56bdaa2c8a966b5b1e0,
    0x2264921cf7ac0e77c99d404b314bed5b218ac4dac42745580d6442530e7c4e0,
    0x575d883d9869fe245aad7f63ed0226341532834c693ed597d0bfef40d4fcd5a,
    0xd76843825023c298e2923be201fb838b29eb775ce2e122fb599a345e869b94,
    0x229a81ede75bde01024b4429de74db80436f7ecc0d76f79723e674f67c2bf01,
    0x44732d387a79bdc4c76a20047c8dddc2703549ae0e52438fae66e6f9c0601f,
    0x10ec1963232fce79bc9a2b9a93e504b1bb33a367b821edad85566eadb2406f3,
    0x86492efd7f3ee579933bb00fec3e5d9e98db8785ea8b1a2ecb622c775a0fbb,
    0x3fd3046c4303e462a1e070f70731c7f66048ea22744c495ab2b4a31d1b38c32,
    0x52bd6473f890827f3f68d272d5446c1cb235c1b077b7cb1a3f2c9c1cc01d5e4,
    0x2888babd6c6abae051538e4ecd89600fabb6415a4624d8f795131caf8b9a744,
    0x9de0f9c7657da847426dd509b982bc782b6399a590adc48e850e8297c1e46e,
    0x7250a50e2222cf2d12d204a4776742c17200a6a641ca0f73c1b304e185dd6d1,
    0x7103975b0345fadff1f650d71e0ef0601426177775240f8b7c2e2567ac17578,
    0x356d145400ae4b2860447595dcc4ab873e4e7761e992e0366479b87b4e49a8b,
    0x473e25082d9375348c2be8cc608774027b23d87a8c586438647723cd1174ef8,
    0x79783897df7c7f4c160dbc33644b41b21c2217d63b84bc0e9fd2ced5e7cc334,
    0x7a008341ffbdd96eb33aede129459e3c068916137c29c951cc8443e753d70ba,
    0x6d2dd9ba1c7e256fadb8eec19ecd181674f7cd8fee1e4998b288764a72985b7
]

    bootloader_input = {
        "bootloader_config": {
            "simple_bootloader_program_hash": simple_bootloader_hash,
            "supported_cairo_verifier_program_hashes": hashed_supported_verifiers,  # Empty for single verifier
            "applicative_bootloader_program_hash": 0,  # Not used for non-applicative tasks
        },
        "packed_outputs": [{}],  # PlainPackedOutput
        "tasks": [
            {
                "type": "RunProgramTask",
                "program": task_program,
                "program_input": {"factorial_n": 10},
                "use_poseidon": False,
            }
        ],
        "fact_topologies_path": FACT_TOPOLOGIES_PATH,
        "single_page": False,
    }

    with open(BOOTLOADER_INPUT_PATH, "w") as f:
        json.dump(bootloader_input, f, indent=2)

    print(f"Bootloader input created: {BOOTLOADER_INPUT_PATH}")


def run_bootloader():
    """Run the full bootloader using ciaro-lang-latest."""
    venv_python = "/home/michal/Documents/ciaro-lang-latest/venv39/bin/python"
    cairo_run = "/home/michal/Documents/ciaro-lang-latest/src/starkware/cairo/lang/scripts/cairo-run"

    print("Running full bootloader...")
    env = os.environ.copy()
    env['PYTHONPATH'] = '/home/michal/Documents/ciaro-lang-latest/src'

    result = subprocess.run(
        [
            venv_python, cairo_run,
            f"--program={BOOTLOADER_PROGRAM_PATH}",
            f"--program_input={BOOTLOADER_INPUT_PATH}",
            f"--memory_file={MEMORY_FILE}",
            f"--trace_file={TRACE_FILE}",
            f"--air_public_input={PUBLIC_INPUT_PATH}",
            f"--air_private_input={PRIVATE_INPUT_PATH}",
            "--layout=starknet",
            "--print_info",
            "--proof_mode",
            "--print_output"
        ],
        capture_output=True,
        text=True,
        env=env
    )

    if result.returncode != 0:
        print(f"Error running bootloader:\n{result.stderr}")
        sys.exit(1)

    print(result.stdout)
    print(f"\nOutputs:")
    print(f"  Public input: {PUBLIC_INPUT_PATH}")
    print(f"  Private input: {PRIVATE_INPUT_PATH}")
    print(f"  Trace: {TRACE_FILE}")
    print(f"  Memory: {MEMORY_FILE}")


def main():
    create_bootloader_input()
    run_bootloader()


if __name__ == "__main__":
    main()
