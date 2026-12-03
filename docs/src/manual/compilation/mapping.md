# Circuit Mapping

A circuit can apply a two-qubit gate to any pair of qubits. A device can only
apply it to pairs of sites that interact: neighbours on a chip, or atoms within
an interaction radius. [`map_circuit`](@ref) rewrites a circuit for such a device.
It places each qubit on a site and adds SWAP gates where an operation acts on
sites that do not interact.

## Describing the device

A [`MappingTarget`](@ref) lists the sites of the device and the pairs that
interact. Sites are numbered from 1.

```@example mapping
using MimiqCircuits # hide
# Four sites in a row: 1-2, 2-3 and 3-4 interact.
line = MappingTarget(4, [(1, 2), (2, 3), (3, 4)])
```

[`line_target`](@ref), [`ring_target`](@ref) and [`grid_target`](@ref) build the
common layouts:

```@example mapping
line_target(4) == line
```

For devices defined by geometry, such as neutral atoms, give the positions of the
sites and an interaction radius. Two sites interact when they are at most
`radius` apart.

```@example mapping
# Three atoms on a line, 1 apart, and a fourth 1.5 away from the last one.
atoms = MappingTarget([(0, 0), (1, 0), (2, 0), (3.5, 0)], 1.0)
atoms.edges
```

## Mapping a circuit

This circuit prepares a GHZ state with every CX controlled by qubit 1, so qubit 1
has to interact with all the others:

```@example mapping
c = Circuit()
push!(c, GateH(), 1)
push!(c, GateCX(), 1, 2:4)
push!(c, Measure(), 1:4, 1:4)
```

On a line of four sites this is not possible without moving qubits.
[`check_mapped`](@ref) says which instruction is the first to break:

```@example mapping
try
    check_mapped(c, line)
catch e
    showerror(stdout, e)
end
```

[`map_circuit`](@ref) returns a [`MappingResult`](@ref). Pass a `seed` to get the
same result every time.

```@example mapping
result = map_circuit(c, line; seed=42)
result.circuit
```

In the mapped circuit, qubit indices are sites. The result also records where
each qubit starts and ends, and where the SWAPs were added:

```@example mapping
# Site of each qubit before and after the circuit.
result.initial_layout, result.final_layout
```

```@example mapping
# Indices of the inserted SWAPs in `result.circuit`.
result.inserted_swaps
```

The measurements follow the qubits, so they still write each qubit's outcome to
the same bit as in the original circuit.

## Options

- `seed`: the same seed gives the same result. Without one a seed is drawn at
  random and stored in `result.seed`.
- `trials`: the number of starting layouts to try (default 10). The result with
  the fewest SWAPs is kept.
- `initial_layout`: a vector giving the site of each qubit. It skips the layout
  search, and only the routing runs.

A circuit whose interactions already fit the device is placed without SWAPs.

## Operations on more than two qubits

By default a device runs operations on at most two qubits. Set `max_arity` on the
target to allow wider ones. `map_circuit` keeps them whole and places them on
sites that all interact with each other:

```@example mapping
# A 2×2 grid of atoms; with radius √2 every site interacts with every other.
square = grid_target(2, 2; radius=sqrt(2), max_arity=3)

c3 = push!(Circuit(), GateCCX(), 1, 2, 3)
map_circuit(c3, square; seed=1).circuit
```

`map_circuit` throws on operations wider than `max_arity`. Decompose them first,
for example with [`decompose`](@ref) and a basis such as [`RXRZCZBasis`](@ref).
