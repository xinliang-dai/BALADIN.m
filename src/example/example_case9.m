%% Two-region AC OPF on the nine-bus network
% Run setup_baladin before opening this example.
[results, flag] = run_distopf('case9', 2);
assert(flag, results.baladin.message)

% Compare the distributed cost with the centralized AC OPF.
[ref, pass] = mips_reference('case9');
assert(pass, 'The MATPOWER reference failed.')
fprintf('BALADIN cost %.5E | MIPS cost %.5E\n', results.f, ref.f)
