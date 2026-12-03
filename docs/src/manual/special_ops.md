# Special Operations

MIMIQ offers further possibilities to create circuits, such as new gate declarations, or wrappers for common combinations of gates.


## Gate Declaration & Gate Calls

Using MIMIQ you can define your own gates with a given name, arguments and instructions.
For examples if you wish to apply an `H` gate followed by an `RX` gate with a specific argument for the rotation you can use [`GateDecl`](@ref) or `@gatedecl` as follows:

```@example special_op
using MimiqCircuits # hide
@gatedecl ansatz(rot) begin
    @on GateH() q=1
    @on GateRX(rot) q=2
end
```

Here, `ansatz` is the name that will be shown when printing or drawing the circuit and the variable name for the declaration. Then `ansatz(...)` is how we instantiate the gate and `(rot)` defines the gate parameters.

Inside the declaration, each `@on` line adds one instruction: an operation followed by its targets, given as `q=` for qubits, `c=` for classical bits and `z=` for Z-register variables. The qubit indices are local to the gate, so `q=1` is the first qubit the gate is applied to. See the [Circuit DSL](dsl.md) page for the full syntax.

After declaration you can add it to your circuit using [`push!`](@ref).

```@example special_op
circuit = Circuit() # hide
push!(circuit, ansatz(pi), 1, 2)
```

!!! note
    A gate declared with [`GateDecl`](@ref) must be unitary.

!!! note
    `ansatz` is an object of type [`GateDecl`](@ref), whereas `ansatz(pi)` is of type [`GateCall`](@ref).

Creating a gate declaration allows you to add easily the same sequence of gates in a very versatile way and manipulate your new gate like you would with any other gate. This means that you can combine it with other gates via [`Control`](@ref), add noise to the whole block in one call, use it as an operator for [`ExpectationValue`](@ref), use it within an [`IfStatement`](@ref) or [`WhileStatement`](@ref), etc. See [unitary gates](unitary_gates.md), [non-unitary operations](non_unitary_ops.md), and [noise](noise.md) pages.

For example, here is how to add noise to the previous gate declaration:

```@example special_op
circuit = Circuit()
my_gate = ansatz(pi)
push!(circuit, my_gate, 1, 2)

## Add noise to the gate declared
add_noise!(circuit, my_gate, Depolarizing2(0.1))

draw(circuit)
```

You can use it in an [`IfStatement`](@ref) as follows:

```julia
IfStatement(my_gate, bs"111")
```

Similarly, you can also use it in a [`WhileStatement`](@ref):

```julia
WhileStatement(my_gate, bs"111")
```

Note that this type of combined operation does not work if we pass a circuit as an argument, instead of a declared gate (more precisely, a [`GateCall`](@ref), see note above).

## Blocks of Instructions

Blocks in MIMIQ allow you to encapsulate a collection of quantum operations as a reusable unit. They're particularly useful when you want to group instructions together that implement a specific algorithm or subroutine.

A `Block` can be created in several ways:

```julia
# Empty block with specified dimensions
Block(num_qubits, num_bits, num_variables)

# From an existing circuit
Block(circuit)

# From a vector of instructions
Block(instructions)

# Empty block with named parameters
Block(; nq=2, nc=1, nz=0)
```

Unlike gate declarations that create new gates, blocks simply group existing instructions without restriction on their nature or type.

### Example: Error Correction Code Block

```julia
using MimiqCircuits

# Create a simple error detection code block
error_detection = let c = Circuit()
    push!(c, GateCX(), 1, 2)
    push!(c, GateCX(), 1, 3)
    push!(c, MeasureZ(), 2, 1)  # Measure qubit 2 to bit 1
    push!(c, MeasureZ(), 3, 2)  # Measure qubit 3 to bit 2
    push!(c, IfStatement(GateX(), bs"01"), 1, 1, 2)  # Error correction
    push!(c, IfStatement(GateX(), bs"10"), 1, 1, 2)  # Error correction
    Block(c)
end

# Use the block in a larger circuit
main_circuit = Circuit()
push!(main_circuit, error_detection, 1, 2, 3, 1, 2)
push!(main_circuit, GateH(), 1)
push!(main_circuit, error_detection, 1, 2, 3, 1, 2)
```

### Working with Blocks

Blocks have fixed dimensions (number of qubits, bits, and z-variables) when created. Any operations added to the block must respect these dimensions.

```julia
b = Block(2, 1, 0)  # A block with 2 qubits, 1 bit, and 0 z-variables
push!(b, GateH(), 1)  # Add Hadamard gate on first qubit
push!(b, GateX(), 2)  # Add X gate on second qubit
push!(b, GateCNOT(), 1, 2)  # Add CNOT between qubits
```

