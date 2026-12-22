function [results, flag] = run_distopf(casedata, region, opt)
% run_distopf - Solve a multi-region AC optimal power flow with BALADIN.m.
% ::
%
%   [results, flag] = run_distopf()
%   [results, flag] = run_distopf(casedata)
%   [results, flag] = run_distopf(casedata, opt)
%   [results, flag] = run_distopf(casedata, region)
%   [results, flag] = run_distopf(casedata, region, opt)
%
%   Use run_distopf for a distributed solve with serial regional updates.
%   Use MATPOWER's runopf on the same case for a centralized reference.
%
%   Inputs
%     casedata  MATPOWER case name or struct. The default is case9.
%     region    A saved region count for a MATPOWER case name, or one
%               numeric label per input bus row. In-service labels must
%               run from 1 to N with N >= 2. Omission selects the named
%               example if available, otherwise BUS_AREA. An explicit
%               [] always uses BUS_AREA.
%     opt       Optional struct of settings from baladin_options.
%               A count uses the case voltages unless opt.start is
%               supplied. Other calls default to a flat start.
%               If opt.max_iter is omitted, allow 200 iterations or
%               500 for more than 1,000 in-service buses.
%
%   Outputs
%     results   MATPOWER case in external order, with solved bus voltages,
%               generator dispatch, branch flows and total cost f.
%               To print the primal tables without OPF prices, use
%               printpf(rmfield(results,'f')).
%               results.et sums regional and coordinator time in seconds.
%               results.baladin.et includes the underlying measurements,
%               parallel_estimate, iteration loop and full wall times.
%               results.baladin.viol is the largest per-unit violation
%               on the reconstructed network, including voltage consensus.
%               results.baladin.region gives the partition in original bus
%               row order, with zero for buses excluded by MATPOWER.
%     flag      True if the solver converged and the network is feasible.
%               results.success stores the same value for MATPOWER.
%
%   Examples
%     [results, flag] = run_distopf('case118', 5);
%
%     areas = [1 2 1 1 1 1 2 2 2]';
%     opt = baladin_options('print_level', 5);
%     [results, flag] = run_distopf('case9', areas, opt);
%
% See also setup_baladin, baladin_options, test_distopf, runopf.

t0 = tic;
if nargin < 1, casedata = 'case9'; end
if isstring(casedata) && isscalar(casedata), casedata = char(casedata); end
if nargin < 3, opt = struct(); end
use_example = nargin < 2 || (nargin == 2 && isstruct(region));
if nargin == 2 && isstruct(region)
    opt = region;
end
% The saved counts were tested from the voltages in the case file.
% Keep an explicit start, including 'flat' from a full options struct.
by_count = ~use_example && isnumeric(region) && isscalar(region);
if by_count && isstruct(opt) && isscalar(opt) && ~isfield(opt,'start')
    opt.start = 'case';
end
% Resolve the option and model folders even when called from the solver folder.
restore = baladin_path(); %#ok<NASGU>
use_default_limit = ~isfield(opt,'max_iter');
opt = baladin_options(opt);
if isempty(which('loadcase')) || isempty(which('makeYbus'))
    error('baladin:matpower', 'MATPOWER is required. See https://matpower.org/.');
end

% Keep the input areas and reference angle in mpc for reconstruction.
% Pass an omitted partition through to baladin_case so the examples can
% use the loaded network without loading the case file a second time.
if use_example
    [mpc, region] = baladin_case(casedata);
else
    [mpc, region] = baladin_case(casedata, region);
end
% baladin_case has removed out-of-service buses with ext2int.
if use_default_limit && size(mpc.bus,1)>1000
    opt.max_iter = 500;
end
net = split_network(mpc,region,opt.start);
[results,checks,info] = solve_network(mpc,net,opt);

% Express power limits on the system base before taking the maximum.
% Keep angle violations in degrees and check them separately.
info.viol = max([checks.balance_pu, checks.consensus_pu, checks.voltage_pu, ...
    checks.generation_mva/mpc.baseMVA, checks.flow_mva/mpc.baseMVA]);
