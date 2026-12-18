function report = test_distopf(name,counts)
% test_distopf - Compare BALADIN and MIPS on the same MATPOWER case.
%   test_distopf                         Check case9 with two regions.
%   test_distopf('case118')              Compare all saved region counts.
%   test_distopf('case118',5)            Select one count or a vector.
%   test_distopf('all')                  Run the six README examples.
%   report = test_distopf('case118')     Return the numerical results.
%
%   Each row gives the objective and maximum violation in p.u. for both
%   solvers. MIPS runs once per network. Check mips_passed before using
%   its objective, since the final violation may exceed the limit.
%   'all' also prints iteration counts and times in seconds. Parallel
%   time is an estimate from the sequential BALADIN run.
%
% See also run_distopf, benchmark_partitions, test_baladin.

restore = setup_baladin(); %#ok<NASGU>
if nargin == 0
    comparison = compare_mips_baladin('case9',2);
    check_case9(comparison);
elseif strcmpi(name,'all')
    if nargin > 1
        error('baladin:region','Specify a case name to select region counts.');
    end
    comparison = compare_examples();
else
    if nargin < 2, counts = []; end
    comparison = compare_mips_baladin(name,counts);
end

if nargout == 0
    print_comparison(comparison);
    if nargin > 0 && strcmpi(name,'all')
        print_times(comparison);
    end
else
    report = comparison;
end
end

function check_case9(row)
% Keep the nine-bus comparison as a quick regression test.
assert(row.baladin_passed && row.mips_passed,'The case9 comparison failed.')
assert(row.regions == 2 && row.tie_lines == 2)
assert(row.df <= 1e-5,'The two case9 generation costs disagree.')
end

function rows = compare_examples()
% Select one saved partition per example, including the large networks.
rows = [
    compare_mips_baladin('case9',             2)
    compare_mips_baladin('case118',           5)
    compare_mips_baladin('case300',          10)
    compare_mips_baladin('case3375wp',       20)
    compare_mips_baladin('case13659pegase',  40)
    compare_mips_baladin('case_ACTIVSg70k',200)
];
end

function print_comparison(rows)
fmt = '%-16s %7s %15s %13s %15s %13s\n';
fprintf(fmt,'Case','Regions','BALADIN obj.','Viol. (p.u.)','MIPS obj.','Viol. (p.u.)')
for i = 1:height(rows)
    [obj,viol] = format_solution(rows.baladin_cost(i),rows.baladin_viol(i));
    [ref,ref_viol] = format_solution(rows.mips_cost(i),rows.mips_viol(i));
    fprintf(fmt,rows.case_name(i),num2str(rows.regions(i)),obj,viol,ref,ref_viol)
end
end

function print_times(rows)
% BALADIN sums the regional and coordination work. MATPOWER reports
% the elapsed time of runopf, including its model and result processing.
fprintf('\n%-16s %7s %13s %12s %17s %10s %12s\n', ...
    'Case','Regions','BALADIN iter.','Serial (s)','Parallel est. (s)','MIPS iter.','MIPS OPF (s)')
for i = 1:height(rows)
    fprintf('%-16s %7d %13d %12.4f %17.4f %10d %12.4f\n', ...
        rows.case_name(i),rows.regions(i),rows.baladin_iterations(i), ...
        rows.baladin_serial_s(i),rows.baladin_parallel_est_s(i), ...
        rows.mips_iterations(i),rows.mips_time_s(i))
end
end

function [obj,viol] = format_solution(cost,violation)
if isfinite(cost)
    obj = sprintf('%.4f',cost);
    viol = sprintf('%.2e',violation);
else
    obj = '✗';
    viol = '✗';
end
end
