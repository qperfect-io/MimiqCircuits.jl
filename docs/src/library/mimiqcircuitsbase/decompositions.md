# Decompositions

```@autodocs
Modules = [MimiqCircuitsBase]
Private = false
Pages = [
    "decomposition/abstract.jl",
    "decomposition/decompose.jl",
    "decomposition/decompose_step.jl",
    "decomposition/basis/canonical.jl",
    "decomposition/basis/clifford_t.jl",
    "decomposition/basis/openqasm.jl",
    "decomposition/basis/rotation_cz.jl",
    "decomposition/basis/stim.jl",
    "decomposition/rules/canonical.jl",
    "decomposition/rules/gridsynth/gridsynth.jl",
    "decomposition/rules/solovay_kitaev.jl",
    "decomposition/rules/special_angle.jl",
    "decomposition/rules/to_z_rotation.jl",
    "decomposition/rules/toffoli_to_clifford_t.jl",
    "decomposition/rules/zyz.jl",
    "decomposition/basis/flattened.jl",
    "decomposition/rules/flatten_containers.jl",
    "decomposition/basis/rule.jl",
]
```

## Ancillas

```@autodocs
Modules = [MimiqCircuitsBase]
Private = false
Pages = ["circuit/ancillas.jl"]
```

## Pauli-based computation

```@autodocs
Modules = [MimiqCircuitsBase]
Private = false
Pages = ["circuit/paulibased.jl"]
```
