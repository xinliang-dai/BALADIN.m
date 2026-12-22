function report = test_baladin(print_level)
% test_baladin - Check the serial solver against MATPOWER and finite differences.
% ::
%
%   test_baladin
%   report = test_baladin()
%   report = test_baladin(0)
%
%   The default prints only the benchmark table and completion message.
%   Level 0 suppresses both. Level 5 also prints the solver iterations.
%
%   Runs seven benchmarks from both voltage starts and checks the saved
%   partitions, regional maps, derivatives, numbering, limits and invalid inputs.
%   A parallel tie-line test checks the core rows of the regional Ybus
%   matrices and the number of independent voltage copies.
%   A three-region case compares each local constraint with the unsplit
%   MATPOWER network and checks the signs of the consensus equations.
%   On case9, the recovered coordination direction must satisfy all the
%   Newton equations before eliminating slacks and local multipliers.
%   Additional RTE checks exercise partition loading and bus injections
%   without requiring a converged OPF on those larger networks.
%   MIPS is used only to compute the independent reference solutions.
%   Each case uses the same numerical stopping tolerance for both solvers.
%   Their residuals use different scaling, so both solutions must also
%   pass the same network feasibility check in per unit.
%
%   The printed rows and returned table summarize flat starts. Costs,
%   df and viol use %.5E, %.2E and %.2E. Times print to four decimal
%   places in seconds. The returned table keeps full precision.
%     df    Absolute cost difference divided by the absolute MIPS cost.
%           When the reference is zero, use the absolute difference.
%     viol  Largest distributed constraint violation in per unit.
%           The default feasibility check accepts viol <= 5.00E-05.
%     et    Serial regional and coordinator time in seconds.
%     et_parallel_est  Slowest region per iteration plus coordination,
%                      assuming one worker per region and no communication cost.
%     et_matpower      Elapsed seconds reported by MATPOWER runopf, including
%                      case loading, model setup, MIPS and result conversion.
%
%   Both starts and two modified case9 examples must match the MIPS
%   cost to df <= 1.00E-05. Three one-iteration case9 runs check the reported
%   voltage, generator and line violations against the input limits.
%
% See also setup_baladin, run_distopf, baladin_options, runopf.

if nargin < 1, print_level = 1; end
% Restore the caller's search path when the tests finish.
restore = setup_baladin(); %#ok<NASGU>
[summary,baseline] = check_benchmarks(print_level);
if print_level > 0, print_benchmarks(summary,baseline.baladin); end

% Test the public driver before adding the internal OPF model folders.
areas = baseline.baladin.region;
quiet = baladin_options('print_level',0);
check_limits(areas,baseline.f,quiet);
check_violated_limits(areas);
check_numbering(baseline,quiet);
check_partitions(baseline,quiet);
check_region_counts();
check_feasibility_tolerance();
check_comparison();
check_iteration_limit(areas);
check_invalid_inputs(areas);
check_print_level();
check_models(baseline);

if print_level > 0
    fprintf('Completed %d cases from both starts, cost and limit checks, derivatives and edge cases.\n', height(summary));
end
if nargout, report = summary; end
end

function [report,baseline] = check_benchmarks(print_level)
% One row per network. Keep case9 for the later tests of modified cases.
names = {'case9','case14','case30','case57','case118','case300','case1354pegase'};
expected = [2 2 3 3 5 10 10];
columns = {'regions','iterations','cost','reference','df','viol','gap', ...
    'balance_pu','consensus_pu','et','et_parallel_est','et_matpower'};
summary = zeros(numel(names),numel(columns));
opt = baladin_options('print_level',print_level);
% At level 1 the table replaces the individual solver summaries.
if print_level == 1, opt.print_level = 0; end
for k = 1:numel(names)
    [summary(k,:),r] = benchmark_case(names{k},expected(k),opt);
    if k == 1, baseline = r; end
end
report = array2table(summary,'RowNames',names,'VariableNames',columns);
end

function [row,flat] = benchmark_case(name,expected,opt)
% Both starts use the same partition and centralized reference. Report
% the flat start and keep the second solve as a regression check.
before = path;
[results, flag] = run_distopf(name,opt);
assert(strcmp(path,before),'BALADIN.m changed the caller''s search path.');
assert(flag && results.success,'%s failed. %s',name,results.baladin.message);
flat = results;
d = flat.baladin;
assert(d.feasibility_tol == 5e-5,'Unexpected default feasibility tolerance.');
assert(d.max_iter == 200,'Unexpected iteration limit for full options.');
assert(d.regions == expected);
if ismember(name,{'case57','case118','case300','case1354pegase'})
    check_saved_partition(name,d);
end
ref = run_reference(name,opt);
if strcmp(name,'case9'), check_solved_input(ref,d.region); end
df = compare_solution(flat,ref,[name ' (flat start)']);
assert(isscalar(ref.et) && isfinite(ref.et) && ref.et >= 0, ...
    '%s invalid MATPOWER elapsed time.',name);
row = [d.regions,d.iterations,flat.f,ref.f,df,d.viol,abs(flat.f-ref.f), ...
    d.checks.balance_pu,d.checks.consensus_pu,flat.et,d.et.parallel_estimate,ref.et];

opt.start = 'case';
[results, flag] = run_distopf(name,opt);
assert(flag == results.success && isequal(results.baladin.region,d.region));
compare_solution(results,ref,[name ' (case start)']);
end

function check_solved_input(ref,areas)
% Reuse the MIPS solution as input, then force a stop at a different point.
% The new point must carry its own diagnostics in both MATPOWER orderings.
define_constants;
ref.case_note = 'Keep this user field';
[results, flag] = run_distopf(ref,areas,baladin_options('print_level',0,'max_iter',1));
assert(~flag && ~results.success && results.baladin.iterations==1);
assert(strcmp(results.case_note,ref.case_note));
assert(~any(isfield(results,{'raw','om','x','mu','var','nle','nli','qdc'})));
for data = {results,results.order.int}
    m = data{1};
    assert(~any(m.bus(:,LAM_P:MU_VMIN),'all'));
    assert(~any(m.gen(:,MU_PMAX:MU_QMIN),'all'));
    assert(~any(m.branch(:,MU_SF:MU_ANGMAX),'all'));
end
check_reconstruction(results);
end

