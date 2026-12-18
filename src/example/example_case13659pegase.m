%% Feasibility of the 40-region PEGASE solution
[results, flag] = run_distopf('case13659pegase', 40);
assert(flag, results.baladin.message)

% Inspect agreement of the voltage copies and the original AC equations.
d = results.baladin;
disp([d.iterations, d.max_iter])
disp([d.checks.consensus_pu, d.checks.balance_pu])