Trying to add operations that use more resources than the block dimensions will result in an error:

```julia
push!(b, GateH(), 3)  # Error: Qubits out of range for a block
```

Blocks can be iterated over, indexed, and have a length just like circuits:

```julia
length(b)  # Number of instructions in the block
b[1]       # First instruction in the block
```

### Block Declarations

A [`Block`](@ref) has fixed parameters. To reuse the same block with different
angles, declare it with [`@blockdecl`](@ref) (or [`BlockDecl`](@ref)). Like a gate
declaration it takes symbolic arguments, but its body can hold any instruction:
measurements, resets, noise, classical operations and conditionals.

```@example special_op
# `θ` is the argument; `c=1` is the first bit the block writes to.
@blockdecl syndrome(θ) begin
    @on GateRX(θ) q=1
    @on GateCX() q=(1, 2)
    @on Measure() q=2 c=1
end

# Each call fixes the angle and picks the qubits and bits it acts on.
circuit = Circuit()
push!(circuit, syndrome(0.1), 1, 2, 1)
push!(circuit, syndrome(0.2), 3, 4, 2)
```

Every call refers to the same declaration, so a block used many times is stored
and serialized only once. [`decompose_step`](@ref) expands the calls:

```@example special_op
decompose_step(circuit)
```

### When to use Blocks vs Gate Declarations

Use Blocks when you want to:

- Group instructions together for organization
- Reuse a sequence of operations multiple times
- Apply a group of operations to different sets of qubits
- Reuse a parametric group of non-unitary operations, with [`@blockdecl`](@ref)

Use Gate Declarations when you want to:

- Define a new unitary operation with a specific name
- Create a parameterized gate that can be reused with different parameters
- Apply advanced operations like control, noise, or measurement to the entire gate as a unit

## Repeated Operations

The `Repeat` operation allows you to apply the same quantum operation multiple times. This can be particularly useful for algorithms that require iterative application of the same operation, such as quantum walks or amplitude amplification.

### Creating Repeated Operations

There are two main ways to create repeated operations:

```julia
# Using the Repeat constructor
Repeat(n, operation)  # Apply operation n times

# Using the repeat function (recommended)
repeat(n, operation)  # Also applies operation n times, with automatic simplification
```

The repeat function offers automatic simplification where possible, so it's generally preferred over the direct constructor.

## Composite Gates

MIMIQ provides a list of composite gates to facilitate the circuit building process.
Here is the full list of generalized gates available on MIMIQ: [`QFT`](@ref), [`PhaseGradient`](@ref), [`PolynomialOracle`](@ref), [`Diffusion`](@ref), [`PauliString`](@ref).

These composite gates are different from the other gates in that the number of targeted qubits is variable and require user input.

### Pauli String

A [`PauliString`](@ref) is an ``N``-qubit tensor product of Pauli operators of the form

```math
P_1 \otimes P_2 \otimes P_3 \otimes \ldots \otimes P_N,
```

where each ``P_i \in \{ I, X, Y, Z \}`` is a single-qubit Pauli operator, including the identity.

To create an operator using [`PauliString`](@ref) we simply pass as argument the Pauli string written as a `String`:

```@example special_op
circuit = Circuit() # hide
push!(circuit, PauliString("IXYZ"), 1, 2, 3, 4)
```

You can give it an arbitrary number of Pauli operators.

### Generalized Pauli Rotations

A generalized Pauli rotation is a rotation around the axis of a given multi qubit Pauli string. It is defined as

```math
\exp{-\imath \frac{\theta}{2} P_1 \otimes P_2 \otimes P_3 \otimes \ldots \otimes P_N},
```

where  each ``P_i \in \{ I, X, Y, Z \}`` is a single-qubit Pauli operator, including the identity.

To create a generalized Pauli rotation we can use the [`RPauli`](@ref) gate. The syntax is similar to the [`PauliString`](@ref) gate, but we need to add the rotation angle as an argument, e.g. `RPauli(pauli"IXYZ", 1.23)`.

```@example special_op
circuit = Circuit() # hide
push!(circuit, RPauli(pauli"IXYZ", 1.23), 1, 2, 3, 4)
```

A special case of a generalized Pauli rotation is the case where all Pauli operators are ``Z``. For this case MIMIQ defines another generalized gate `GateRNZ(num_qubits, theta)`. It is equivalent to `RPauli(pauli"ZZZZ", theta)` however sometimes it can be treated differently by the simulators, and executed faster, using specialized algorithms (`GateRNZ` is a multi-qubit diagonal gate). For example `RPauli` will be decomposed into single qubit gates, while `GateRNZ` will be executed as a single gate.

```@example special_op
circuit = Circuit() # hide
push!(circuit, GateRNZ(4, 1.23), 1, 2, 3, 4)
```

