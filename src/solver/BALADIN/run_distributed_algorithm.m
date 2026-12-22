function [xopt_stacked, logg, flag, xopt] = run_distributed_algorithm(nlps,x0,lam_cons_0,A,b,sigma,option)
    % run_distributed_algorithm - Coordinate regional BALADIN solves.
    %
    %   [xopt_stacked, logg, flag, xopt] = run_distributed_algorithm( ...
    %       nlps, x0, lam_cons_0, A, b, sigma, option)
    %
    %   nlps(i) stores the original cost, bounds and derivative callbacks.
    %   x0{i} and sigma{i} specify the initial state and proximal weights.
    %   The consensus rows satisfy sum_i A{i}*x{i} = b with multipliers
    %   initialized to lam_cons_0. The serial driver uses AlgOption.serial.
    %
    %   Each regional SQP solve starts at zi{i} and penalizes displacement
    %   from that center with rho*sigma{i}. The coordination step uses
    %   the original stationarity equations and a shared multiplier step.
    %   mu is the target product of each slack and its inequality multiplier.
    %
    %   xopt{i} contains the last evaluated point in region i. Its voltage
    %   copies remain in place. xopt_stacked = vertcat(xopt{:}) has the
    %   same order as the columns of horzcat(A{:}).
    %
    %   logg.X(:,k)   Local solutions checked for convergence at iteration k
    %   logg.Z(:,k)   Centers used to obtain those solutions
    %   logg.Y(:,k)   Coordinated point used for Z(:,k+1), or X(:,k) at exit
    %   logg.lam(:,k) Shared multipliers supplied to all local solves
    %
    %   Each iteration k evaluates one decoupled point. Several k may
    %   share a barrier target. The serial stopping test requires both
    %   the original KKT residual E^0 and mu to meet tol.
    %   On an iteration limit, logg still includes the final evaluation.
    %   run_distopf also checks the reconstructed MATPOWER network.
    %
    % See also AlgOption.serial, initialALADIN, decoupledNLP.solve_nlp_sqp,
    %          localDerivative.condensing_derivatives, iterInfo.serial_summary.

    % Copyright (c) 2022-2026, Xinliang Dai
    % SPDX-License-Identifier: BSD-3-Clause
    % See LICENSE in this folder and THIRD_PARTY_NOTICES.md at the project root.

    [alg, logg]    = initialALADIN(nlps,x0,A,b,sigma,option);
    decoupled_nlp  = alg.decoupled_nlp;
    % Each region starts at its own x0. The first coordination increment
    % is zero, so the first proximal center z is exactly this initial state.
    zi     = x0;
    xi     = x0;
    [si,lam_eq,lam_iq,dxi,dsi,dlam_iq,dlam_eq,info] = deal(cell(alg.Nregion,1));
    % Start strictly inside the positive orthant for the barrier variables.
    % Equality multipliers can have either sign and start at zero.
    for i = 1:alg.Nregion
        si{i} = ones(decoupled_nlp(i).Nsi,1);
        lam_iq{i} = si{i};
        lam_eq{i} = sparse(decoupled_nlp(i).Neq,1);
        dsi{i} = zeros(decoupled_nlp(i).Nsi,1);
        dlam_iq{i} = dsi{i};
        dlam_eq{i} = lam_eq{i};
        dxi{i} = zeros(decoupled_nlp(i).Nxi,1);
    end
    alphap = sparse(1,1);
    alphad = sparse(1,1);
    lam_cons    = lam_cons_0;
    rho    = logg.rho(1);
    mu     = logg.mu(1);
    tau_min    = 0.995;
    sens(alg.Nregion) = localDerivative;
    sens_local(alg.Nregion) = localDerivative;
    flag   = false;
    % Measure each region separately for the serial and estimated parallel times.
    [local,et_local,fival,vi,iter_local,alphapi,alphadi] = deal(zeros(alg.Nregion,1));
    local = uint64(local);
    if alg.option.print_level == 1
        fprintf('%4s %13s %10s %10s %8s %10s %10s %9s\n', ...
            'iter', 'cost', 'inf_pr', 'inf_du', 'log(mu)', 'alpha_du', 'alpha_pr', 'max_local');
    end
    % One pass evaluates a local point. A coordination step follows only
    % if the solver will use its result to start another pass.
    tStart = tic;
    while logg.iter <= alg.option.iter_max && ~flag
        k = logg.iter;
        % 1. Apply the previous coordination step, then solve the local
        % barrier problems. Every region sees the same lambda and mu.
        for i = 1:alg.Nregion
            local(i) = tic;
            % Primal variables, slacks and equality multipliers share
            % alphap. The positive inequality multipliers use alphad.
            zi{i}             = xi{i} + alphap*dxi{i};
            si{i}             = si{i} + alphap*dsi{i};
            lam_eq{i}         = lam_eq{i}  + alphap*dlam_eq{i};
            lam_iq{i}         = lam_iq{i}  + alphad*dlam_iq{i};
            if any([si{i};lam_iq{i}] <= 0) || ...
                    any(~isfinite([zi{i};si{i};lam_eq{i};lam_iq{i};lam_cons]))
                error('baladin:numerical','Invalid step in region %d at iteration %d.', i, k);
            end
            [xi{i},si{i},lam_iq{i},lam_eq{i},sens_local(i),info{i}] = ...
                decoupled_nlp(i).solve_NLP(zi{i},si{i},lam_iq{i},lam_eq{i},lam_cons,rho,mu);
            et_local(i) = toc(local(i));
            iter_local(i) = info{i}.iter;
            fival(i) = info{i}.fval;
            vi(i) = info{i}.viol;
        end
        logg.X(:,k) = vertcat(xi{:});
        logg.Z(:,k) = vertcat(zi{:});
        logg.lam(:,k) = lam_cons;
        logg.iter_local(:,k) = iter_local;
        logg.fival(:,k) = fival;
        logg.viol_constraint(k) = norm(vi,'inf');

        % 2. Evaluate the residual at mu for barrier reduction and at
        % zero for convergence. Both use the same xi and multipliers.
        logg.mu(k) = mu;
        [flag, consensus_res, logg] = alg.coupled_qp.check_termination_condition(xi,logg,sens_local);
        % alphap and alphad denote beta^p and beta^d in (9). The serial
        % update uses alphap for x, s, lam_eq and lam_cons, and alphad
        % for lam_iq. These fractions differ from (10c) and (10d).
        % Record the fractions applied on entry to this iteration. The
        % first point has no incoming coordination step. The fractions
        % computed below belong to the next point, if one is evaluated.
        logg.alpha(k,:) = [full(alphad), full(alphap)];
        if alg.option.print_level == 1
            % Use the residuals and step count from the termination check.
            % Only the display takes log10. The stored mu stays positive.
            fprintf('%4d %13.5E %10.2E %10.2E %8.1f %10.2E %10.2E %9d\n', ...
                k, sum(fival), logg.primal_residual(k), logg.dual_residual(k), ...
                log10(logg.mu(k)), logg.alpha(k,1), logg.alpha(k,2), logg.max_local(k));
        end
        if flag || k == alg.option.iter_max
            % No Newton solve is needed at the last point. In particular,
            % reaching the iteration limit does not imply convergence.
            % Count the final regional evaluation. Its coordinator time
            % stays zero because there is no further coordination step.
            logg.et.local(:,k) = et_local;
            logg.Y(:,k) = logg.X(:,k);
            break
        end

        % 3. Keep the initial target for the first coordination step.
        % Later reductions use the smaller of a linear and a superlinear
        % update. The floor keeps the target positive near convergence.
        if logg.barrier_kkt(k) <= 10*mu && k > 1
            mu = max(alg.option.tol/100, min(mu/5, mu^1.5));
        end
        % Condense only after choosing mu. Each region retains the response
        % columns it needs later to recover the full primal and dual steps.
        for i = 1:alg.Nregion
            local(i) = tic;
            [sens(i),sens_local(i)] = sens_local(i).condensing_derivatives(0,mu);
            et_local(i) = et_local(i)+toc(local(i));
        end
        global_et = tic;
        alg.coupled_qp = alg.coupled_qp.initial_QP(sens,consensus_res,lam_cons,mu,k);
        tau = max(tau_min,1-mu);

        % 4. Sum each region's contribution in common voltage row order.
        % C_sum = [I ... I] adds vertically stacked regional blocks.
        % Only the maps between regions and rows determine its size.
        % Reuse it for all iterations of this solve.
        if k == 1
            C_sum = repmat(speye(alg.Nlam),1,alg.Nregion);
        end
        % Substituting the local responses into sum_i Ai*(xi+dxi)=b
        % gives W*dlam = -h in (7). Bbar stores W and hbar stores h.
        Bbar  = C_sum*vertcat(sens(:).Bbar);
        hbar  = alg.coupled_qp.bQP + C_sum*vertcat(sens(:).hbar) + C_sum*vertcat(sens(:).hbar_mu)*mu;
        % Solve the scaled system using MATLAB backslash.
        dlam = localDerivative.solve_scaled(-Bbar, hbar);
        logg.et.global(k) = toc(global_et);

        % 5. Recover each regional direction at the chosen mu. The
        % fraction limits keep s and lam_iq positive separately.
        for i = 1:alg.Nregion
            local(i) = tic;
            [dxi{i},dsi{i},dlam_eq{i},dlam_iq{i}] = sens_local(i).recovery_from_dual_condensed(dlam,mu);
            alphapi(i) = fraction2boundary(si{i},dsi{i},tau);
            alphadi(i) = fraction2boundary(lam_iq{i},dlam_iq{i},tau);
            et_local(i) = et_local(i)+toc(local(i));
        end
        p = vertcat(dxi{:});

        % 6. Use the most restrictive fraction across all regions for
        % each block. lam_cons and lam_eq share the primal fraction.
        % Apply dlam now and the regional increments at the next entry.
        % Time this separately so regional recovery is counted only once.
        global_et = tic;
        alphap = min(alphapi);
        alphad = min(alphadi);
        lam_cons = lam_cons+alphap*dlam;
        logg.et.global(k) = logg.et.global(k) + toc(global_et);

        % X contains the local solutions used for the stopping test.
        % Y is the next proximal center.
        logg.global_steplength(k) = norm(alphap*p,2);
        logg.Y(:,k) = logg.X(:,k)+alphap*p;
        logg.mu(k+1) = mu;
        logg.et.local(:,k) = et_local;
        logg.rho(k+1) = rho;
        logg.iter = k + 1;
    end
    logg.computing_time = toc(tStart);
    xopt_stacked = vertcat(xi{:});
    xopt = xi;

    % The break above leaves iter at the last evaluated point. Keep its
    % cost and residuals even on an iteration limit, including iter_max = 1.
    logg = logg.post_loop_dataprocessing();
    logg.flag = flag;
end
