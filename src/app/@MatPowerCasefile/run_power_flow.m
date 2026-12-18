function obj = run_power_flow(obj,option)
    % run_power_flow - Solve a MATPOWER power flow for the current case.
    %
    %   solved = obj.run_power_flow()
    %   solved = obj.run_power_flow(mpopt)
    %
    %   Use solved.result.success to check convergence. Solved voltage
    %   magnitudes and angles are in bus columns VM and VA. The gen table
    %   includes the reference dispatch and reactive power adjustments.
    %
    % See also runpf, mpoption, MatPowerCasefile.extract_results.

    % Pass the electrical data to MATPOWER as a case struct. runpf uses
    % the current dispatch and loads without minimizing generation cost.
    mpc  = copy_object(obj);
    if nargin<2 || isempty(option)
        mpc = runpf(mpc);
    else
        mpc = runpf(mpc,option);
    end
    % Retain the class and its numbering maps. extractResult converts VA
    % to radians and power to per unit for comparison with regional states.
    obj = copy_object(mpc,obj);
    if isfield(mpc, 'success')
        obj.result = extractResult(mpc);
    end
end
