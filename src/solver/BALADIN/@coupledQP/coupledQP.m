classdef coupledQP
    % coupledQP - Coordinate region steps subject to shared bus voltages.
    %
    %   qp = coupledQP(alg)
    %   qp = qp.initial_QP(derivative,consensus_res,lam,mu,k)
    %
    %   initialALADIN creates a coordinator once per solve. It stores
    %   AQP = [A{1} ... A{Nregion}] and the target b for AQP*x = b.
    %   At iteration k, bQP is the signed mismatch at the local solutions.
    %   The linearized consensus equation for the step p is AQP*p = -bQP.
    %
    %   In the serial path, Bbar is the dual Hessian W_ell in (6).
    %   Regional hbar excludes Ai*xi, already present in bQP. The driver
    %   assembles W and h and solves W*dlam = -h for Nlam multipliers.
    %
    % See also localDerivative.condensing_derivatives, initialALADIN,
    %          coupledQP.check_termination_condition, run_distributed_algorithm.

    properties
        AQP       % Consensus matrix in stacked state order
        bQP       % Current signed residual AQP*x - b
        b         % Fixed consensus target, zero in BALADIN.m
        Nx        % Number of regional variables, including voltage copies
        Nlam      % Number of consensus equations
        k         % BALADIN iteration
        mu        % Barrier target selected for the next direction
        lam       % Shared multipliers at the current local solutions
        option    AlgOption
    end

    methods

        function obj = coupledQP(alg)
            % coupledQP - Store the consensus map shared by all iterations.
            obj.option    = alg.option;
            obj.Nx        = alg.Nx;
            obj.Nlam      = alg.Nlam;
            obj.AQP       = alg.A;
            obj.b         = alg.b;
        end

        function coupledQP = initial_QP(coupledQP,~,consensus_res,lam,mu,k)
            % initial_QP - Prepare the coordination equations for iteration k.
            %
            %   qp = qp.initial_QP(derivative,consensus_res,lam,mu,k)
            %
            %   consensus_res was evaluated before the barrier update.
            %   Lowering mu changes complementarity and leaves that
            %   voltage mismatch unchanged.
            coupledQP.k         = k;
            coupledQP.mu        = mu;
            coupledQP.lam       = lam;
            % The regions already condensed their derivatives. Store
            % the mismatch for the right-hand side. The driver adds
            % the projected regional responses in consensus row order.
            coupledQP.bQP       = consensus_res;
        end

        % Check regional residuals and consensus before coordination.
        [flag, consensus_residual, logg]   = check_termination_condition(obj,xi,logg, derivative)
    end
end
