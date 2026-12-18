classdef decoupledNLP
    % decoupledNLP - Prepare and solve one regional nonlinear problem.
    %
    %   nlp = decoupledNLP(fun, Ai, sigma)
    %   [nlp, cost, violation] = nlp.initialization(x0, option, Df)
    %
    %   fun contains the unscaled local model. Ai*x is this region's
    %   contribution to the consensus equations. sigma weights deviations
    %   from the coordinated point. All regions use the same objective
    %   scale Df so the relative cost of generation is preserved.
    %
    %   initialization returns a value object. Keep the updated nlp
    %   to access its barrier model and transformed constraint counts.
    %   For one region of an initialized BALADIN problem, inspect
    %     nlp = alg.decoupled_nlp(i);
    %     [nlp.Nxi, nlp.Niq, nlp.Neq]
    %     s = ones(nlp.Nsi,1);
    %     r = nlp.barrier_funs.con(x0{i},s);
    %   r stacks Niq inequality residuals including their slacks, then
    %   Neq equality residuals. Consensus is tested across all regions.
    %
    % See also localFuns, initialALADIN, decoupledNLP.solve_NLP.

    properties (SetAccess = immutable)
        original_funs  localFuns    % Unscaled model in local variable order
    end
    properties
        Ai                          % Consensus rows by local variables
        sigma                       % Diagonal proximal weight matrix
        option         AlgOption    % Local copy of the solver settings
        barrier_funs   localFuns    % Scaled callbacks for the SQP step
        Nxi                   % Local variables, excluding slacks
        Neq                   % Local equalities after bound conversion
        Niq                   % Local inequalities after bound conversion
        Nlami                 % Number of global consensus equations
        Nsi                   % One slack per inequality
        % Given the original Jacobian J, the two transformed Jacobians
        % are Je = Ce*J + Be and Ji = Ci*J + Bi.
        Ce                    % Nonlinear rows contributing to equalities
        Ci                    % Nonlinear rows contributing to inequalities
        Be                    % Fixed variables as equality rows
        Bi                    % Variable limits as inequality rows
    end

    methods
        function nlp = decoupledNLP(varargin)
            % decoupledNLP - Bind one region to its coupling and weights.
            if nargin>0
                names = {'original_funs','Ai','sigma'};
                for i = 1:nargin
                    nlp.(names{i}) = varargin{i};
                end
            end
        end
        function [nlp,fval,constr_viol] = initialization(nlp,x0,option,Df)
            % initialization - Build the barrier model at the first iterate.
            %   Columns of Ai, variable bounds and x0 must all use the
            %   same order. Nxi counts only the entries of x0. Nlami
            %   includes every consensus row, even when Ai has a zero
            %   row because the owner and copy lie in other regions.
            %   fval and constr_viol use the original model at x0.
            nlp.option = option;
            [nlp.Nlami, nlp.Nxi] = size(nlp.Ai);
            if ~isequal(nlp.Nxi, numel(x0), numel(nlp.original_funs.lbx), numel(nlp.original_funs.ubx))
                error('baladin:dimension', 'Ai, x0, lbx and ubx must agree on the local state size.');
            end
            [fval,constr_viol,nlp.Neq,nlp.Niq] = nlp.original_funs.evaluate_trial_point(x0);
            % Neq and Niq initially describe con(x0). The barrier step
            % also counts variable limits and splits two-sided bounds.
            nlp = nlp.build_barrier_functions(x0,Df);
            % The quadratic term is rho/2 * (x-z)' * sigma * (x-z).
            % Turn the supplied vector into a sparse diagonal. A shared
            % voltage can receive a larger weight without introducing
            % cross terms. Empty sigma gives all components unit weight.
            eye_matrix = speye(nlp.Nxi);
            if isempty(nlp.sigma)
                nlp.sigma = eye_matrix;
            else
                nlp.sigma = eye_matrix .* nlp.sigma;
            end
        end

        % Transform the bounds once. Each SQP step then evaluates the
        % residuals and derivatives on the same scaled model.
        obj = build_barrier_functions(obj,x0,Df)
        [x,s,lam_iq,lam_eq,sens,info] = solve_NLP(obj,z,s,lam_iq,lam_eq,lam,rho,mu)
        [x,s,lam_iq,lam_eq,sens,info] = solve_nlp_sqp(obj,z,s,lam_iq,lam_eq,lam,rho,mu)
    end
end