% The network check is independent of the scaled KKT stopping tolerance.
info.feasibility_tol = opt.feasibility_tol;
info.max_iter = opt.max_iter;
finite = all(isfinite(cell2mat(struct2cell(checks)))) && isfinite(results.f);
flag = info.converged && finite && info.viol <= info.feasibility_tol && checks.angle_deg <= 5e-5;
if info.converged && ~flag
    info.message = 'The reconstructed network failed its feasibility checks.';
end
info.checks = checks;
info.regions = net.Nregion;
info.region = zeros(size(results.bus,1),1);
info.region(results.order.bus.status.on) = region;
info.tie_lines = net.Nconn;
% The component timers exclude setup, logging and reconstruction. Keep
% the original end-to-end measurement separate from the timed solver work.
info.et.wall = toc(t0);
results.baladin = info;
results.success = flag;
results.et = info.et.serial;
if opt.print_level > 0, print_summary(results); end
end

function net = split_network(mpc,region,start)
% Initialize a partitioned copy. Keep mpc in its original reference frame.
[~,~,REF,~,~,BUS_TYPE,~,~,~,~,~,~,VA] = idx_bus;
partition = MatPowerCasefile(mpc);
partition = partition.assign_bus_area(region);
if strcmp(start, 'flat')
    partition = partition.flat_start('unit');
else
    % The rectangular reference equation fixes Im(Vref) to zero. Rotate
    % every bus by the same angle so branch angle differences are preserved.
    ref = partition.bus(:,BUS_TYPE) == REF;
    partition.bus(:,VA) = partition.bus(:,VA) - partition.bus(ref,VA);
end
net = splitMPC(partition);
net = net.split_mpc();
end

function [results,checks,info] = solve_network(mpc,net,opt)
% Pass each region's value and derivative callbacks together. They must
% share the same [U, W, Pg, Qg] ordering used by the consensus columns.
problem = parseDistProblem(net, opt.boundary_weight);
[f, noncon, lbx, ubx, x0, lbg, ubg, A, b, sigma, lam0, entries, sens] = ...
    problem.create_distributed_opf('rectangular');
nlps(1,net.Nregion) = localFuns;
for i = 1:net.Nregion
    nlps(i) = localFuns(f{i}, lbx{i}, ubx{i}, noncon{i}, lbg{i}, ubg{i}, sens{i});
end

% The fourth output retains the region boundaries. Reconstruction uses
% the same index maps as the formulation and reads only owned injections.
option = AlgOption.serial(opt);
[~, logg, ~, x] = run_distributed_algorithm(nlps, x0, lam0, A, b, sigma, option);
[results, checks] = baladin_results(mpc, problem, x, entries);
info = logg.serial_summary();
end

function print_summary(results)
info = results.baladin;
checks = info.checks;
fprintf('BALADIN.m | Serial | %d regions | %d tie lines\n', ...
    info.regions, info.tie_lines);
fprintf('%s  %d iterations, cost %.5E\n', info.message, info.iterations, results.f);
fprintf('Power mismatch %.2E p.u. | Voltage disagreement %.2E p.u.\n', ...
    checks.balance_pu, checks.consensus_pu);
fprintf('Serial %.3E s | Local %.3E s | Coordinator %.3E s\n', ...
    results.et, info.et.local_total, info.et.global_total);
fprintf('Estimated parallel %.3E s | Wall time %.3E s\n', ...
    info.et.parallel_estimate, info.et.wall);
end

function [mpc, region] = baladin_case(casedata, region)
% baladin_case - Validate a serial AC OPF case and map its bus partition.
%
%   [mpc, region] = baladin_case(casedata, region)
%
%   Omit region for the named example, select a saved count, supply
%   one label per input bus row, or pass [] to use BUS_AREA directly.
%   Both outputs use MATPOWER internal ordering. The original BUS_AREA
%   column remains available when results are converted back with int2ext.
%
% See also loadcase, ext2int, find_islands.

try
    mpc = loadcase(casedata);
catch err
    error('baladin:caseData', 'Cannot load the MATPOWER case. %s', err.message);
end
check_case_data(mpc);
if nargin < 2
    region = MatPowerCasefile.named_partition(casedata,size(mpc.bus,1));
elseif isnumeric(region) && isscalar(region)
    % Saved labels refer to the original bus rows. Expand the count to
    % a vector before ext2int removes any out-of-service buses.
    region = MatPowerCasefile.named_partition(casedata,size(mpc.bus,1),region);
