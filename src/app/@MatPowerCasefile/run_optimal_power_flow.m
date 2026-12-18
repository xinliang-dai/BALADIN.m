function obj = run_optimal_power_flow(obj,option)
    % run_optimal_power_flow - Run OPF with the original example settings.
    %
    %   solved = obj.run_optimal_power_flow()
    %   solved = obj.run_optimal_power_flow(mpopt)
    %
    %   The historical defaults ignore branch angle difference limits.
    %   Supply mpopt to select the desired limits and solver explicitly.
    %   Check solved.result.success before using the solution.
    %
    % See also MatPowerCasefile.run_opf_matpower, mpoption, runopf.

    if nargin<2 || isempty(option)
        % Preserve the tolerances used by the early centralized examples.
        % run_opf_matpower has its own stricter defaults for comparisons.
        option = mpoption('opf.violation',1e-8, 'mips.costtol',1e-8, ...
            'mips.gradtol',1e-8, 'mips.comptol',1e-8, 'opf.ignore_angle_lim',1);
    end
    % Use the same conversion and result extraction for both entry points.
    obj = obj.run_opf_matpower(option);
end
