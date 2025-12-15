# Prepare Proof

Tool for generating and preparing STARK proofs for EVM verification.

## Overview

This repository contains tools and scripts for:
- Running Cairo programs
- Generating STARK proofs using Stone prover
- Preparing proofs for EVM verification
- Bootloader proof generation

## Quick Start

```bash
# Setup
make setup

# Generate proof for a program
make copy-cairo-files PROGRAM=fibonacci
make all-skip-cairo PROGRAM=fibonacci
```

## Requirements

- Stone prover binaries (`cpu_air_prover`, `cpu_air_verifier`) in `programs/`
- `stark_evm_adapter` in PATH (or as Rust dependency)
- Rust
- Cairo runtime (for bootloader)

## Usage

### Regular Programs

```bash
make copy-cairo-files PROGRAM=fibonacci   # Copy files from stone-prover
make prove-only PROGRAM=fibonacci         # Generate proof
make prepare PROGRAM=fibonacci            # Prepare for EVM
```

### Bootloader Programs

```bash
make create-pie PROGRAM=factorial          # Create PIE from Cairo program
make bootloader-cairo-run PROGRAM=factorial # Run bootloader with PIE
make bootloader-prove PROGRAM=factorial     # Generate proof
make bootloader-prepare PROGRAM=factorial   # Prepare for EVM
```

## Output

Generated `input.json` files can be used with `ethereum_verifier` repository for on-chain verification.

## License

Apache-2.0

