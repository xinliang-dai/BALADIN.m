function report = test_distopf(name,counts)
% test_distopf - Compare BALADIN and MIPS on the same MATPOWER case.
%   test_distopf                         Check case9 with two regions.
%   test_distopf('case118')              Compare all saved region counts.
%   test_distopf('case118',5)            Select one count or a vector.
%   test_distopf('all')                  Run the six README examples.
%   report = test_distopf('case118')     Return the numerical results.
%
%   The screen shows a status for each solver. The returned table keeps
%   one row per partition. df is NaN unless both solvers passed.
%   MIPS runs once per network. A failed check can still have a cost.
%   Call the solvers directly to see repeated singular matrix warnings.
%   With no output argument, 'all' also prints iterations and seconds.
%   BALADIN runs serially. Its parallel estimate assumes one worker per
%   region and counts the slowest region plus coordination each iteration.
%   MIPS OPF includes model setup and result processing in MATPOWER.
%
% See also run_distopf, benchmark_partitions, test_baladin.

restore = setup_baladin(); %#ok<NASGU>
% A failing partition can produce hundreds of identical matrix warnings.
% Limit this change to the comparison and restore both settings on error.
near = warning('off','MATLAB:nearlySingularMatrix');
singular = warning('off','MATLAB:singularMatrix');
restore_warnings = onCleanup(@() warning([near singular]));
if nargin == 0
    comparison = compare_mips_baladin('case9',2);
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
if nargin == 0, check_case9(comparison); end
end

function check_case9(row)
% Keep the nine-bus comparison as a quick regression test.
assert(row.baladin_passed && row.mips_passed, ...
    'case9 failed. BALADIN %s, MIPS %s.',row.baladin_status,row.mips_status)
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

function print_times(rows)
fprintf('\n%-16s %7s %13s %12s %17s %10s %12s\n', ...
    'Case','Regions','BALADIN iter.','Serial (s)','Parallel est. (s)','MIPS iter.','MIPS OPF (s)')
for i = 1:height(rows)
    fprintf('%-16s %7d %13d %12.4f %17.4f %10d %12.4f\n', ...
        rows.case_name(i),rows.regions(i),rows.baladin_iterations(i), ...
        rows.baladin_serial_s(i),rows.baladin_parallel_est_s(i), ...
        rows.mips_iterations(i),rows.mips_time_s(i))
end
fprintf('\nBALADIN runs serially. Serial sums regional work and coordination.\n')
fprintf('Parallel est. counts the slowest region plus coordination per iteration, with no parallel overhead.\n')
fprintf('MIPS OPF includes model setup and result processing. Both BALADIN columns exclude them.\n')
if any(~rows.baladin_passed | ~rows.mips_passed)
    fprintf('Check Status above. Compare times only when both solvers passed.\n')
end
end