function check_saved_partition(name,d)
% Compare every saved area in input row order and the cut count.
data = saved_partition(name,d.regions);
assert(data(1)==d.regions && data(2)==d.tie_lines && isequal(data(3:end)',d.region), ...
    'Partition mismatch for %s.',name);
end

function data = saved_partition(name,regions)
% Read the packaged CSV independently of the driver's partition loader.
src = fileparts(fileparts(mfilename('fullpath')));
folder = fullfile(src,'data','partitions');
rows = readmatrix(fullfile(folder,[name '.csv']));
data = rows(rows(:,1)==regions,:);
assert(isrow(data),'Expected one %d-region assignment for %s.',regions,name);
end

function print_benchmarks(report,settings)
% Keep full precision in report. Round only the Command Window display.
fprintf('BALADIN flat start  |  Iteration limit %d  |  Violation limit %.2E p.u.\n', ...
    settings.max_iter,settings.feasibility_tol);
fprintf('%-15s %7s %6s %14s %12s %10s %12s %10s %17s %12s\n', ...
    'case','regions','iters','BALADIN.m cost','MIPS cost','df','viol (p.u.)', ...
    'Serial (s)','Parallel est. (s)','MIPS OPF (s)');
for k = 1:height(report)
    fprintf('%-15s %7d %6d %14.5E %12.5E %10.2E %12.2E %10.4f %17.4f %12.4f\n', ...
        report.Properties.RowNames{k},report{k,[1:6 10:12]});
end
end

function check_limits(areas,base_cost,opt)
% Tighten one tie line and fix one boundary voltage in separate solves.
define_constants;
mpc = loadcase('case9');
mpc.branch(5,RATE_A) = 20;
r = check_modified_case(mpc,areas,opt,'case9 (binding tie line)');
flow = abs(complex(r.branch(5,[PF PT]),r.branch(5,[QF QT])));
assert(abs(max(flow)-20)<1e-4 && r.f>base_cost);

% Only the owner enforces a fixed voltage. Enforcing it again on the
% copy would duplicate the equality after imposing consensus.
fixed = loadcase('case9');
fixed.bus(4,[VMIN VMAX]) = 1.04;
r = check_modified_case(fixed,areas,opt,'case9 (fixed boundary voltage)');
assert(abs(r.bus(4,VM)-1.04)<1e-7);
end

function results = check_modified_case(mpc,areas,opt,label)
% A changed limit needs a fresh MIPS reference for that same network.
[results, flag] = run_distopf(mpc,areas,opt);
assert(flag == results.success);
compare_solution(results,run_reference(mpc,opt),[label ' (' opt.start ' start)']);
end

function check_violated_limits(areas)
% Stop early so each changed limit has a measurable violation. Use the
% original input limits and the returned state to check the reported value.
define_constants;
base = loadcase('case9');
opt = struct('start','case','print_level',0,'max_iter',1);

m = base;
m.bus(5,[VMIN VMAX]) = [1.070 1.071];
[r,flag] = run_distopf(m,areas,opt);
v = r.bus(:,VM);
excess = max([m.bus(:,VMIN)-v; v-m.bus(:,VMAX)]);
check_excess(r,flag,'voltage_pu',excess);

m = base;
m.gen(2,[PMIN PMAX]) = [79 80];
[r,flag] = run_distopf(m,areas,opt);
power = r.gen(:,[PG QG]);
excess = max([m.gen(:,[PMIN QMIN])-power; power-m.gen(:,[PMAX QMAX])],[],'all');
check_excess(r,flag,'generation_mva',excess);

m = base;
m.branch(5,RATE_A) = 1;
[r,flag] = run_distopf(m,areas,opt);
% Recompute power at both ends from the bus voltages, then convert to MVA.
[Sf,St] = check_reconstruction(r);
rate = m.branch(:,RATE_A);
flow = m.baseMVA * max(abs(Sf),abs(St));
excess = max(flow(rate>0)-rate(rate>0));
check_excess(r,flag,'flow_mva',excess);
end

function check_excess(r,flag,field,expected)
assert(~flag && ~r.success && r.baladin.iterations == 1, ...
    'case9 %s expected a rejected first iteration.',field);
assert(isfinite(expected) && expected > 1e-8, ...
    'case9 did not produce a measurable %s violation.',field);
actual = r.baladin.checks.(field);
assert(abs(actual-expected) <= 1e-8, ...
    'case9 %s reported %.2E, expected %.2E.',field,actual,expected);
end

function [m,ids] = relabel_buses(m)
% Give case9 nonconsecutive bus IDs and update every reference to them.
define_constants;
ids = 10*m.bus(:,BUS_I)+7;
m.bus(:,BUS_I) = ids;
m.gen(:,GEN_BUS) = ids(m.gen(:,GEN_BUS));
m.branch(:,[F_BUS T_BUS]) = ids(m.branch(:,[F_BUS T_BUS]));
end

function check_numbering(baseline,quiet)
define_constants;
areas = baseline.baladin.region;
% Relabel and reorder the network. Region labels follow the input bus
% rows. Out-of-service equipment must remain in the external result.
m = relabel_buses(loadcase('case9'));
m.bus(:,VA) = 30;
m.branch(end+1,:) = m.branch(5,:);
m.branch(end,BR_STATUS) = 0;
m.gen(end+1,:) = m.gen(1,:);
m.gen(end,GEN_STATUS) = 0;
m.gencost(end+1,:) = m.gencost(1,:);
perm = [3 6 1 2 5 4 8 7 9];
m.bus = m.bus(perm,:);
m.bus(:,BUS_AREA) = areas(perm);
% An isolated row in the middle tests the difference between input row
% numbers and internal bus numbers. Only this row gets a zero region.
isolated = m.bus(1,:);
isolated([BUS_I BUS_TYPE]) = [999 NONE];
m.bus = [m.bus(1:3,:); isolated; m.bus(4:end,:)];
m.bus_name = cellstr("Bus " + string(m.bus(:,BUS_I)));
[results, flag] = run_distopf(m, [], quiet);
assert(flag && results.success && abs(results.f-baseline.f) < 1e-4);
assert(isequal(results.bus(:,BUS_I),m.bus(:,BUS_I)) && isequal(results.bus_name,m.bus_name));
assert(isequal(results.bus(4,:),isolated) && results.baladin.region(4)==0);
on = results.order.bus.status.on;
assert(isequal(results.baladin.region(on),areas(perm)));
assert(abs(results.bus(results.bus(:,BUS_TYPE)==REF,VA)-30) < 1e-8);
assert(all(results.gen(end,[PG QG]) == 0) && all(results.branch(end,PF:QT) == 0));
assert(norm(results.bus(on,VM)-baseline.bus(perm,VM),inf)<1e-6);
check_reconstruction(results);
end

function check_partitions(baseline,quiet)
% One region has no generators. The second partition has one bus per area.
for group = {[ones(6,1); 2*ones(3,1)], (1:9)'}
    [results, flag] = run_distopf('case9', group{1}, quiet);
    assert(flag == results.success);
    % An explicit partition must override the named default exactly.
    assert(isequal(results.baladin.region, group{1}), 'Custom partition was replaced.');
    compare_solution(results, baseline, 'case9 (custom partition)', quiet.tol);
end
end

function check_region_counts()
% A count also works on cases without an automatic example. Capture
% the normal summary so test_baladin(0) stays silent.
[~, results, flag] = evalc('solve_case(''case6ww'', 2);');
assert(flag && results.baladin.regions == 2 && results.baladin.tie_lines == 5);

% The two-region run should reproduce the packaged labels and case start.
% A partial options struct leaves the tested starting point unchanged.
opt = struct('print_level',0);
[results, flag] = run_distopf('case118',2,opt);
assert(flag && results.baladin.regions == 2);
assert(results.baladin.max_iter == 200);
check_saved_partition('case118',results.baladin);
history = results.baladin.history;
region = results.baladin.region;
opt.start = 'case';
[results, flag] = run_distopf('case118',region,opt);
assert(flag && isequaln(history,results.baladin.history));

% The five-region row is also the named example. Honor an explicit flat
% start for both strings and character vectors.
opt.start = 'flat';
[results, flag] = run_distopf("case118",5,opt);
assert(flag && results.baladin.tie_lines == 21);
history = results.baladin.history;
[results, flag] = run_distopf('case118',opt);
assert(flag && isequaln(history,results.baladin.history));

% Only 2 and 5 are packaged for case118. A missing count must not
% select the nearest row or fall back to the named example.
for count = [1, 2.5, 3, 10, NaN, Inf]
    must_reject(@() solve_case('case118',count), 'baladin:region');
end
must_reject(@() solve_case('case1888rte',15), 'baladin:region');
must_reject(@() solve_case(loadcase('case9'),2), 'baladin:region');
end

function check_feasibility_tolerance()
% With five regions, case118 converges with a mismatch near 8.27E-06 p.u.
% Tightening the final check should leave the KKT iterations unchanged.
opt = struct('print_level',0);
[results, flag] = run_distopf('case118',5,opt);
d = results.baladin;
assert(flag && results.success && d.converged && d.viol <= d.feasibility_tol);

% Equality is accepted, even at the full precision of the measured value.
opt.feasibility_tol = d.viol;
[same, flag] = run_distopf('case118',5,opt);
assert(flag && same.baladin.viol == opt.feasibility_tol);

opt.feasibility_tol = 5e-6;
[results, flag] = run_distopf('case118',5,opt);
assert(~flag && ~results.success && results.baladin.converged);
assert(d.viol > opt.feasibility_tol && d.viol == results.baladin.viol);
assert(isequaln(d.history,results.baladin.history));
end

function check_comparison()
% A returned table should be silent and preserve both solver decisions.
before = warning;
[text,row] = evalc('test_distopf();');
assert(isempty(text) && isequal(before,warning));
must_reject(@() test_distopf('all',2),'baladin:region');
assert(isequal(before,warning),'The comparison changed MATLAB warning settings.');
assert(row.baladin_status=="Passed" && row.mips_status=="Passed" && isfinite(row.df));
assert(row.start=="case" && row.max_iter==200 && row.feasibility_tol==5e-5);

% All three violations print as 5.00E-05. The display must retain the
% decision made before rounding, including a rejected but finite cost.
tol = row.feasibility_tol;
gap = sprintf('%.2E',row.df);
for offset = [-1 0 1]
    row.mips_viol = tol + offset*eps(tol);
    row.mips_passed = row.mips_viol <= tol;
    if ~row.mips_passed
        row.mips_status = "Failed check";
        row.df = NaN;
    end
    text = evalc('print_comparison(row);');
    lines = splitlines(string(text));
    assert(contains(lines(3),sprintf('%.5E',row.baladin_cost)));
    assert(contains(lines(3),sprintf('%.2E',row.baladin_viol)));
    assert(contains(lines(4),sprintf('%.5E',row.mips_cost)));
    if offset <= 0
        assert(contains(lines(4),'5.00E-05 Passed') && contains(lines(3),gap));
    else
        assert(contains(lines(4),'5.00E-05 Failed check') && endsWith(strip(lines(3)),'Passed'));
    end
end
end

function check_iteration_limit(areas)
% Large cases get a longer run only when the limit is omitted.
[results, flag] = run_distopf('case1354pegase',10,struct('print_level',0));
assert(flag && results.baladin.max_iter == 500);

% Every row in the history must represent a point the solver evaluated.
% The last row on a forced stop still has a real cost and residual.
short = baladin_options('print_level', 0, 'max_iter', 1);
[results, flag] = run_distopf('case9', areas, short);
assert(~flag && ~results.success && results.baladin.iterations == 1);
check_timing(results);
assert(isequal(size(results.baladin.history),[1 6]) && abs(results.baladin.history(1)-results.f)<1e-7);
% case5 has one MATPOWER area. Only omission requests the two-region
% graph partition. An explicit [] still reads the single area as given.
[results, flag] = run_distopf('case5', short);
assert(flag == results.success);
assert(results.baladin.regions == 2 && results.baladin.tie_lines == 2);
must_reject(@() solve_case('case5', [], short), 'baladin:region');
% With no region count, the RTE example must load the 40-region map.
% Use the benchmark voltages for this one-step partition check.
short.start = 'case';
[results, flag] = run_distopf('case6495rte', short);
assert(flag == results.success);
assert(results.baladin.max_iter == 1 && results.baladin.iterations == 1);
assert(results.baladin.regions==40 && results.baladin.tie_lines==449);
check_saved_partition('case6495rte',results.baladin);
end

function check_invalid_inputs(areas)
define_constants;
must_reject(@() solve_case('case9', ones(9,1)), 'baladin:region');
must_reject(@() solve_case('case9', areas(1:8)), 'baladin:region');
must_reject(@() baladin_options('parallel',true),'baladin:option');
for field = {'feasibility_tol','print_level'}
    must_reject(@() baladin_options(field{1},-1),'baladin:option');
end
% PEGASE uses -Inf and +Inf to omit reactive bounds. NaN, an infinity
% pointing into the interval, or an infinite initial output is invalid.
bad = loadcase('case9');
% Each row sets QMIN, QMAX and QG together so the tests are independent.
values = [NaN 7 0; Inf Inf 0; -Inf -Inf 0; -Inf Inf Inf];
errors = {'baladin:caseData','baladin:bounds','baladin:bounds','baladin:caseData'};
for k = 1:size(values,1)
    bad.gen(1,[QMIN QMAX QG]) = values(k,:);
    must_reject(@() solve_case(bad,areas),errors{k});
end
internal = ext2int(loadcase('case9'));
internal.gen(1,GEN_STATUS) = 0;
must_reject(@() solve_case(internal,areas),'baladin:internal');
mpc = loadcase('case9');
mpc.branch(1,ANGMAX) = 30;
must_reject(@() solve_case(mpc,areas),'baladin:angleLimits');
end

function [results, flag] = solve_case(varargin)
% Use the same two-output call for rejected inputs and captured solver logs.
[results, flag] = run_distopf(varargin{:});
end

function check_print_level()
% Stop after two evaluations to check both the initial zero fractions
% and the first applied coordination step, without printing a test log.
opt = baladin_options('print_level', 0, 'max_iter', 2);
[silent, results, flag] = evalc('solve_case(''case9'', opt);');
assert(isempty(silent), 'Level 0 produced solver output.');
quiet = results.baladin;
quiet_flag = flag;
opt.print_level = 5;
[printed, results, flag] = evalc('solve_case(''case9'', opt);');
d = results.baladin;
% Timers vary between runs even when every solver iterate is identical.
assert(flag == quiet_flag && isequaln(rmfield(quiet,'et'), rmfield(d,'et')), ...
    'The print level changed the iteration history.');
assert(contains(printed,sprintf('cost %.5E',results.f)));
assert(contains(printed,sprintf('Power mismatch %.2E p.u. | Voltage disagreement %.2E p.u.', ...
    d.checks.balance_pu,d.checks.consensus_pu)));
assert(d.alpha_du(1) == 0 && d.alpha_pr(1) == 0);
assert(d.alpha_du(2) > 0 && d.alpha_pr(2) > 0);
% The busiest region takes at least the average number of local steps.
total = d.history(:,strcmp(d.history_columns, 'local_steps'));
assert(all(d.max_local >= total/d.regions & d.max_local <= total));
lines = strtrim(regexprep(splitlines(string(printed)), '\s+', ' '));
assert(strcmp(lines(1), ...
    'iter cost inf_pr inf_du log(mu) alpha_du alpha_pr max_local'));
for k = 1:2
    row = sprintf('%d %.5E %.2E %.2E %.1f %.2E %.2E %d', k, ...
        d.history(k,1), d.inf_pr(k), d.inf_du(k), log10(d.history(k,4)), ...
        d.alpha_du(k), d.alpha_pr(k), d.max_local(k));
    assert(strcmp(lines(k+1),row));
end
end

function check_timing(r)
% Reconstruct the totals by iteration, including a final local evaluation
% with no coordination step. Allow for differences in summation order.
t = r.baladin.et;
assert(isequal(size(t.local), [r.baladin.regions r.baladin.iterations]));
assert(isequal(size(t.global), [1 r.baladin.iterations]) && t.global(end) == 0);
assert(all(isfinite(t.local(:)) & t.local(:) >= 0) && all(isfinite(t.global) & t.global >= 0));
tol = 1e-12 * max(1, r.et);
assert(r.et == t.serial && r.et == t.local_total + t.global_total);
assert(abs(r.et - sum(sum(t.local,1) + t.global)) <= tol);
assert(abs(t.parallel_estimate - sum(max(t.local,[],1) + t.global)) <= tol);
assert(t.parallel_estimate <= r.et + tol && r.et <= t.loop + tol && t.loop <= t.wall + tol);
end

function ref = run_reference(casedata,opt)
% A nonzero mips.feastol takes precedence over opf.violation in MIPS.
mpopt = mpoption('opf.ac.solver','MIPS','verbose',0,'out.all',0, ...
    'opf.violation',opt.feasibility_tol,'mips.feastol',opt.tol, ...
    'mips.gradtol',opt.tol,'mips.comptol',opt.tol,'mips.costtol',opt.tol);
% Reduce the MIPS barrier more gradually on the two largest test cases.
if ischar(casedata) && ismember(casedata,{'case300','case1354pegase'})
    mpopt.mips.sigma = 0.5;
end
ref = runopf(casedata, mpopt);
assert(ref.success, 'MIPS failed on the %d-bus case.', size(ref.bus,1));

% MIPS scales its residuals. Check the actual voltages, injections and
% limits on the same per-unit base as BALADIN.m, outside the timed solve.
% The centralized model has no regional voltage copies to compare.
define_constants;
m = ext2int(ref);
V = m.bus(:,VM) .* exp(1j * deg2rad(m.bus(:,VA)));
Sbus = makeSbus(m.baseMVA, m.bus, m.gen);
balance = norm(V .* conj(makeYbus(m) * V) - Sbus, inf);
limited = m.branch(:,RATE_A) > 0;
flow = hypot(m.branch(limited,[PF PT]), m.branch(limited,[QF QT]));
viol = max([balance; m.bus(:,VMIN)-abs(V); abs(V)-m.bus(:,VMAX); ...
    (m.gen(:,PMIN)-m.gen(:,PG))/m.baseMVA; (m.gen(:,PG)-m.gen(:,PMAX))/m.baseMVA; ...
    (m.gen(:,QMIN)-m.gen(:,QG))/m.baseMVA; (m.gen(:,QG)-m.gen(:,QMAX))/m.baseMVA; ...
    (max(flow,[],2)-m.branch(limited,RATE_A))/m.baseMVA]);
assert(viol <= opt.feasibility_tol, ...
    '%d-bus MIPS violation %.2E exceeds %.2E p.u.', size(ref.bus,1), viol, opt.feasibility_tol);
end

function df = compare_solution(r, ref, label, cost_tol)
% Match test_distopf on the MIPS examples. Custom partitions use a
% tighter tolerance against the original BALADIN solution.
if nargin < 4, cost_tol = 1e-5; end
define_constants;
assert(r.success, '%s BALADIN.m failed. %s', label, r.baladin.message);
check_timing(r);
check_reconstruction(r);
assert(isfinite(r.f) && isfinite(ref.f), '%s nonfinite cost.', label);
assert(size(r.baladin.history,1) == r.baladin.iterations);
assert(abs(r.f - r.baladin.history(end,1)) < 1e-7, 'Cost accounting mismatch.');
% Apply the same per-unit limit to all components, including generation
% and branch limits after the driver converts them to the system base.
assert(r.baladin.viol <= r.baladin.feasibility_tol, ...
    '%s viol %.2E exceeds %.2E p.u.', label, r.baladin.viol, r.baladin.feasibility_tol);

% Compare costs without requiring identical generator dispatches.
df = abs(r.f - ref.f);
if ref.f ~= 0
    df = df / abs(ref.f);
end
check_finite(label, 'df', df);
assert(df <= cost_tol, '%s cost difference df %.2E exceeds %.2E.',label,df,cost_tol);
check_finite(label, 'bus voltage', r.bus(:,[VM VA])-ref.bus(:,[VM VA]));
check_finite(label, 'generator output', r.gen(:,[PG QG])-ref.gen(:,[PG QG]));
check_finite(label, 'branch flow', r.branch(:,[PF QF PT QT])-ref.branch(:,[PF QF PT QT]));
end

function [Sf,St] = check_reconstruction(r)
% Start from the published external tables. Rebuild the branch powers
% and bus mismatch independently. Sf and St are in per unit.
define_constants;
m = ext2int(r);
V = m.bus(:,VM).*exp(1j*deg2rad(m.bus(:,VA)));
[Y,Yf,Yt] = makeYbus(m);
Sf = V(m.branch(:,F_BUS)).*conj(Yf*V);
St = V(m.branch(:,T_BUS)).*conj(Yt*V);
flow = [real(Sf) imag(Sf) real(St) imag(St)];
assert(norm(m.branch(:,PF:QT)/m.baseMVA-flow,inf)<1e-9);
balance = norm(V.*conj(Y*V)-makeSbus(m.baseMVA,m.bus,m.gen),inf);
assert(abs(balance-r.baladin.checks.balance_pu)<1e-9);
assert(norm(m.gen(:,VG)-abs(V(m.gen(:,GEN_BUS))),inf)<1e-12);
% Offline units can have nonzero fixed costs. Sum in-service units only.
cost = sum(totcost(m.gencost,m.gen(:,PG)));
assert(abs(cost-r.f)<1e-10*max(1,abs(r.f)));
end

function check_finite(label, quantity, delta)
assert(all(isfinite(delta(:))), '%s nonfinite %s difference.', label, quantity);
end

function check_models(baseline)
% Only these checks call project classes directly. Restore the caller's
% path on success and on the first failed assertion.
restore = baladin_path(); %#ok<NASGU>
areas = baseline.baladin.region;
check_result_units(baseline);
check_casefile(areas);
check_flat_start();
check_rte_partitions();
check_split(areas);
check_formulation();
check_linear_cost();
check_derivatives(areas);
end

function check_result_units(r)
% The compact class view retains external order with powers in per unit.
define_constants;
v = extractResult(r);
assert(v.success==r.success && v.iter==r.baladin.iterations && v.et==r.et);
assert(isequal(v.Vm,r.bus(:,VM)) && norm(v.Va-deg2rad(r.bus(:,VA)),inf)<1e-12);
assert(isequal([v.Pg v.Qg],r.gen(:,[PG QG])/r.baseMVA));
% printpf uses the presence of f to request OPF shadow prices.
text = evalc('printpf(rmfield(r,''f''));');
assert(~isempty(text));
end

function check_casefile(areas)
% Start from a struct so the class receives every external row, including
% offline generators and the original machine MVA ratings.
define_constants;
m = loadcase('case9');
m.gen(1,MBASE) = 75;
m.gen(4,:) = m.gen(2,:);
m.gen(4,[PG QG]) = [12 -3];
m.gen(3,GEN_STATUS) = -1;
m.gencost(4,:) = m.gencost(2,:);
m.gencost = [m.gencost; m.gencost];
m.gencost(:,end) = (1:8)';
expected = makeSbus(m.baseMVA,m.bus,m.gen);
[m,ids] = relabel_buses(m);
mpc = MatPowerCasefile(m);
assert(isequal(mpc.gen,m.gen));
[~,~,p,q] = mpc.extract_results('PF');
assert(norm(complex(p,q)-expected,inf) < 1e-12);
online = mpc.remove_offline_generators();
assert(isequal(online.gen,m.gen([1 2 4],:)));
assert(isequal(online.gencost,m.gencost([1 2 4 5 6 8],:)));
assert(online.bus(2,BUS_TYPE)==PV && online.bus(3,BUS_TYPE)==PQ);

% Both output conventions must retain parent IDs after a second call.
[parent,local] = mpc.external_to_internal();
[again,inverse,local] = local.external_to_internal();
assert(isequal(parent,ids) && isequal(again,ids));
assert(isequal(inverse(ids),(1:numel(ids))'));
back = local.internal_to_external();
assert(isequal(back.bus,m.bus) && isequal(back.gen,m.gen) && isequal(back.branch,m.branch));

% A vector preserves row order. Older two-column inputs group by area
% and must keep names, generator buses and branch endpoints aligned.
local.bus_name = string(ids);
unsorted = local.assign_bus_area(areas');
sorted = local.assign_bus_area([ids areas]);
assert(isequal(unsorted.bus(:,BUS_AREA),areas) && issorted(sorted.bus(:,BUS_AREA)));
back = sorted.internal_to_external();
assert(isequal(back.bus_name,string(back.bus(:,BUS_I))));
assert(isequal(back.gen,m.gen) && isequal(back.branch,m.branch));

% The same voltages must yield the same physical injections on both
% bases, including branch charging. Only per-unit admittances change.
converted = local.tun_baseMVA(50);
Y = local.create_admittance_matrix();
Ynew = converted.create_admittance_matrix();
assert(norm(local.baseMVA*Y-converted.baseMVA*Ynew,inf) < 1e-9);
assert(isequal(local.gen,converted.gen) && isequal(local.bus,converted.bus));
end

function check_flat_start()
define_constants;
% The midpoint start must handle one-sided, fixed and ordinary bounds.
% The unit-voltage start used by run_distopf always retains dispatch.
small = MatPowerCasefile('case9');
small.gen(:,[QMIN QMAX QG]) = [-Inf 7 9; -4 Inf -6; 2 2 0];
mid = small.flat_start();
unit = small.flat_start('unit');
assert(isequal(mid.gen(:,QG),[7; -4; 2]) && isequal(unit.gen,small.gen));
assert(all(unit.bus(:,VM)==1) && all(unit.bus(:,VA)==0));
must_reject(@() small.assign_bus_area('case1354pegase.csv',10), 'baladin:region');

% PEGASE has generators with no finite reactive limit on either side.
% Keep those initial outputs and check the usual midpoint for bounded
% machines. Both groups must retain their original limits for the OPF.
pegase = MatPowerCasefile('case1354pegase');
mid = pegase.flat_start();
free = pegase.gen(:,QMIN)==-Inf & pegase.gen(:,QMAX)==Inf;
bounded = all(isfinite(pegase.gen(:,[QMIN QMAX])),2);
assert(any(free) && all(isfinite(mid.gen(:,QG))));
assert(isequal(mid.gen(free,QG),pegase.gen(free,QG)));
assert(isequal(mid.gen(bounded,QG),mean(pegase.gen(bounded,[QMIN QMAX]),2)));
assert(isequal(mid.gen(:,[QMIN QMAX]),pegase.gen(:,[QMIN QMAX])));
end

function check_rte_partitions()
% Check the packaged KaHIP rows independently of the named defaults.
[region,ties] = MatPowerCasefile.read_partition('case6468rte',6468,40);
assert(max(region)==40 && ties==421);
[region,ties] = MatPowerCasefile.read_partition('case9241pegase',9241,50);
assert(max(region)==50 && ties==552);
assert(isequal(region,MatPowerCasefile.named_partition('case9241pegase',9241)));
% The 150-region run reached the iteration limit. Its latest assignment
% must remain available for users who want to reproduce that outcome.
[region,~,ties] = MatPowerCasefile.named_partition('case9241pegase',9241,150);
assert(max(region)==150 && ties==1308);
[region,~,ties] = MatPowerCasefile.named_partition('case118zh',118,2);
assert(max(region)==2 && ties==2);
must_reject(@() MatPowerCasefile.read_partition('case118',118), 'baladin:region');
must_reject(@() MatPowerCasefile.named_partition('case85',85,2), 'baladin:region');

define_constants;
% The RTE bus IDs have gaps and are out of order. The CSV labels
% follow the input rows when selecting one of several counts.
raw = loadcase('case1888rte');
rte = MatPowerCasefile(raw);
grouped = rte.assign_bus_area('case1888rte.csv',20);
data = saved_partition('case1888rte',20);
assert(data(2)==165 && isequal(grouped.bus(:,BUS_I),raw.bus(:,BUS_I)));
assert(isequal(grouped.bus(:,BUS_AREA),data(3:end)'));
[ids,local] = grouped.external_to_internal();
assert(isequal(ids,raw.bus(:,BUS_I)));
back = local.internal_to_external();
assert(isequal(back.bus,grouped.bus) && isequal(back.branch,raw.branch) && isequal(back.gen,raw.gen));

% The 6,495-bus RTE case has both offline machines with nonzero output
% and multiple online generators at a bus. Compare net injections in
% MATPOWER's in-service row order, independently of the partition.
raw = loadcase('case6495rte');
rte = MatPowerCasefile(raw);
grouped = rte.assign_bus_area("case6495rte.csv",40);
data = saved_partition('case6495rte',40);
assert(isequal(grouped.bus(:,BUS_AREA),data(3:end)'));
[~,~,p,q] = grouped.extract_results('PF');
internal = ext2int(raw);
on = internal.order.bus.status.on;
expected = makeSbus(internal.baseMVA,internal.bus,internal.gen);
assert(norm(complex(p(on),q(on))-expected,inf) < 1e-10);
end

function check_split(areas)
% Assign areas after construction. The original case has only one area.
% Add a second circuit between 6 and 7, with a tap and phase shift so
% swapping its ends would change the regional currents.
define_constants;
net = splitMPC('case9');
net = net.assign_bus_area(areas);
net.branch(10,:) = net.branch(5,:);
net.branch(10,[TAP SHIFT]) = [1.05 6];
net.bus_name = string(net.bus(:,BUS_I));
% Keep reactive cost rows distinguishable when selecting local units.
% This exercises the case representation only, outside the serial OPF.
ng = size(net.gen,1);
net.gencost = [net.gencost; net.gencost];
net.gencost(:,end) = (1:2*ng)';
net = net.split_mpc();
assert(net.Nregion == 2 && net.Nconn == 3);
assert(isequal(net.global_info.id_conn,[5;9;10]));
assert(isequal(net.conn_info,[1 2 6 7; 2 1 9 4; 1 2 6 7]));
assert(isequal(net.global_info.id_copy_bus,{[7;9];[4;6]}));

check_local_tables(net,ng);
check_resplit(net,areas);
end

function check_local_tables(net,ng)
% Check each local table against its parent rows. Electrical agreement
% holds on the core rows only, since copies omit their other branches.
Y = net.create_admittance_matrix();
for i = 1:net.Nregion
    local = net.mpc_local(i);
    core = net.global_info.id_core_bus{i};
    rows = [core; net.global_info.id_copy_bus{i}];
    assert(isequal(local.i2e,rows) && isequal(net.e2i{i}(rows),(1:numel(rows))'));
    back = local.internal_to_external();
    assert(isequal(back.bus,net.bus(rows,:)) && isequal(back.bus_name,net.bus_name(rows)));
    assert(isequal(back.branch,net.branch(net.global_info.id_branch{i},:)));
    genrows = net.global_info.id_gen{i};
    assert(isequal(back.gen,net.gen(genrows,:)));
    assert(isequal(back.gencost,net.gencost([genrows;ng+genrows],:)));
    Yi = local.create_admittance_matrix();
    assert(norm(Yi(1:numel(core),:) - Y(core,rows),inf) < 1e-12);
end
% Three physical ties still require just four distinct voltage copies.
% Each real or imaginary equality has one owner and one copy.
problem = parseDistProblem(net);
blocks = problem.create_local_consensus_matrix('OPF');
A = horzcat(blocks{:});
assert(isequal(size(A),[8 32]) && all(sum(abs(A),2)==2) && all(sum(A,2)==0));
end

function check_resplit(net,areas)
define_constants;
% Re-splitting must discard old boundaries. A single region is useful
% for inspecting a power-flow case without generator cost data.
one = net.assign_bus_area(ones(9,1));
one.gencost = [];
one = one.split_mpc();
assert(one.Nregion==1 && isscalar(one.mpc_local) && isempty(one.mpc_local.gencost));
assert(one.Nconn==0 && isequal(size(one.conn_info),[0 4]));
bad = net.assign_bus_area(2*areas);
must_reject(@() bad.split_mpc(), 'baladin:region');
bad = net;
bad.bus([1 2],:) = bad.bus([2 1],:);
must_reject(@() bad.split_mpc(), 'baladin:numbering');
bad = net;
bad.gen(1,GEN_BUS) = 10;
must_reject(@() bad.split_mpc(), 'baladin:busIDs');
end

function check_formulation()
% Compare the regional equations with the full complex network. Bus 4
% belongs to region 1 and has a copy in each of regions 2 and 3.
define_constants;
m = ext2int(loadcase('case9'));
m.bus(:,BUS_AREA) = [1 2 3 1 3 3 2 2 2]';
m.bus(:,VM) = 1 + 0.01*sin((1:9)');
m.bus(:,VA) = (0:8)';
m.branch(2,[TAP SHIFT]) = [1.05 6];
m.branch(5,RATE_A) = 0;
% Mix a constant, a linear cost and a quadratic. The trailing columns
% of the shorter rows are padding. Only NCOST identifies the constant.
m.gencost(1,[NCOST COST]) = [1 17];
m.gencost(2,NCOST:COST+1) = [2 11 13];
net = splitMPC(m);
net = net.split_mpc();
problem = parseDistProblem(net,100);
[fi,con,~,~,x0,~,~,AA,b,~,~,entries] = problem.create_distributed_opf('rectangular');
check_cost(m,fi,x0);

% Compare both branch ends in their original orientation, including
% the shifted transformer. Only rated lines contribute limit rows.
V = m.bus(:,VM).*exp(1j*deg2rad(m.bus(:,VA)));
[Ybus,Yf,Yt] = makeYbus(m);
mis = V.*conj(Ybus*V) - makeSbus(m.baseMVA,m.bus,m.gen);
Sf = V(m.branch(:,F_BUS)).*conj(Yf*V);
St = V(m.branch(:,T_BUS)).*conj(Yt*V);
for i = 1:net.Nregion
    core = net.global_info.id_core_bus{i};
    rows = net.global_info.id_branch{i};
    rated = rows(m.branch(rows,RATE_A)>0);
    limit = (m.branch(rated,RATE_A)/m.baseMVA).^2;
    ref = core(m.bus(core,BUS_TYPE)==REF);
    expected = [abs(V(net.mpc_local(i).i2e)).^2; ...
        abs(Sf(rated)).^2-limit; abs(St(rated)).^2-limit; ...
        real(mis(core)); imag(mis(core)); imag(V(ref))];
    assert(norm(con{i}(x0{i})-expected,inf)<1e-11, ...
        'Regional constraint order or value differs in region %d.',i);
end

% One owner contributes +1 to two different equations. Moving just
% one copy changes exactly one equation and leaves the parent intact.
A = horzcat(AA{:});
assert(norm(A*vertcat(x0{:})-b,inf)<1e-12);
owner = entries{1}{1}(net.e2i{1}(4));
copy = entries{2}{1}(net.e2i{2}(4));
assert(isequal(nonzeros(AA{1}(:,owner)),[1;1]));
assert(isequal(nonzeros(AA{2}(:,copy)),-1));
x0{2}(copy) = x0{2}(copy) + 0.1;
assert(norm(A*vertcat(x0{:})-b-0.1*AA{2}(:,copy),inf)<1e-12);
[bus,gen,branch] = check_state_layout(problem,x0,entries);
assert(norm(bus(:,[VM VA])-m.bus(:,[VM VA]),inf)<1e-11);
assert(norm(gen(:,[PG QG])-m.gen(:,[PG QG]),inf)<1e-11);
assert(norm(branch(:,[PF QF PT QT])-m.baseMVA*[real(Sf) imag(Sf) real(St) imag(St)],inf)<1e-10);
end

function [bus,gen,branch] = check_state_layout(problem,x0,entries)
% A worker can return a row vector. Check both supported input layouts
% and both output forms before comparing against the original network.
xopt = cellfun(@transpose,x0,'UniformOutput',false);
[bus,gen,branch] = problem.solution_back_to_mpc(xopt,entries,'rectangular');
% The stacked state must reconstruct the same owner voltages. A shifted
% cell boundary is invalid even when the total vector length is correct.
stacked = vertcat(x0{:});
mpc = problem.solution_back_to_mpc(stacked,entries,'rectangular');
assert(isequal(mpc.bus,bus) && isequal(mpc.gen,gen) && isequal(mpc.branch,branch));
xopt{1}(end) = [];
xopt{2}(end+1) = 0;
must_reject(@() problem.solution_back_to_mpc(xopt,entries,'rectangular'),'baladin:stateSize');
must_reject(@() problem.solution_back_to_mpc([stacked;0],entries,'rectangular'),'baladin:stateSize');
end

function check_linear_cost()
define_constants;
% A table with only linear costs can end at COST+1. Read its two
% coefficients directly, even when the driver has not padded the rows.
m = ext2int(loadcase('case5'));
net = splitMPC(m);
net = net.assign_bus_area([1 1 2 2 2]);
problem = parseDistProblem(net.split_mpc());
model = problem.create_distributed_opf('rectangular');
check_cost(m,model.objective,model.y0);
net.gencost(1,MODEL) = PW_LINEAR;
problem = parseDistProblem(net.split_mpc());
must_reject(@() problem.create_distributed_opf('rectangular'),'baladin:cost');
end

function check_cost(m,fi,x0)
% The sum of the local polynomials must equal the original MW cost.
[~,PG] = idx_gen;
cost = sum(cellfun(@(f,x) f(x),fi,x0));
assert(abs(cost-sum(totcost(m.gencost,m.gen(:,PG))))<1e-9);
end

function check_derivatives(areas)
% Check every Jacobian and Lagrangian Hessian column away from a flat
% start, using signed equality multipliers and positive inequality prices.
define_constants;
m = ext2int(loadcase('case9'));
m.bus(:,BUS_AREA) = areas;
net = splitMPC(m);
opt = baladin_options();
problem = parseDistProblem(net.split_mpc(), opt.boundary_weight);
[f,c,lo,hi,x0,lb,ub,A,b,sigma,~,~,sens] = problem.create_distributed_opf('rectangular');
% Preserve the original twelve-output interface used by value-only
% callers. Requesting the extra derivative must leave its model intact.
[f0,c0,lo0,hi0,start0,lb0,ub0,A0,b0,sigma0,lam0,entries0] = ...
    problem.create_distributed_opf('rectangular');
assert(isequal(lo,lo0) && isequal(hi,hi0) && isequal(x0,start0));
assert(isequal(lb,lb0) && isequal(ub,ub0) && isequal(A,A0) && isequal(b,b0));
assert(isequal(sigma,sigma0) && isequal(lam0,zeros(8,1)));
assert(isequal(size(horzcat(A{:})), [8 32]));
% With one output the class holds the same regional states and blocks.
model = problem.create_distributed_opf('rectangular');
assert(isequal(model.Nxi,[18;14]) && isequal(model.y0,x0) && isequal(model.Ai,A));
assert(isequal(model.lbg,lb) && isequal(model.ubg,ub) && isequal(model.lam0,lam0));
local(1,problem.Nregion) = localFuns;
for i = 1:problem.Nregion
    assert(sum(cellfun(@numel,entries0{i})) == numel(x0{i}));
    assert(f0{i}(x0{i}) == f{i}(x0{i}) && isequal(c0{i}(x0{i}),c{i}(x0{i})));
    local(i) = localFuns(f{i},lo{i},hi{i},c{i},lb{i},ub{i},sens{i});
end
option = AlgOption.serial(opt);
solver = initialALADIN(local,x0,A,b,sigma,option);
check_coordination(solver,x0);
check_iteration_log(local,x0,lam0,A,b,sigma,option);
for i = 1:problem.Nregion
    check_local_derivatives(solver.decoupled_nlp(i),x0{i},i);
end
check_reduced_derivatives(net);
end

function check_local_derivatives(nlp,x0,i)
fun = nlp.original_funs;
% Check every raw row away from the flat point, with nonzero and zero
% multipliers. The objective still contributes curvature at zero prices.
x = x0 + 0.02*sin((1:numel(x0))');
dual = sin((1:numel(fun.lbcon))');
check_columns(fun.f,fun.con,fun.sens,x,dual,i);
check_columns(fun.f,fun.con,fun.sens,x,zeros(size(dual)),i);

% Hold slacks at one so the log term stays constant in differences in x.
fun = nlp.barrier_funs;
s = ones(nlp.Niq,1);
dual = [1+cos((1:nlp.Niq)'); sin((1:nlp.Neq)')];
check_columns(@(y)fun.f(y,s,nlp.option.mu0),@(y)fun.con(y,s),fun.sens,x,dual,i);
end

function check_reduced_derivatives(net)
% Requesting a fourth output from sens activates the original reduced
% derivatives. With no copies, the 18 voltages and the first Pg depend
% on the five remaining controls. A change in Pg also changes the cost.
net = net.assign_bus_area(ones(9,1));
problem = parseDistProblem(net.split_mpc());
[~,~,~,~,x0,lb,ub,~,~,sens] = problem.create_local_opf_rec(1);
x = x0 + 0.01*sin((1:numel(x0))');
dual = cos((1:numel(lb))');
[g,J,H] = sens(x,dual);
[gr,Jr,Hr,invGxu] = sens(x,dual);
D = [-invGxu; speye(5)];
assert(norm(J(lb==ub,:)*D,inf)<1e-10);
assert(norm(gr-D'*g,inf)<1e-9 && norm(Jr-J(lb~=ub,:)*D,inf)<1e-9);
assert(norm(Hr-D'*H*D,inf)<1e-8);
end

function check_coordination(alg,x0)
% The two areas of case9 have different numbers of slacks and equalities.
% Perturb both initial voltages so the consensus residual is nonzero.
assert(isequal([alg.Nregion alg.Nx alg.Nlam],[2 32 8]));
assert(isequal([alg.decoupled_nlp.Nsi],[34 26]));
lam_cons = 0.01*cos((1:alg.Nlam)');
mu = 0.005;
mu_next = min(mu/5,mu^1.5);
[x,s,lam_iq,lam_eq] = deal(cell(alg.Nregion,1));
sens_local(alg.Nregion) = localDerivative;
Bbar = sparse(alg.Nlam,alg.Nlam);
hbar = -alg.b;
for i = 1:alg.Nregion
    nlp = alg.decoupled_nlp(i);
    x{i} = x0{i} + 0.01*sin((1:nlp.Nxi)');
    s{i} = 1 + 0.1*sin((1:nlp.Niq)');
    lam_iq{i} = 0.1 + 0.01*cos((1:nlp.Niq)');
    lam_eq{i} = 0.01*sin((1:nlp.Neq)');
    % Below 0.01 with nonzero shared multipliers, SQP evaluates the
    % current point and hands the entire correction to the coordinator.
    [xi,~,~,~,sens,info] = nlp.solve_NLP(x{i},s{i},lam_iq{i},lam_eq{i}, ...
        lam_cons,alg.option.rho0,mu);
    assert(info.iter == 0 && isequal(xi,x{i}));
    % A change of target between evaluation and recovery must reach
    % both the condensed right-hand side and the multiplier step.
    [shared,sens_local(i)] = sens.condensing_derivatives(0,mu_next);
    Bbar = Bbar + shared.Bbar;
    hbar = hbar + nlp.Ai*xi + shared.hbar + mu_next*shared.hbar_mu;
end
assert(norm(alg.A*vertcat(x{:})-alg.b,inf)>1e-4);
dlam = localDerivative.solve_scaled(-Bbar,hbar);
consensus = -alg.b;
for i = 1:alg.Nregion
    nlp = alg.decoupled_nlp(i);
    [dx,ds,dlam_eq,dlam_iq] = sens_local(i).recovery_from_dual_condensed(dlam,mu_next);
    % Reevaluate the original barrier rows. These checks use the full
    % Lagrangian Hessian before adding the slack elimination term.
    [g,Ji,Je,H] = nlp.barrier_funs.sens(x{i},[lam_iq{i};lam_eq{i}]);
    stat = g + H*dx + Je'*(lam_eq{i}+dlam_eq) + Ji'*(lam_iq{i}+dlam_iq) ...
        + nlp.Ai'*(lam_cons+dlam);
    feas = nlp.barrier_funs.con(x{i},s{i}) + [Ji*dx+ds; Je*dx];
    comp = s{i}.*lam_iq{i} + lam_iq{i}.*ds + s{i}.*dlam_iq - mu_next;
    assert(norm([stat;feas;comp],inf)<1e-9,'Newton residual in region %d.',i);
    consensus = consensus + nlp.Ai*(x{i}+dx);
end
assert(norm(consensus,inf)<1e-9,'The full coordination step misses consensus.');
end

function check_iteration_log(local,x0,lam0,A,b,sigma,option)
% Check the actual points behind the public summary. The last evaluation
% has no outgoing direction, including when the iteration budget is used.
[stacked,logg,flag,xopt] = run_distributed_algorithm(local,x0,lam0,A,b,sigma,option);
assert(flag && logg.flag && isequal(stacked,vertcat(xopt{:}),logg.X(:,end)));
assert(isequal(logg.Z(:,1),vertcat(x0{:})) && isequal(logg.Z(:,2:end),logg.Y(:,1:end-1)));
assert(isequal(logg.Y(:,end),stacked) && logg.global_steplength(end)==0);
assert(isequal(logg.barrier_kkt,max(logg.primal_residual,logg.dual_residual)));
assert(isequal(logg.max_local,max(logg.iter_local,[],1)'));
assert(logg.kkt(end)<=option.tol && logg.mu(end)<=option.tol);
% The barrier decision at k selects the target recorded at k+1.
mu = logg.mu(1:end-1);
reduce = logg.barrier_kkt(1:end-1)<=10*mu;
reduce(1) = false;
assert(any(reduce) && any(~reduce));
mu(reduce) = max(option.tol/100,min(mu(reduce)/5,mu(reduce).^1.5));
assert(norm(mu-logg.mu(2:end),inf)<1e-14);
% At exactly 0.01, a nonzero multiplier still permits local steps.
% Starting below that threshold with zero multipliers does too.
option.iter_max = 1;
option.mu0 = 0.01;
[~,at_limit] = run_distributed_algorithm(local,x0,lam0+0.01,A,b,sigma,option);
option.mu0 = 0.005;
[~,first] = run_distributed_algorithm(local,x0,lam0,A,b,sigma,option);
assert(all(at_limit.iter_local>0) && all(first.iter_local>0));
end

function check_columns(f, con, sens, x, dual, i)
% The last block is the derivative of the Lagrangian gradient with the
% multipliers held fixed. Both callbacks return the combined J here.
[grad,J,H] = sens(x,dual);
exact = [grad'; J; H];
step = 1e-6;
for j = 1:numel(x)
    dx = zeros(size(x));
    dx(j) = step;
    fd = (values(f,con,sens,x+dx,dual) - values(f,con,sens,x-dx,dual))/(2*step);
    assert(norm(exact(:,j)-fd,inf) < 1e-6 * max(1,norm(fd,inf)), ...
        'Derivative mismatch in region %d, column %d.', i, j);
end
end

function v = values(f, con, sens, x, dual)
[grad,J] = sens(x,dual);
v = [f(x); con(x); grad+J'*dual];
end

function must_reject(call, id)
try
    call();
catch err
    if strcmp(err.identifier, id), return; end
    rethrow(err)
end
error('test_baladin:missingError', 'Expected %s.', id);
end
