classdef parseDistProblem < splitMPC
    % parseDistProblem - Form regional OPF models from a partitioned case.
    %
    %   problem = parseDistProblem(net)
    %   problem = parseDistProblem(net, weight)
    %
    %   net is the result of net.split_mpc(). Its local cases contain
    %   both core buses and copies of the neighboring buses. Each region
    %   has its own objective and constraints. The consensus matrices link
    %   the two voltage components of every copy to those of its owner.
    %
    %   weight sets the diagonal proximal weight on shared voltages
    %   (default 1).
    %   The rectangular formulation uses the original generation costs.
    %
    %   For region i, let x{i} = [U; W; Pg; Qg] with V = U + 1j*W.
    %   The distributed OPF minimizes the sum of the regional costs
    %   subject to local bounds, local AC equations and the common
    %   linear equation sum_i Ai{i}*x{i} = 0. Copies add voltage
    %   variables to x{i}. Power balances remain with their owners.
    %
    %   With src/app, create_OPF and create_OPF/rectangular on the path,
    %     net = splitMPC('case9');
    %     net = net.assign_bus_area([1 2 1 1 1 1 2 2 2]);
    %     problem = parseDistProblem(net.split_mpc(), 100);
    %     problem = problem.create_distributed_opf('rectangular');
    %     problem.Nxi                    % [18; 14]
    %     problem.objective{1}(problem.y0{1})
    %
    % See also splitMPC.split_mpc, parseDistProblem.create_distributed_opf.

    properties
        objective          % One local cost function per region
        noncon             % Combined rectangular constraint functions
        lbg                % Lower bounds in noncon row order
        ubg                % Upper bounds in noncon row order
        sens               % Derivative callbacks for the regional models
        Ai                 % Consensus blocks, sum_i Ai{i}*x{i} = 0
        lby                % Lower variable bounds by region
        uby                % Upper variable bounds by region
        y0                 % Initial state vectors
        lam0               % Initial consensus multipliers
        Nxi                % Regional state dimensions
        weight             % Proximal weight on shared voltages
    end

    methods (Static)
        function cost_param = cost_coefficients(gc,ng)
            % cost_coefficients - Express polynomial costs in powers of MW.
            %
            %   cost_param = parseDistProblem.cost_coefficients(gc,ng)
            %   gc is MATPOWER's gencost table with one polynomial per
            %   generator. Each of the ng output rows holds [c2 c1 c0] for
            %   c2*Pg^2 + c1*Pg + c0, with Pg expressed in MW.
            %
            % See also idx_cost, totcost, parseDistProblem.create_local_opf_rec.

            [~,POLYNOMIAL,MODEL,~,~,NCOST,COST] = idx_cost;
            if ng == 0 && isempty(gc)
                cost_param = zeros(0,3);
                return
            end
            if size(gc,1) ~= ng || size(gc,2) < COST || ...
                    ~isreal(gc) || any(~isfinite(gc(:))) || ...
                    any(gc(:,MODEL) ~= POLYNOMIAL) || any(~ismember(gc(:,NCOST),1:3)) || ...
                    size(gc,2) < COST-1 + max(gc(:,NCOST))
                error('baladin:cost', ...
                    'Supply one finite active-power polynomial of degree at most two per generator.');
            end
            % NCOST gives the number of meaningful coefficients, even
            % when a shorter row has trailing zeros in a mixed table.
            % A linear cost [c1 c0] becomes [0 c1 c0], retaining c0.
            if all(gc(:,NCOST) == 3)
                cost_param = gc(:,COST:COST+2);
                return
            end
            cost_param = zeros(ng,3);
            for n = 1:3
                k = gc(:,NCOST) == n;
                if any(k)
                    cost_param(k,4-n:3) = gc(k,COST:COST+n-1);
                end
            end
        end
    end

    methods
        function obj = parseDistProblem(mpc,weight)
            % parseDistProblem - Retain the split case and boundary weight.
            %   The parent constructor copies the local numbering maps.
            %   Reusing them avoids a second conversion of the same buses.

            obj = obj@splitMPC(mpc);
            if nargin>1 && ~isempty(weight)
                obj.weight  = weight;
            else
                obj.weight  = 1;
            end
        end

        function obj = global_inf_to_cell(obj)
            % global_inf_to_cell - Convert a row per region to a cell array.
            %   The current split_mpc already uses cells so regions may
            %   own different numbers of buses.
            if isnumeric(obj.global_info.id_core_bus)
                id = obj.global_info.id_core_bus;
                obj.global_info.id_core_bus = cell(obj.Nregion,1);
                for i = 1:obj.Nregion
                    obj.global_info.id_core_bus{i} = id(i,:);
                end
            end
        end

        % Regional models and their consensus constraints.
        [fi,noncon,lbx,ubx,x0,lbg,ubg,AAi,b,sigma,lam0,entries_pf,sens] = create_distributed_opf(obj, volt_type)
        [fi,noncon,lbx,ubx,x0,lbg,ubg,sigma,entries_pf,sens] = create_local_opf_rec(obj,i,weight)
        AA = create_local_consensus_matrix(obj,type,j)

        % Project references into regional order and reassemble solutions.
        [xref, fref] = run_centralized_opf(obj, solver, coordinate)
        [bus, gen, branch] = solution_back_to_mpc(obj, xopt, entries, type)
        obj = calc_branch_flow(obj)

        function obj = run_optimal_power_flow(obj,option)
            % run_optimal_power_flow - Solve the unsplit network with MATPOWER.
            %   obj = obj.run_optimal_power_flow(mpopt) retains the region maps.
            if nargin>1
                obj = run_optimal_power_flow@MatPowerCasefile(obj,option);
            else
                obj = run_optimal_power_flow@MatPowerCasefile(obj);
            end
        end

        function obj = run_power_flow(obj,option)
            % run_power_flow - Run MATPOWER power flow on the parent network.
            %   obj = obj.run_power_flow(mpopt) updates the parent tables.
            if nargin>1
                obj = run_power_flow@MatPowerCasefile(obj,option);
            else
                obj = run_power_flow@MatPowerCasefile(obj);
            end
        end

        function [Vang, Vmag, P, G] = extract_results(obj, type)
            % extract_results - Read parent voltage and power vectors.
            %   'PF' selects net injections by bus and 'OPF' generation by unit.
            [Vang, Vmag, P, G] = extract_results@MatPowerCasefile(obj, type);
        end
    end
end