### Quantum Fourier Transform

The [Quantum Fourier transform](https://en.wikipedia.org/wiki/Quantum_Fourier_transform) is a circuit used to realize a linear tranformation on qubits and is a building block of many larger circuits such as [Shor's algorithm](https://en.wikipedia.org/wiki/Shor%27s_algorithm) or the [quantum phase estimation](https://en.wikipedia.org/wiki/Quantum_phase_estimation_algorithm).

The QFT maps an arbitrary quantum state ``\ket{x} = \sum_{j = 0}^{N-1} x_{j}\ket{j}``
to a quantum state ``\sum_{k=0}^{N-1} y_{k}\ket{k}`` according to the formula

```math
\begin{aligned}
y_{k} = \frac{1}{\sqrt{N}} \sum_{j=0}^{N-1} x_{j}w_{N}^{-jk}
\end{aligned}
```

where ``w_N = e^{2\pi i / N}``.

In MIMIQ the [`QFT`](@ref) gate allows you to quickly implement a QFT in your circuit on an arbitrary ``N`` number of qubits.
You can instantiate the QFT gate by giving it the number of qubits you want to use `QFT(N)`
and you can add it like any other gate in the circuit.

```@example special_op
circuit = Circuit() # hide
push!(circuit, QFT(5), 1:5...)
```

This will add a 5 qubits QFT to the first five qubits of your circuit.

### Phase Gradient

A phase gradient gate applies a phase shift to a quantum register of ``N`` qubits, where each computational basis state ``\ket{k}`` experiences a phase proportional to its integer value ``k``:

```math
\begin{aligned}
\operatorname{PhaseGradient} =
\sum_{k=0}^{N-1} \mathrm{e}^{i \frac{2 \pi}{N} k} \ket{k}\bra{k}
\end{aligned}
```

To use it you can simply give it the number of qubit targets and add it to the circuit like the following examples:

```@example special_op
circuit = Circuit() # hide
push!(circuit, PhaseGradient(5), 1:5...)
```

This will add a 5 qubits [`PhaseGradient`](@ref) to the first 5 qubits of the quantum register.

### Polynomial Oracle

!!! warning
    This gate can only be used with the state vector simulator and not with MPS, because of ancillas qubit use.

The [`PolynomialOracle`](@ref) is a quantum oracle for a polynomial function of two registers.
It applies a ``\pi`` phase shift to any basis state which satifies ``a xy + bx + cy + d == 0``, where ``\ket{x}`` and ``\ket{y}`` are the states of the two registers.

Here is how to use the [`PolynomialOracle`](@ref):

```@example special_op
circuit = Circuit() # hide
push!(circuit, PolynomialOracle(5,5,1,2,3,4), 1:10...)
```

The arguments for [`PolynomialOracle`](@ref) follow this order: ``N_x`` (size of ``x`` register), ``N_y`` (size of ``y`` register), ``a``, ``b``, ``c``, ``d``, see definitions above.

### Diffusion

The [`Diffusion`](@ref) operator corresponds to [Grover's diffusion operator](https://en.wikipedia.org/wiki/Grover%27s_algorithm). It implements the unitary transformation.

```math
H^{\otimes n} (1-2\ket{0^n} \bra{0^n}) H^{\otimes n}
```

Here is how to use [`Diffusion`](@ref):

```@example special_op
circuit = Circuit() # hide
push!(circuit, Diffusion(10), 1:10...)
```

Again, you need to give the number of targets and the index of the targets.

### More about composite gates

All composite gates can be decomposed with [`decompose`](@ref) to extract the implementation (except for [`PolynomialOracle`](@ref)).

```@example special_op
decompose(QFT(5))
```

## Barrier

Barrier is a Non-op operation that does not affect the quantum state, but prevents compression or optimization across the execution.
As of now [`Barrier`](@ref) is only useful when combined with the MPS backend.

To add barriers to the circuit you can use the [`Barrier`](@ref) operation:

```@example special_op
circuit = Circuit() # hide 
push!(circuit, GateX(), 1)

# Apply the Barrier on one qubit.
push!(circuit, Barrier(1), 1)

# Add a Gate between barriers
push!(circuit, GateX(), 1)
push!(circuit, GateX(), 1)

# apply individual barriers on multiple qubits
push!(circuit, Barrier(1), 1:3)

#Add gates between barriers
push!(circuit, GateX(), 1:3)

# Apply one general Barrier on multiple qubits (is effectively the same as above)
push!(circuit, Barrier(3), 1, 2, 3)

draw(circuit)
```

In the example above when executing the second and third `X` gates can be compressed as one `ID` operator but the first and fourth `X` gate will not be merged with the others.
