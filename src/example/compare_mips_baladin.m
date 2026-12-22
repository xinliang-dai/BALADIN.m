function report = compare_mips_baladin(name,counts)
% compare_mips_baladin - Compare distributed and centralized AC OPF.
%   report = compare_mips_baladin('case118');
%   report = compare_mips_baladin('case1354pegase',10);
%
%   MIPS solves the original network once. BALADIN solves each requested
%   partition. Omit counts to use all packaged counts for the case.
%   mips_passed includes the final feasibility check. A converged MIPS
%   point keeps its objective and violation even when that check fails.
%   Check baladin_status and mips_status before using either cost.
%
% See also benchmark_partitions, mips_reference, test_distopf.

if nargin<1, name = 'case118'; end
if nargin<2, counts = []; end
d = benchmark_partitions(name,counts);
[ref,pass,viol,settings] = mips_reference(name);

% Compare costs only when both solutions satisfy the feasibility check.
report = d(:,{'case_name','regions','tie_lines'});
report.baladin_passed = d.passed;
report.baladin_cost = d.cost;
report.baladin_viol = d.viol_pu;
report.baladin_iterations = d.iterations;
report.baladin_serial_s = d.serial_s;
report.baladin_parallel_est_s = d.parallel_est_s;

% Reuse the centralized run for every partition of this network.
report.mips_iterations = repmat(ref.raw.output.iterations,height(d),1);
report.mips_time_s = repmat(ref.et,height(d),1);
report.mips_passed = repmat(pass,height(d),1);
report.mips_cost = nan(height(d),1);
report.mips_viol = repmat(viol,height(d),1);
if ref.success && isfinite(ref.f)
    report.mips_cost(:) = ref.f;
end

% Keep measurements on rejected rows, but never compare rejected costs.
both = d.passed & pass;
report.df = nan(height(d),1);
if any(both)
    gap = abs(d.cost(both)-ref.f);
    if ref.f~=0, gap = gap/abs(ref.f); end
    report.df(both) = gap;
end

% Append the new fields so existing columns stay in their original order.
report.baladin_status = d.outcome;
report.mips_status = repmat(mips_status(ref,pass),height(d),1);
report.baladin_message = d.status;
report.start = repmat(settings.start,height(d),1);
report.max_iter = repmat(settings.max_iter,height(d),1);
report.feasibility_tol = repmat(settings.feasibility_tol,height(d),1);
end

function status = mips_status(ref,pass)
% MIPS exit codes distinguish two reasons for an unsuccessful solve.
if pass
    status = "Passed";
elseif ref.success && isfinite(ref.f)
    status = "Failed check";
elseif ref.raw.info == 0
    status = "Iteration limit";
elseif ref.raw.info == -1 || ~isfinite(ref.f)
    status = "Numerical failure";
else
    status = "Did not converge";
end
end