end
[mpc,region] = internal_case(mpc,region);
validate_network(mpc);
mpc = normalize_costs(mpc);
end

function check_case_data(mpc)
% Check the external tables before looking up regions or filtering rows.
define_constants;
if ~isnumeric(mpc.baseMVA) || ~isscalar(mpc.baseMVA) || ...
        ~isreal(mpc.baseMVA) || ~isfinite(mpc.baseMVA) || mpc.baseMVA <= 0
    error('baladin:caseData', 'baseMVA must be a positive finite scalar.');
end
if isempty(mpc.bus) || size(mpc.bus, 2) < VMIN || ...
        size(mpc.gen, 2) < PMIN || size(mpc.branch, 2) < ANGMAX
    error('baladin:caseData', 'Expected MATPOWER bus, gen and branch matrices.');
end
if ~isfield(mpc, 'gencost') || size(mpc.gencost, 1) ~= size(mpc.gen, 1) || ...
        size(mpc.gencost, 2) < COST
    error('baladin:cost', 'Supply one active-power cost per generator and no reactive-power costs.');
end

% Reject unsupported models before ext2int can run any extension callbacks.
for field = {'userfcn', 'user_constraints', 'A', 'N', 'H', 'Cw', 'fparm', ...
        'z0', 'zl', 'zu', 'dcline', 'reserves', 'softlims', 'storage'}
    if isfield(mpc, field{1}) && ~isempty(mpc.(field{1}))
        error('baladin:extension', 'The serial solver does not support mpc.%s.', field{1});
    end
end
ids = mpc.bus(:, BUS_I);
if ~isreal(ids) || any(~isfinite(ids) | ids < 1 | ids ~= fix(ids)) || ...
        numel(unique(ids)) ~= numel(ids) || ...
        ~all(ismember([mpc.gen(:, GEN_BUS); mpc.branch(:, F_BUS); mpc.branch(:, T_BUS)], ids))
    error('baladin:busIDs', 'Use unique positive integer bus IDs and valid generator and branch endpoints.');
end
if ~finite_real(mpc.gen(:, GEN_STATUS)) || any(~ismember(mpc.branch(:, BR_STATUS), [0 1]))
    error('baladin:caseData', 'Use finite generator statuses and branch statuses of 0 or 1.');
end
end

function [mpc,region] = internal_case(mpc,region)
% Apply the same in-service mask to bus rows and region labels exactly once.
define_constants;
ids = mpc.bus(:, BUS_I);
if isempty(region)
    region = mpc.bus(:, BUS_AREA);
end
if ~isnumeric(region) || ~isreal(region) || ~isvector(region) || numel(region) ~= numel(ids)
    error('baladin:region', 'Supply one numeric region label for each input bus row.');
