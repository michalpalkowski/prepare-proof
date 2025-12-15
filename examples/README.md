# Examples Directory

This directory contains example Cairo programs and generated `input.json` files for EVM verification.

## Structure

Examples are organized by program and layout:

```
examples/
├── fibonacci/
│   ├── fibonacci.cairo
│   ├── fibonacci_compiled.json
│   └── fibonacci_input.json
├── factorial/
│   ├── factorial.cairo
│   ├── factorial_compiled.json
│   └── factorial_input.json
├── fibonacci-starknet/
│   └── input.json          # Generated for starknet layout
├── factorial-starknet/
│   └── input.json          # Generated for starknet layout
├── fibonacci-recursive_with_poseidon/
│   └── input.json          # Generated for recursive_with_poseidon layout
├── factorial-recursive_with_poseidon/
│   └── input.json          # Generated for recursive_with_poseidon layout
├── fibonacci-bootloader-starknet/
│   └── input.json          # Bootloader proof for starknet layout
├── factorial-bootloader-starknet/
│   └── input.json          # Bootloader proof for starknet layout
├── fibonacci-bootloader-recursive_with_poseidon/
│   └── input.json          # Bootloader proof for recursive_with_poseidon layout
└── factorial-bootloader-recursive_with_poseidon/
    └── input.json          # Bootloader proof for recursive_with_poseidon layout
```

## Generating Examples

### Generate all recursive_with_poseidon examples:
```bash
make generate-all-recursive
```

### Generate specific example:
```bash
# Simple proof
make simple-flow PROGRAM=fibonacci LAYOUT=recursive_with_poseidon

# Bootloader proof
make bootloader PROGRAM=factorial LAYOUT=recursive_with_poseidon
```

### Update examples from work directory:
```bash
make update-examples
```

## Using Examples in Ethereum Verifier

Copy the `input.json` files to `ethereum_verifier/examples/` directory and use them for testing:

```bash
# In ethereum_verifier
cp ../prepare-proof/examples/fibonacci-recursive_with_poseidon/input.json examples/
make test-program PROGRAM=fibonacci-recursive_with_poseidon
```

