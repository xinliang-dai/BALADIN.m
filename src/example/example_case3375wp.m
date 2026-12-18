%% Tie lines in the 20-region Polish network
[results, flag] = run_distopf('case3375wp', 20);
assert(flag, results.baladin.message)

% MATPOWER branch endpoints are bus IDs. Look up their row positions
% before comparing region labels, even when IDs are not consecutive.
define_constants;
[~,ends] = ismember(results.branch(:,[F_BUS T_BUS]),results.bus(:,BUS_I));
region = results.baladin.region;
% MATPOWER excludes one bus in this case. Its region label is zero.
active = results.branch(:,BR_STATUS)>0 & all(region(ends)>0,2);
ties = active & region(ends(:,1))~=region(ends(:,2));
assert(nnz(ties)==results.baladin.tie_lines)
disp(results.branch(find(ties,5),[F_BUS T_BUS PF PT]))
