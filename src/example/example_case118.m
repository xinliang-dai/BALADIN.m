%% Five regions on the 118-bus network
% The second input selects a row in case118.csv. Try 2 for a coarser split.
[results, flag] = run_distopf('case118', 5);
assert(flag, results.baladin.message)

% Show bus IDs and region labels in the original MATPOWER bus order.
define_constants;
disp([results.bus(:,BUS_I), results.baladin.region])
