%% test_9_rec - Inspect the two-region rectangular AC OPF on case9.
% Run the sections in order, or run the full script from the project root
% with run('src/example/rectangular/test_9_rec.m'). This example leaves
% the source folders on the path so the objects can be inspected afterwards.
% Use run_distopf for a case struct and automatic path cleanup.
%
% See also splitMPC, parseDistProblem, run_distributed_algorithm, test_baladin.

% Locate this example relative to the project, independent of the working
% folder. Avoid adding other experiments with duplicate function names.
src = fileparts(fileparts(fileparts(mfilename('fullpath'))));
app = fullfile(src, 'app');
opf = fullfile(app, 'create_OPF');
alg = fullfile(src, 'solver', 'BALADIN');
addpath(src, app, opf, fullfile(opf,'rectangular'), alg, ...
    fullfile(alg,'aux_func'), fullfile(alg,'option'), '-begin');

%% Load the case and choose an initial voltage
% MatPowerCasefile converts the named case to consecutive bus numbers.
% Use the same initial Pg and Qg as the case, with V = 1 + j0 everywhere.
mpc = MatPowerCasefile('case9');
mpc = mpc.flat_start('unit');

%% Load bus areas and split the case
% Each entry of area describes one bus. Keep the parent bus order so
% entries in conn_info can be read directly against the case9 diagram.
n_areas = 2;
weight  = 1e2;
rho     = 1e0;
area = [1,2,1,1,1,1,2,2,2];
mpc = mpc.assign_bus_area(area');
mpcs = splitMPC(mpc);
mpcs = mpcs.split_mpc;
assert(mpcs.Nregion == n_areas);

% Lines 6 -> 7 and 9 -> 4 cross the boundary. Region 1 needs copies of
% buses 7 and 9. Region 2 needs copies of 4 and 6. The real and imaginary
% parts of each of these four copies give eight consensus equations.
% For branch 9, read the second row as [from area, to area, from bus,
% to bus] = [2 1 9 4]. The i2e maps place bus 4 at local row 3 in
% region 1 (owner) and local row 5 in region 2 (copy).
disp(mpcs.conn_info);

%% Build the rectangular model
% con{i} contains all local constraint rows. Matching lower and upper
% entries in lbc{i} and ubc{i} designate equalities. The last output
% sens{i} differentiates those rows with respect to [U; W; Pg; Qg].
% The paper writes this state as (u_ell,w_ell,p_ell^g,q_ell^g).
problem = parseDistProblem(mpcs,weight);
[fi,con,lbx,ubx,x0,lbc,ubc,AA,b,sigma,lam0,entries,sens] = ...
    problem.create_distributed_opf('rectangular');
% For this partition, region 1 contributes 18 columns and region 2
% contributes 14. Inspect full(A([6 8],[3 10 23 29])) to see the two
% equations for bus 4. Each row subtracts a copy from its owner.
A = horzcat(AA{:});
% Equal copies at the flat start satisfy A*x0 = b. To check power balance
% separately, set c1 = con{1}(x0{1}) and inspect c1([22 27]). Bus 4
% still has a reactive mismatch of -0.167 p.u. from line charging.
assert(norm(A*vertcat(x0{:})-b,inf) < 1e-12);

%% Configure serial BALADIN
% The original proximal weights are 100 at shared voltages and 1
% elsewhere. rho scales the whole proximal term. AlgOption.serial selects
% analytical derivatives, regional SQP and MATLAB backslash.
% Use a tighter stopping tolerance for the final comparison with MIPS.
% This example checks the whole state as well as network feasibility.
opt = baladin_options('print_level',5,'boundary_weight',weight,'rho',rho,'tol',1e-8);
option = AlgOption.serial(opt);
option.iter_max = 50;

% Bind each cost, constraint and derivative to its own regional state.
% Set a breakpoint here to evaluate fi{i}(x0{i}) or con{i}(x0{i}).
local_funs = repmat(localFuns,1,problem.Nregion);
for i = 1:problem.Nregion
    local_funs(i) = localFuns(fi{i},lbx{i},ubx{i},con{i},lbc{i},ubc{i},sens{i});
end

%% Solve OPF using the BALADIN classes
% xopt stacks all regions, including their copies. The reconstruction
% scatters only the core-bus states into the original MATPOWER rows.
[xopt,logg,flag] = run_distributed_algorithm(local_funs,x0,lam0,AA,b,sigma,option);
assert(flag, 'The distributed solver reached its iteration limit.');
% Bus 4 uses the owner's complex(xopt(3),xopt(10)). The copy in columns
% 23 and 29 has served its purpose. Branch row 9 now appears once, with
% both end powers measured into the line, so PF + PT is its MW loss.
[bus,gen,branch] = problem.solution_back_to_mpc(xopt,entries,'rectangular');
consensus = norm(A*xopt-b,inf);

%% Check the result with an independent centralized solution
% MIPS is called only here. Project its solution into the same regional
% order, including all copies, to compare the full per-unit state.
[xref,fref] = problem.run_centralized_opf('matpower','rectangular');
state_error = norm(xref-xopt,inf);
cost_error = abs(logg.fval(end)-fref);
fprintf('Maximum state error %.3g p.u., cost gap %.3g, consensus %.3g p.u.\n', ...
    state_error,cost_error,consensus);
assert(state_error < 1e-5 && cost_error < 1e-4 && consensus < option.tol);
% Optional interactive comparison of every iterate against MIPS
% logg.plot_distance(xref,fref,inf)
