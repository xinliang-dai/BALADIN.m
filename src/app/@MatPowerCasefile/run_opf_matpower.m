function obj = run_opf_matpower(obj,option)
    % run_opf_matpower - Solve a complete network as a reference AC OPF.
    %
    %   solved = obj.run_opf_matpower()
    %   solved = obj.run_opf_matpower(mpopt)
    %
    %   The default uses MIPS with a tight tolerance for comparing costs
    %   and dispatch. Pass a MATPOWER options struct to override it.
    %   The result property contains success, elapsed time and per-unit
    %   solution vectors. The bus and gen tables retain MATPOWER units.
    %
    % See also runopf, mpoption, extractResult, parseDistProblem.run_centralized_opf.

    % MATPOWER accepts a case struct. The solved tables are copied back
    % to the same value class so the caller retains its regional maps.
    mpc  = copy_object(obj);
    if nargin<2 || isempty(option)
        % Set all four MIPS stopping tests explicitly. Suppress both
        % the iteration log and the final MATPOWER report so the example
        % can print the reference alongside the distributed result.
        tol = 1e-9;
        option = mpoption('opf.ac.solver','MIPS','verbose',0,'out.all',0, ...
            'opf.violation',tol,'mips.feastol',tol,'mips.gradtol',tol, ...
            'mips.comptol',tol,'mips.costtol',tol);
    end
    mpc = runopf(mpc,option);
    % Keep all solved columns in the case, even for a failed solve.
    % Check result.success before using them as a numerical reference.
    obj = copy_object(mpc,obj);
    if isfield(mpc, 'success')
        obj.result = extractResult(mpc);
    end
end
