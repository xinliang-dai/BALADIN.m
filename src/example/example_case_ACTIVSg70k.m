%% Divide the 70,000-bus system into 200 regions
% This solve takes several minutes. The CSV contains the bus labels.
[results, flag] = run_distopf('case_ACTIVSg70k', 200);
assert(flag, results.baladin.message)

% Count only in-service buses. Each appears in exactly one region.
d = results.baladin;
sizes = accumarray(d.region(d.region>0),1);
fprintf('Buses per region (min, mean, max)  %d  %.1f  %d\n', ...
    min(sizes), mean(sizes), max(sizes))
fprintf('%d regions | %d tie lines | %d iterations | Violation %.2E p.u.\n', ...
    d.regions, d.tie_lines, d.iterations, d.viol)
