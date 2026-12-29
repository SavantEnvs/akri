/* Linked first (via -Zpre-link-arg) so the binary's first compilation unit is DWARF 3: rustc's ASan
   runtime and std carry newer DWARF that we cannot recompile, and the contract probes the first CU. */
int akri_dwarf3_anchor = 0;
