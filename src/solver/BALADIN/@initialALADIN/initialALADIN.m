classdef initialALADIN
    % initialALADIN - Assemble regional NLPs and their coordination problem.
    %
    %   [alg, logg] = initialALADIN(local_funs, x0, Ai, b, sigma, option)
    %
    %   local_funs(i) holds region i's original objective, bounds and
    %   derivative callback. The columns of Ai{i} follow the entries
    %   of x0{i}. All regions contribute to the same consensus rows
    %
    %       A * vertcat(x0{:}) - b = sum_i Ai{i} * x0{i} - b.
    %
    %   sigma{i} gives the diagonal weights on deviations from the
    %   coordinated point. Pass [] for sigma to use unit weights.
    %   For the serial OPF, supply option = AlgOption.serial(opt),
    %   where opt comes from baladin_options.
    %
    %   alg.decoupled_nlp(i) stores the scaled local barrier model.
    %   alg.coupled_qp stores the shared voltage equations. logg is
    %   an iterInfo object ready for the first regional solve.
    %
    %   In the two-region case9 example, pause run_distributed_algorithm
    %   just after its call to initialALADIN. Inspect these expressions.
    %     [alg.Nregion alg.Nx alg.Nlam]     % [2 32 8]
    %     alg.entries_x{2}                  % 19:32
    %     [alg.decoupled_nlp.Nsi]           % [34 26] local slacks
    %
    % See also localFuns, decoupledNLP, coupledQP, iterInfo, AlgOption.serial,
    %          run_distributed_algorithm.

    properties
        decoupled_nlp   decoupledNLP   % One nonlinear problem per region
        coupled_qp      coupledQP      % Coordination problem
        A                              % Consensus matrix [Ai{1} ... Ai{Nregion}]
        b                              % Target in A*x = b
        Nx                             % Stacked state length, excluding slacks
        Nlam                           % Number of consensus multipliers
        Nregion                        % Number of regional problems
        entries_x                      % Indices in the stacked state
        entries_eq                     % Indices in stacked equality multipliers
        entries_iq                     % Indices in stacked inequality multipliers
        Df            double    = 1    % Common cost scale
        option        AlgOption        % Serial algorithm settings
    end

    methods
        function [alg,logg] = initialALADIN(local_funs,x0,Ai,b,sigma,option)
            % initialALADIN - Set up a solve and preallocate its iteration log.
            %   Empty construction leaves the model fields unpopulated.

            if nargin >0
                % Stack columns in the same order as x0. For rectangular
                % OPF, each row subtracts a copy voltage component from
                % the component at its owner. Generation columns are zero.
                alg.A              = horzcat(Ai{:});
                alg.b              = b;
                alg.Nregion        = numel(local_funs);
                if ~isequal(alg.Nregion,numel(x0),numel(Ai))
                    error('Dimension error: region number for local functions, xi, Ai are not equal');
                end
                [alg.Nlam, alg.Nx] = size(alg.A);
                % decoupledNLP.initialization expands an empty local
                % weight to an identity of the correct regional size.
                if isempty(sigma)
                    sigma      = cell(alg.Nregion,1);
                end
                % The first proximal center is the supplied initial state.
                % mu sets the barrier target. rho weights the local
                % quadratic penalty around this center.
                logg           = iterInfo(option.iter_max, alg.Nx, alg.Nlam, alg.Nregion);
                logg.mu(1)     = option.mu0;
                logg.rho(1)    = option.rho0;
                logg.Z(:,1)    = vertcat(x0{:});
                % Use one cost scale for the whole network. Scaling
                % regional costs independently would change the relative
                % price of generation across a tie line. At x0 choose
                %   Df = gmax / max(gmax, max_i norm(grad_i,1)).
                % A region with no generation contributes zero. Each
                % local barrier model also scales its nonlinear rows
                % using the largest absolute Jacobian entry per row.
                for i = 1:alg.Nregion
                    grad = local_funs(i).sens(x0{i},[]);
                    alg.Df = min(alg.Df, option.gmax/max(option.gmax,norm(grad,1)));
                end
                % The three stacked vectors have independent offsets.
                % distribute_variables uses them to recover regional
                % states or multipliers from a full coordination step.
                [alg.entries_x,alg.entries_eq, alg.entries_iq]  = deal(cell(alg.Nregion,1));
                idx_x_start    = 1;
                idx_eq_start    = 1;
                idx_iq_start    = 1;
                alg.decoupled_nlp(alg.Nregion) = decoupledNLP;
                [fi,viol] = deal(zeros(alg.Nregion,1));
                for i = 1:alg.Nregion
                    % Convert variable and constraint bounds to equality
                    % rows and one-sided inequalities before allocating the
                    % slacks. A two-sided limit contributes two multipliers.
                    alg.decoupled_nlp(i) = ...
                        decoupledNLP(local_funs(i),Ai{i},sigma{i});
                    [alg.decoupled_nlp(i),fi(i),viol(i)]= ...
                        alg.decoupled_nlp(i).initialization(x0{i},option,alg.Df);
                    % Map region i into the stacked primal vector.
                    idx_x_end        = idx_x_start + alg.decoupled_nlp(i).Nxi - 1;
                    alg.entries_x{i} = idx_x_start:idx_x_end;
                    idx_x_start      = idx_x_end + 1;
                    % Inequality and equality multipliers have separate
                    % offsets because their counts vary across regions.
                    idx_iq_end        = idx_iq_start + alg.decoupled_nlp(i).Niq  - 1;
                    alg.entries_iq{i} = idx_iq_start:idx_iq_end;
                    idx_iq_start      = idx_iq_end + 1;
                    idx_eq_end        = idx_eq_start + alg.decoupled_nlp(i).Neq - 1;
                    alg.entries_eq{i} = idx_eq_start:idx_eq_end;
                    idx_eq_start      = idx_eq_end + 1;
                end
                alg.option             = option;
                % Record the initial trial values at x0. The serial loop
                % logs the actual cost and maximum violation after solving
                % the regions at the first center.
                logg.fval(1)            = sum(fi);
                logg.viol_constraint(1) = sum(viol)*10;
                % The coordinator reuses the consensus rows throughout
                % the solve. Its Newton coefficients change each iteration.
                alg.coupled_qp = coupledQP(alg);
            end
        end
        % Split a state or multiplier vector using the stored offsets.
        xi                       = distribute_variables(obj,X,type)
    end
end
