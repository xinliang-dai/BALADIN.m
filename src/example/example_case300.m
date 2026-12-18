%% Generator dispatch on the 300-bus network
[results, flag] = run_distopf('case300', 10);
assert(flag, results.baladin.message)

% The first column is the bus ID. Dispatch is in MW and MVAr.
define_constants;
disp(results.gen(:,[GEN_BUS PG QG]))
