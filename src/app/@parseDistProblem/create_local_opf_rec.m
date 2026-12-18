function [fi,noncon,lbx,ubx,x0,lbg,ubg,sigma,entries_pf,sens_user] = create_local_opf_rec(obj,i,weight)
    % create_local_opf_rec - Form the rectangular AC OPF for region i.
    %
    %   [fi, noncon, lbx, ubx, x0, lbg, ubg, sigma, entries_pf, sens_user] ...
    %       = obj.create_local_opf_rec(i, weight)
    %
    %   The decision vector x = [U; W; Pg; Qg] uses per-unit quantities.
    %   Voltage V = U + j W includes core buses followed by copies.
    %   Only generators at core buses contribute to fi and to local power
    %   balance. The state and constraint bounds apply componentwise.
    %
    %   The local cost fi(x) uses MATPOWER polynomials through degree two
    %   with Pg in MW. Use a zero reference angle for the slack bus.
    %   The four index vectors in entries_pf select the blocks of x.
    %
    %     lbx <= x <= ubx             Component bounds
    %     lbg <= noncon(x) <= ubg     Local constraints in the order below
    %
    %   In the analytical model the rows are squared voltage magnitudes,
    %   from-end and to-end MVA limits, active and reactive core balances,
    %   then equalities for fixed variables. A magnitude row is retained
    %   for every copy. A fixed copy magnitude has infinite bounds here.
    %   sigma weights the voltage components shared across regions.
    %
    %   The optional last output supplies [grad, J, H] = sens_user(x, lam).
    %   Multipliers lam follow the rows of noncon(x) before splitting lower
    %   and upper bounds. H includes the curvature of the local cost.
    %   This callback requires unrestricted branch angle differences.
    %   With nine outputs, active angle bounds strictly within (-90,90)
    %   degrees add tangent rows immediately after the voltage rows.
    %
    % See also parseDistProblem.create_distributed_opf, create_local_derivative_rec.

    % Use MATPOWER column names throughout. Bus and generator rows below
    % refer to the local case, including its local numbering of tie lines.
    [~, ~, REF, ~, ~, BUS_TYPE, PD, QD, ~, ~, ~, VM, VA, ~, ~, VMAX, VMIN] = idx_bus;
    % Branch column indices
    [F_BUS, T_BUS, ~, ~, ~, RATE_A, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ANGMIN, ANGMAX] = idx_brch;
    % Generator column indices
    [GEN_BUS, PG, QG, QMAX, QMIN, ~, ~, ~, PMAX, PMIN] = idx_gen;
    % Serial calls carry all regional cases. A single worker can also
    % supply just its own case while retaining its global region number i.
    if numel(obj.mpc_local)>1
        mpc  = obj.mpc_local(i);
    else
        mpc = obj.mpc_local;
    end
    if nargin<3 || isempty(weight)
        weight = obj.weight;
    end
    % A load-only region still needs empty matrices with the standard
    % columns so the same indexing and products work for zero generators.
    if isempty(mpc.gen)
        mpc.gen = zeros(0,PMIN);
    end

    % split_mpc already renumbered each local network. Its e2i map takes
    % parent bus numbers to the rows of this region's admittance matrix.
    id_core_bus = mpc.e2i(obj.global_info.id_core_bus{i});
    id_copy_bus = mpc.e2i(obj.global_info.id_copy_bus{i});
    id_gen      = mpc.gen(:,GEN_BUS);
    Nbus        = size(mpc.bus,1);
    Ngen        = numel(id_gen);
    Nbranch     = size(mpc.branch,1);
    Nx          = Nbus*2 + Ngen*2;
    Ncore       = numel(id_core_bus);
    % Ccore selects the owned rows only. Every local voltage participates
    % in the currents, but a copy has no independent nodal balance here.
    Ccore       = sparse(id_core_bus,id_core_bus,ones(Ncore,1),Ncore,Nbus);
    sigma       = ones(Nx,1);
    entries_pf{1} = 1:Nbus;                        % U
    entries_pf{2} = (Nbus+1):2*Nbus;               % W
    entries_pf{3} = (2*Nbus+1):(2*Nbus+Ngen);      % Pg
    entries_pf{4} = (2*Nbus+Ngen+1):2*(Nbus+Ngen); % Qg
    % Read NCOST even when the class is used directly on a MATPOWER
    % case. A two-coefficient row prices Pg linearly, including when
    % the matrix has extra columns to accommodate another generator.
    cost_param  = parseDistProblem.cost_coefficients(mpc.gencost,Ngen);
    % Convert physical demands and generation bounds to the same per-unit
    % base used by the admittance matrices and both branch-end ratings.
    baseMVA     = mpc.baseMVA;
    vmax        = mpc.bus(:,VMAX);
    vmin        = mpc.bus(:,VMIN);
    Pgmin       = mpc.gen(:,PMIN)/baseMVA;
    Qgmin       = mpc.gen(:,QMIN)/baseMVA;
    Pgmax       = mpc.gen(:,PMAX)/baseMVA;
    Qgmax       = mpc.gen(:,QMAX)/baseMVA;
    Fmax        = mpc.branch(:,RATE_A)/baseMVA;
    Fmax(mpc.branch(:,RATE_A) >= 1e10) = 0;    % MATPOWER unlimited rating
    Pd          = mpc.bus(:,PD)/baseMVA;
    Qd          = mpc.bus(:,QD)/baseMVA;
    Cg          = sparse(id_gen,1:Ngen,ones(Ngen,1),Nbus,Ngen);
    dtheta_max  = mpc.branch(:,ANGMAX)/180*pi;
    dtheta_min  = mpc.branch(:,ANGMIN)/180*pi;
    % Generator bounds act directly on Pg and Qg. Voltage bounds act
    % on U.^2 + W.^2, so the individual voltage components remain free.
    lbx         = [-inf*ones(Nbus,1);-inf*ones(Nbus,1);Pgmin;Qgmin];
    ubx         = [ inf*ones(Nbus,1); inf*ones(Nbus,1);Pgmax;Qgmax];
    % The caller places all regions in the same reference frame before
    % splitting so each copy starts with the same voltage as its owner.
    vang0       = mpc.bus(:,VA)/180*pi;
    vmag0       = mpc.bus(:,VM);
    U0          = vmag0.*cos(vang0);
    W0          = vmag0.*sin(vang0);
    Pg0         = mpc.gen(:,PG)/baseMVA;
    Qg0         = mpc.gen(:,QG)/baseMVA;
    x0          = vertcat(U0,W0,Pg0,Qg0);
    % Ybus gives local nodal currents. Yf and Yt preserve each end of
    % the branch model, including shunts, off-nominal taps and phase shifts.
    [Ybus,Yf,Yt]  = makeYbus(mpc);
    Gbus          = real(Ybus);
    Bbus          = imag(Ybus);
    Gf            = real(Yf);
    Bf            = imag(Yf);
    Gt            = real(Yt);
    Bt            = imag(Yt);
    from_bus      = mpc.branch(:, F_BUS);                           %% list of "from" buses
    to_bus        = mpc.branch(:, T_BUS);                           %% list of "to" buses
    Cf             = sparse(1:Nbranch,from_bus,ones(Nbranch,1),Nbranch,Nbus);
    Ct             = sparse(1:Nbranch,to_bus,ones(Nbranch,1),Nbranch,Nbus);
    % Cf*V and Ct*V select the voltages used in Sf and St. If one end
    % is a copy, the other end is a core bus shared with its neighbor.
    % Repeated ties contribute only one proximal weight per component.
    idx_core_to = ismember(from_bus,id_copy_bus);
    idx_core_from = ismember(to_bus,id_copy_bus);
    id_couple_bus = vertcat(from_bus(idx_core_from),to_bus(idx_core_to),id_copy_bus);
    id_couple_bus = unique(id_couple_bus);
    % Use the same weight on both components of each shared voltage.
    % Every other entry retains its initial unit proximal weight.
    sigma(entries_pf{1}(id_couple_bus)) = weight;
    sigma(entries_pf{2}(id_couple_bus)) = weight;

    % The real and imaginary parts of
    %   V .* conj(Ybus*V) + (Pd + 1j*Qd) - Cg*(Pg + 1j*Qg)
    % must vanish on the core rows. Keep all columns of Ybus so that
    % tie-line currents depend on the copies. Cg sums colocated units.
    eq_pf          = @(x)create_local_power_flow_equation_rec(x(entries_pf{1}),x(entries_pf{2}),...
        x(entries_pf{3}),x(entries_pf{4}),Gbus,Bbus,Pd,Qd,Cg,Ccore);
    Npf = numel(eq_pf(x0));
    % Only the region that owns the reference bus fixes its imaginary
    % voltage to zero. Copies inherit that value through consensus.
    slack_bus_entries = intersect(find(mpc.bus(:,BUS_TYPE) == REF),id_core_bus);
    idx_ref = entries_pf{2}(slack_bus_entries);
    lbx(idx_ref) = 0;
    ubx(idx_ref) = 0;

    % A fixed variable contributes one affine equality. Remove its box
    % bounds below to avoid introducing two slacks with zero interior.
    idx_bound = find(ubx == lbx);
    eq_ulb = @(x)x(idx_bound) - lbx(idx_bound);
    idx_x  = [entries_pf{1}(id_core_bus),entries_pf{2}(id_core_bus)];
    idx_u  = [entries_pf{1}(id_copy_bus),entries_pf{2}(id_copy_bus),entries_pf{3},entries_pf{4}];
    % Retain the original state/control selectors for callers requesting
    % reduced derivatives. The serial solver uses the full-space Hessian.
    if ~isempty(idx_bound)
        con_eq = @(x) [eq_pf(x);eq_ulb(x)];
        Nbound = numel(idx_bound);
        % Transfer fixed controls to the dependent variables. A fixed
        % voltage component adds one equation to the power balances.
        idx_x_bound = ismember(idx_x,idx_bound);
        idx_u_bound = ismember(idx_u,idx_bound);
        N_in_x = sum(idx_x_bound);
        N_in_copy = sum(idx_u_bound);
        if N_in_copy>0
            idx_x = [idx_x, idx_u(idx_u_bound)];
            idx_u(idx_u_bound) = [];
        end
        if N_in_x>0 && N_in_x <= numel(idx_u)
            idx_x = [idx_x, idx_u(1:N_in_x)];
            idx_u(1:N_in_x) = [];
        end
        N_x    = numel(idx_x);
        N_u    = numel(idx_u);
        lbx(idx_bound) = -inf;
        ubx(idx_bound) = inf;
    else
        con_eq = @(x) eq_pf(x);
        Nbound   = 0;
        N_x    = numel(idx_x);
        N_u    = numel(idx_u);
    end
    C.Cx = sparse(1:N_x,...
                  idx_x,...
                  true(N_x,1),N_x,Nx)';
    C.Cu = sparse(1:N_u,...
                  idx_u,...
                  true(N_u,1),N_u,Nx)';
    % Keep voltage limits on both sides of a cut for the local solves.
    % A fixed magnitude, however, must be imposed only by the owner.
    % Leave its copy row unbounded to keep the derivative ordering intact.
    fixed_copy = id_copy_bus(vmin(id_copy_bus) == vmax(id_copy_bus));
    ineq_voltage   = @(x) x(entries_pf{1}).^2 + x(entries_pf{2}).^2;
    % MATPOWER treats [0,0] and [-360,360] as unrestricted angles.
    % The original value-only path also supports tangent constraints.
    % The analytical callback has no angle rows, so never pair it with
    % that longer constraint vector or its multipliers.
    unlimited = (dtheta_min == 0 & dtheta_max == 0) | ...
                (mpc.branch(:,ANGMIN) <= -360 & mpc.branch(:,ANGMAX) >= 360);
    if nargout >= 10 && any(~unlimited)
        error('baladin:angleLimits', 'Analytical derivatives require unrestricted branch angles.');
    end
    idx_ad = ~unlimited & dtheta_max < pi/2 & dtheta_min > -pi/2;
    if any(~unlimited & ~idx_ad)
        error('baladin:angleLimits', ...
            'The value-only tangent model needs both angle bounds strictly inside (-90,90) degrees.');
    end
    idx_ad_from = from_bus(idx_ad);
    idx_ad_to   = to_bus(idx_ad);
    % The ratio imag(Vi*conj(Vj)) / real(Vi*conj(Vj)) equals
    % tan(theta_i - theta_j) for nonzero real part.
    ineq_angle_difference = @(x) (x(entries_pf{2}(idx_ad_from)) .* x(entries_pf{1}(idx_ad_to)) ...
                                - x(entries_pf{1}(idx_ad_from)) .* x(entries_pf{2}(idx_ad_to)))...
              ./(x(entries_pf{1}(idx_ad_from)) .* x(entries_pf{1}(idx_ad_to)) ...
            + x(entries_pf{2}(idx_ad_from)) .* x(entries_pf{2}(idx_ad_to)));
    ubg_ad = tan(dtheta_max(idx_ad));
    lbg_ad = tan(dtheta_min(idx_ad));
    if any(Fmax)
        ineq_line = @(x)create_local_branch_limit_rec(x(entries_pf{1}),...
            x(entries_pf{2}), Fmax, Gf, Bf, Gt, Bt, from_bus,to_bus);
        idx_limit = find(Fmax);
        % Here Nlimit counts both terminal rows. The derivative helper
        % takes idx_limit instead and counts the rated branches once.
        Nlimit    = numel(ineq_line(x0));
        noncon    = @(x)vertcat(ineq_voltage(x),ineq_angle_difference(x),ineq_line(x),con_eq(x));
    else
        ineq_line = [];
        idx_limit = [];
        Nlimit    = 0;
        noncon    = @(x)vertcat(ineq_voltage(x),ineq_angle_difference(x),con_eq(x));
    end
    % Stack squared voltage, optional angles, squared MVA violations at
    % both ends, then the P/Q balances and fixed-variable equalities.
    % The analytical Jacobian and Hessian use this same order.
    lbg = vertcat(vmin.^2,lbg_ad, -inf*ones(Nlimit,1),sparse(Npf+Nbound,1));
    ubg = vertcat(vmax.^2,ubg_ad, sparse(Nlimit,1),sparse(Npf+Nbound,1));
    lbg(fixed_copy) = -inf;
    ubg(fixed_copy) = inf;

    % Restore MW when evaluating each polynomial. Retain constant costs
    % for comparisons with MATPOWER even though they have no derivative.
    cost_const = sum(cost_param(:,3));
    if ~isempty(entries_pf{3})
        % Build the diagonal once. Its storage grows linearly with the
        % number of generators, even for a region with many units.
        Qcost = sparse(1:Ngen,1:Ngen,cost_param(:,1),Ngen,Ngen);
        fi = @(x) baseMVA^2*x(entries_pf{3})'*Qcost*x(entries_pf{3})...
                   + baseMVA*x(entries_pf{3})'*cost_param(:,2)+cost_const;
    else
        fi = @(x)0;
    end
    % d cost / d Pg_pu = 2*c2*baseMVA^2*Pg_pu + c1*baseMVA.
    % Capture these coefficients separately from the unscaled cost above.
    if nargout >= 10
        cost_param(:,1) = 2*baseMVA^2*cost_param(:,1);
        cost_param(:,2) = baseMVA*cost_param(:,2);
        sens_user = @(x,lam) create_local_derivative_rec( ...
            x(entries_pf{1}), x(entries_pf{2}), x(entries_pf{3}), lam, ...
            Ybus,Yf,Yt,Cg,Cf,Ct,Ccore,Nbus,Ngen,Nbranch,idx_limit, ...
            idx_bound,cost_param,ineq_line,C);
    end
end