end
region = full(double(region(:)));
internal = isfield(mpc, 'order') && isfield(mpc.order, 'state') && strcmp(mpc.order.state, 'i');
% ext2int skips filtering when the supplied case is already internal.
% Reject stale indexing after bus or service-status edits.
if internal && (~isequal(ids, (1:numel(ids))') || any(mpc.bus(:,BUS_TYPE) == NONE) || ...
        any(mpc.gen(:,GEN_STATUS) <= 0) || any(mpc.branch(:,BR_STATUS) ~= 1))
    error('baladin:internal', 'Edit the external case before calling ext2int to change network status.');
end
try
    mpc = ext2int(mpc);
catch err
    error('baladin:caseData', 'Cannot convert the case to internal numbering. %s', err.message);
end
if ~internal
    % Rows of a case already in internal order have been filtered once.
    region = region(mpc.order.bus.status.on);
end
labels = unique(region);
if numel(labels) < 2 || ~isequal(labels, (1:numel(labels))')
    error('baladin:region', 'Use consecutive labels 1 through N for at least two in-service regions.');
end
end

function validate_network(mpc)
% The serial formulation requires a connected system and a single reference.
define_constants;
bus = mpc.bus;
gen = mpc.gen;
br = mpc.branch;
if isempty(gen) || nnz(bus(:, BUS_TYPE) == REF) ~= 1
    error('baladin:network', 'The network requires an online generator and exactly one reference bus.');
end
[groups, isolated] = find_islands(mpc);
if numel(groups) ~= 1 || ~isempty(isolated)
    error('baladin:network', 'The in-service AC network must form one connected island.');
end
% Two generators in case1354pegase have unrestricted reactive output.
% Keep the original bounds so the barrier model omits the missing sides.
% Dispatch, active limits and the other required data must remain finite.
qbounds = gen(:,[QMIN QMAX]);
if ~finite_real(bus(:, 1:VMIN)) || ...
        ~finite_real(gen(:,[GEN_BUS PG QG VG MBASE GEN_STATUS PMAX PMIN])) || ...
        ~isreal(qbounds) || any(isnan(qbounds(:))) || ...
        ~finite_real(br(:, 1:ANGMAX))
    error('baladin:caseData', 'Only reactive generation limits may be infinite. Use real data without NaNs.');
end
if any(bus(:, VM) <= 0 | bus(:, VMIN) <= 0 | bus(:, VMIN) > bus(:, VMAX)) || ...
        any(gen(:, QMIN) == Inf | gen(:, QMAX) == -Inf) || ...
        any(gen(:, PMIN) > gen(:, PMAX) | gen(:, QMIN) > gen(:, QMAX))
    error('baladin:bounds', 'Use positive voltage magnitudes and ordered voltage and generator bounds.');
end
if any(br(:, RATE_A) < 0 | br(:, TAP) < 0 | (br(:, BR_R) == 0 & br(:, BR_X) == 0))
    error('baladin:branch', 'Branches require nonzero impedance and nonnegative RATE_A and TAP.');
end
unlimited = (br(:, ANGMIN) <= -360 & br(:, ANGMAX) >= 360) | ...
            (br(:, ANGMIN) == 0 & br(:, ANGMAX) == 0);
if ~all(unlimited)
    error('baladin:angleLimits', 'Branch angle difference limits are unsupported by the serial solver.');
end
if any(isload(gen)) || (size(gen, 2) >= PC2 && any(any(gen(:, [PC1 PC2]))))
    error('baladin:generator', 'Dispatchable loads and generator P-Q capability curves are unsupported.');
end
end

function mpc = normalize_costs(mpc)
% The driver and direct class calls use identical polynomial coefficients.
% Keep the normalized table in the returned case for totcost and int2ext.
define_constants;
gc = mpc.gencost;
cost_param = parseDistProblem.cost_coefficients(gc,size(mpc.gen,1));
if size(gc, 2) < COST + 2
    mpc.order.ext.gencost(:, COST+2) = 0;
end
gc(:,COST:COST+2) = cost_param;
gc(:, NCOST) = 3;
mpc.gencost = gc;
end

function ok = finite_real(data)
ok = isreal(data) && all(isfinite(data(:)));
end

function [results, checks] = baladin_results(mpc, problem, x, entries)
% baladin_results - Check the reassembled AC solution and restore case order.
%
%   [results, checks] = baladin_results(mpc, problem, x, entries)
%
%   mpc is the internally numbered MATPOWER case before partitioning.
%   entries indexes the four state blocks in each regional solution x{i}.
%   results uses the original case ordering, bus numbers and reference angle.
%   checks reports maximum residuals and positive limit violations.
%
% See also parseDistProblem.solution_back_to_mpc, makeSbus, totcost, int2ext.

define_constants;
[bus, gen, branch] = problem.solution_back_to_mpc(x, entries, 'rectangular');
% Copy only the solved columns. Keep the input BUS_AREA, generator MBASE
% and MATPOWER order maps, which may differ from the partitioned object.
V = bus(:,VM) .* exp(1j * deg2rad(bus(:,VA)));
mpc.gen(:,[PG QG VG]) = gen(:,[PG QG VG]);
mpc.branch(:,[PF QF PT QT]) = branch(:,[PF QF PT QT]);
mpc.f = sum(totcost(mpc.gencost, gen(:,PG)));

consensus = voltage_disagreement(problem,x,entries,V);

% A common phase rotation leaves injections and branch flows unchanged.
ref = find(mpc.bus(:, BUS_TYPE) == REF, 1);
rotation = deg2rad(mpc.bus(ref, VA)) - angle(V(ref));
V = V * exp(1j * rotation);
mpc.bus(:, VM) = abs(V);
mpc.bus(:, VA) = rad2deg(angle(V));

checks = solution_checks(mpc,V,consensus);
results = external_results(mpc);
end

function results = external_results(mpc)
% A solved MATPOWER case can supply the starting point for another OPF.
% Its model, multipliers and iteration count describe the previous solve.
% Keep the user's case fields and the order maps needed by int2ext.
define_constants;
if isfield(mpc,'success') && (isfield(mpc,'raw') || isfield(mpc,'om'))
    previous = {'om','x','mu','var','lin','nln','nle','nli','qdc','nlc', ...
        'cost','g','dg','df','d2f','raw'};
    mpc = rmfield(mpc,intersect(previous,fieldnames(mpc)));
end
if isfield(mpc,'success') && isfield(mpc,'iterations')
    % runpf stores a count at the top level, independently of MIPS.
    mpc = rmfield(mpc,'iterations');
end

% int2ext saves the active tables in order.int and reinstates excluded
% rows from order.ext. Clear old prices in both sets of rows. Preserve
% the original table widths when the input has no multiplier columns.
mpc = clear_prices(mpc);
mpc.order.ext = clear_prices(mpc.order.ext);
results = int2ext(mpc);
results.gen(results.order.gen.status.off, [PG QG]) = 0;
results.branch(results.order.branch.status.off, [PF QF PT QT]) = 0;
end

function tables = clear_prices(tables)
% BALADIN.m returns a primal solution. Zeros in these columns are placeholders.
define_constants;
tables.bus(:, LAM_P:min(MU_VMIN, end)) = 0;
tables.gen(:, MU_PMAX:min(MU_QMIN, end)) = 0;
tables.branch(:, MU_SF:min(MU_ANGMAX, end)) = 0;
end

function mismatch_pu = voltage_disagreement(problem,x,entries,V)
% Compare copies with their owners in the same reference frame. This
% physical check is independent of how the solver built the consensus rows.
mismatch_pu = 0;
for i = 1:problem.Nregion
    copies = problem.global_info.id_copy_bus{i};
    local = problem.e2i{i}(copies);
    xi = x{i}(:);
    copy_V = complex(xi(entries{i}{1}(local)), xi(entries{i}{2}(local)));
    mismatch = copy_V - V(copies);
    mismatch_pu = max(mismatch_pu, norm(mismatch, inf));
end
end

function checks = solution_checks(mpc,V,consensus)
define_constants;
checks.consensus_pu = consensus;
gen = mpc.gen;
branch = mpc.branch;
% Check complex injection balance on the unsplit network. Its admittance
% matrix includes each physical line once, including boundary lines.
Ybus = makeYbus(mpc);
Sbus = makeSbus(mpc.baseMVA, mpc.bus, mpc.gen);
checks.balance_pu = norm(V .* conj(Ybus * V) - Sbus, inf);
checks.voltage_pu = max([0; mpc.bus(:, VMIN) - abs(V); abs(V) - mpc.bus(:, VMAX)]);
% Largest individual violation across the MW and MVAr bounds.
checks.generation_mva = max([0;
    gen(:, PMIN) - gen(:, PG); gen(:, PG) - gen(:, PMAX);
    gen(:, QMIN) - gen(:, QG); gen(:, QG) - gen(:, QMAX)]);
Sf = complex(branch(:,PF), branch(:,QF));
St = complex(branch(:,PT), branch(:,QT));
rate = branch(:, RATE_A);
limited = rate > 0;
checks.flow_mva = max([0; max(abs(Sf(limited)), abs(St(limited))) - rate(limited)]);

% A pair of zero limits disables the angle constraint. Compute the wrapped
% from-minus-to angle directly to avoid a jump at the +/-180 degree cut.
amin = branch(:, ANGMIN);
amax = branch(:, ANGMAX);
limited = amin ~= 0 | amax ~= 0;
Vf = V(branch(:, F_BUS));
Vt = V(branch(:, T_BUS));
delta = rad2deg(angle(Vf(limited) .* conj(Vt(limited))));
checks.angle_deg = max([0; amin(limited) - delta; delta - amax(limited)]);
end
