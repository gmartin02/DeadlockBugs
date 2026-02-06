# DeadlockBugs
## TinyTPU
Currently does not have any bugs in it, strictly just the TinyTPU architecture with the necessary files to load into JasperGold

## 3-Node Circular Token Ring Deadlock

### Overview
This example demonstrates a **circular wait deadlock** in a 3-module token/grant ring.  
All modules continuously request progress, yet the system **deadlocks permanently after reset**.

The bug is subtle, simulation-friendly, and reliably detected using **formal liveness properties**.

---

### Design
Three identical nodes are connected in a ring:

A → B → C → A 

Each node forwards a grant/token to the next node.

---

### Root Cause
The deadlock is caused by this line in `ring_node_bug`:

```verilog
grant_out <= want && grant_in && next_has_grant;
```

Each node requires the next node to already have a grant before forwarding its own, creating a circular wait:
- A waits on C
- B waits on A
- C waits on B

After reset, all grants are 0 and no node can become the first mover.

---

### Deadlock Behavior
After reset deassertion:
- wantA, wantB, wantC remain high
- gA_out, gB_out, gC_out remain 0
- No progress is ever made

### Formal Detection

A liveness assertion checks that if all nodes want progress, some grant must eventually occur:

```systemverilog
assert property (
  (wantA && wantB && wantC)
  |-> ##[0:$] (gA || gB || gC)
);
```
❌ This assertion fails, proving the deadlock.

### Fix
Remove the circular dependency:

```verilog
grant_out <= want && grant_in;
```

After this change, the liveness assertion passes.

---

### Deadlock Type
Circular wait / token-ring deadlock