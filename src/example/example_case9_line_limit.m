%% Solve case9 with its saved two-region split
% Run setup_baladin once before this example.
define_constants;
opt = struct('start', 'case', 'print_level', 0);
[base, flag] = run_distopf('case9', 2, opt);
assert(flag, base.baladin.message)

%% Lower the limit on the line between buses 6 and 7 from 150 to 20 MVA
% Keep the same region for each bus and the same starting voltages.
mpc = loadcase('case9');
mpc.branch(5, RATE_A) = 20;
[limited, flag] = run_distopf(mpc, base.baladin.region, opt);
assert(flag, limited.baladin.message)

%% Compare both ends of branch 5 and the generator at bus 2
% Each pair gives the apparent power at bus 6, then at bus 7.
before = hypot(base.branch(5, [PF PT]), base.branch(5, [QF QT]));
after = hypot(limited.branch(5, [PF PT]), limited.branch(5, [QF QT]));
bus2 = base.gen(:, GEN_BUS) == 2;

fprintf('                         Original    Limited\n')
fprintf('Bus 6 end (MVA)        %10.3f %10.3f\n', before(1), after(1))
fprintf('Bus 7 end (MVA)        %10.3f %10.3f\n', before(2), after(2))
fprintf('Bus 2 output (MW)      %10.3f %10.3f\n', base.gen(bus2, PG), limited.gen(bus2, PG))
fprintf('Generation cost        %10.3f %10.3f\n', base.f, limited.f)
fprintf('Cost increase %.2f%%\n', 100 * (limited.f - base.f) / base.f)

% These two checks are specific to the 20 MVA experiment.
assert(abs(max(after) - 20) < 1e-4, 'Expected branch 5 to reach 20 MVA.')
assert(limited.f > base.f, 'Expected the tighter limit to raise the cost.')
