classdef iterInfo
    % iterInfo - Record local solves and the global residuals at each iterate.
    %
    %   logg = iterInfo(iter_max,Nx,Nlam,Nregion)
    %   info = logg.serial_summary()
    %
    %   initialALADIN allocates this log once. Each column k of X holds
    %   the regional solutions from the centers in Z(:,k). The coordinator
    %   adds a step to X(:,k) to obtain Y(:,k). At the next evaluation,
    %   Z(:,k+1) = Y(:,k). At the final point Y(:,end) = X(:,end).
    %
    %   fival(i,k) and iter_local(i,k) record the original cost and SQP
    %   step count of region i. Entry k of mu, primal_residual, kkt and
    %   barrier_kkt refers to the same local solutions. The paper calls
    %   the two global residuals E^0 (kkt) and E^mu (barrier_kkt).
    %   Row k of alpha stores the incoming fractions [beta^d, beta^p]
    %   from the fraction-to-the-boundary rule, with zeros at k = 1.
    %
    %   After run_distributed_algorithm returns, logg.iter is the number
    %   of evaluated points. The compact summary omits the state matrices.
    %
    % See also run_distributed_algorithm, iterInfo.post_loop_dataprocessing,
    %          coupledQP.check_termination_condition.
    properties
        iter              {mustBeNumeric}   % Current BALADIN iteration
        iter_local                          % Regional SQP steps per BALADIN iteration
        max_local                           % Largest regional step count at each iterate
        X               double      {mustBeNumeric}   % Stacked local solutions
        Y               double      {mustBeNumeric}   % Coordinated points
        Z               double      {mustBeNumeric}   % Proximal centers for local solves
        fval                                    % Total unscaled cost per iterate
        viol_constraint                         % Largest local violation
        fival                                   % One row of costs per region
        lam                   {mustBeNumeric}   % Shared multiplier columns
        rho            double {mustBeNumeric}   % Local proximal penalty
        mu             double {mustBeNumeric}   % Barrier target for s.*kappa
        computing_time double {mustBeNumeric}   % Wall time of the iteration loop in seconds
        alpha                                   % Applied [dual, primal] step fractions by row
        global_steplength    {mustBeNumeric}   % Norm of the outgoing coordination step
        combine_steplength                     % Norm of consecutive X differences
        primal_residual  {mustBeNumeric}       % ||sum_i A_i*x_i - b||_inf
        kkt                                    % Residual for the original problem
        barrier_kkt                            % Residual at the current mu
        dual_residual     {mustBeNumeric}      % Regional residual displayed as inf_du
        flag                                    % Solver convergence at the last point
        et                                      % Regional and coordinator timings in seconds
    end

    methods
        function obj = iterInfo(iter_max,Nx,Nlam,Nregion)
            % iterInfo - Reserve one column per BALADIN iteration.
            %   X, Y and Z retain the full state, including copies. The
            %   coupling multiplier has one row per consensus equation.
            if nargin == 0, return; end
            obj.X          = zeros(Nx,iter_max);
            obj.Y          = zeros(Nx,iter_max);
            obj.Z          = zeros(Nx,iter_max);
            obj.lam        = zeros(Nlam,iter_max);
            obj.fival      = zeros(Nregion,iter_max);
            obj.iter_local = zeros(Nregion,iter_max);
            obj.max_local  = zeros(iter_max,1);
            obj.et.local   = zeros(Nregion,iter_max);
            obj.et.global  = zeros(1,iter_max);

            % A run with iter_max evaluations has at most iter_max-1
            % differences between successive columns of X.
            obj.iter              = 1;
            obj.rho               = zeros(iter_max,1);
            obj.mu                = zeros(iter_max,1);
            obj.alpha             = zeros(iter_max,2);
            obj.global_steplength = zeros(iter_max,1);
            obj.combine_steplength = zeros(iter_max-1,1);
            obj.primal_residual   = zeros(iter_max,1);
            obj.kkt               = zeros(iter_max,1);
            obj.barrier_kkt       = zeros(iter_max,1);
            obj.dual_residual     = zeros(iter_max,1);
            obj.fval              = zeros(iter_max,1);
            obj.viol_constraint    = zeros(iter_max,1);
            obj.flag              = [];
        end

        function info = serial_summary(obj)
            % serial_summary - Export one row for each evaluated point.
            %
            %   info = logg.serial_summary()
            %
            %   Call this on the trimmed log from run_distributed_algorithm.
            %   fval sums unscaled regional generation costs. KKT includes
            %   scaled stationarity, feasibility and complementarity. Keep
            %   the residual at the current barrier target in its own column.
            %   info.converged describes the solver. run_distopf adds the
            %   network checks before setting the final success flag.
            %
            % See also iterInfo.post_loop_dataprocessing, run_distopf.

            info.converged = obj.flag;
            if obj.flag
                info.message = 'Converged.';
            else
                info.message = 'Iteration limit reached.';
            end
            info.iterations = obj.iter;
            info.kkt = obj.kkt(end);
            info.mu = obj.mu(end);
            info.history = [obj.fval(:) obj.kkt(:) obj.primal_residual(:) ...
                obj.mu(:) sum(obj.iter_local,1)' obj.barrier_kkt(:)];
            info.history_columns = {'cost','kkt','consensus','mu','local_steps','barrier_kkt'};
            % Keep the original six columns for callers that index history.
            % These vectors follow the same rows, even in silent solves.
            info.inf_pr = obj.primal_residual(:);
            info.inf_du = obj.dual_residual(:);
            info.alpha_du = obj.alpha(:,1);
            info.alpha_pr = obj.alpha(:,2);
            % The local_steps history column still sums all regions.
            info.max_local = obj.max_local(:);
            % Preserve the regional time matrix and the coordinator row
            % so callers can reproduce both totals from the same run.
            info.et = obj.et;
            info.et.loop = obj.computing_time;
        end

        obj = post_loop_dataprocessing(obj)
        plot_iter_info(obj,flag)
        plot_distance(obj,xref,fref,p)
    end
end
