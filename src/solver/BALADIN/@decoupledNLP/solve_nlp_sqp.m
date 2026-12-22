function [x,s,lam_iq,lam_eq,sens,info] = solve_nlp_sqp(nlp,z,s,lam_iq,lam_eq,lam_cons,rho,mu)
    % solve_nlp_sqp - Compute the regional barrier step for BALADIN.
    %
    %   [x,s,lam_iq,lam_eq,sens,info] = ...
    %       nlp.solve_nlp_sqp(z,s,lam_iq,lam_eq,lam_cons,rho,mu)
    %
    %   z is both the initial point and the fixed center of the proximal
    %   penalty, whose weight is rho. mu sets the complementarity target
    %   s.*lam_iq = mu. The consensus multiplier stays fixed throughout.
    %   At this target the regional problem takes the form
    %
    %     minimize   Df*f(x) - mu*sum(log(s)) + lam_cons'*Ai*x
    %                + (rho/2)*(x-z)'*sigma*(x-z)
    %     subject to ciq(x) + s = 0, ceq(x) = 0, s > 0.
    %
    %   In (5), lam_cons, lam_eq and lam_iq denote lambda, gamma_ell
    %   and kappa_ell. Ji and Je are the row Jacobians R_ell and J_ell.
    %   Ai is the region's consensus block. ciq and ceq include the
    %   transformed variable bounds. lam_iq must remain positive and
    %   lam_eq may have either sign. Supply one entry per matching row.
    %
    %   sens holds the point's derivatives and residuals for coordination.
    %   info.iter counts local Newton steps. info.fval and info.viol
    %   measure cost and local bound violation before scaling.
    %
    % See also decoupledNLP.build_barrier_functions, fraction2boundary,
    %          localDerivative.condensing_derivatives.

    i = 0;
    sens = localDerivative;
    max_iter = 200;
    % tol_nlp governs this inexact regional solve. The BALADIN loop
    % checks its own tolerance against the original KKT conditions.
    tol_nlp = max(mu*10,0.1);
    tau = max(0.995,1-mu);
    % With a nonzero consensus multiplier and mu strictly below 0.01,
    % evaluate all derivatives at z and let the coordinator supply the
    % correction. A zero multiplier keeps the local solve active, even
    % if the user starts the algorithm with a small mu.
    if norm(lam_cons,1) > 0 && mu < 1e-2
        max_iter = 0;
    end

    % Keep the multiplier blocks as columns even in regions with no
    % equalities or no inequality limits. In MATLAB [] is 0-by-0.
    s = s(:);
    lam_iq = lam_iq(:);
    lam_eq = lam_eq(:);
    Niq    = nlp.Niq;
    Neq    = nlp.Neq;
    Ncon   = Niq+Neq;
    Nx     = nlp.Nxi;
    s_max  = 1;
    e1     = ones(Niq,1);
    % Request zero slacks here so ciq contains c(x) alone. Add s when
    % measuring primal feasibility and when recovering the slack step.
    x      = z;
    fval   = nlp.original_funs.f(z);
    cval = nlp.barrier_funs.con(z,sparse(Niq,1));
    ciq  = cval(1:Niq,1);
    ceq  = cval(Niq+1:Niq+Neq,1);
    % Multipliers follow the same order as the transformed constraints.
    lam_ncon = [lam_iq;lam_eq];
    [sens.grad, sens.Ji, sens.Je, sens.Hess] = nlp.barrier_funs.sens(z,lam_ncon);
    % Lx omits the proximal term. At x = z that term vanishes, and
    % later it belongs only to the local stopping test and Newton solve.
    Lx = sens.grad + nlp.Ai'*lam_cons + sens.Ji'*lam_iq + sens.Je'*lam_eq;
    % Divide the stationarity residual by the mean absolute multiplier
    % only when that mean exceeds one. Small multipliers therefore leave
    % the absolute tolerance unchanged.
    sd = max(s_max,norm(lam_ncon,1)/max(1,Ncon))/s_max;
    feascond = norm([ceq;ciq+s],inf);
    gradcond = norm(Lx,inf) / sd;
    compcond = norm(s.*lam_iq-e1*mu,inf);
    if any(~isfinite([feascond;gradcond;compcond;fval;Lx])) || any([s;lam_iq] <= 0)
        error('baladin:numerical', 'Invalid local residual or nonpositive slack or multiplier.');
    end
    converged = false;
    print_level = nlp.option.print_level > 1;
    if print_level
        fprintf('\n it      objective   inf_pr    compl   inf_du lgmu    ||d||     a_pr     a_du');
        fprintf('\n---  ------------- -------- -------- -------- ---- -------- -------- --------');
        fprintf('\n%3d  %13.5E %8.2E %8.2E %8.2E', i, fval, feascond, compcond, gradcond);
    end

    while ~converged && i < max_iter
        i = i + 1;
        % Linearize slack feasibility and complementarity at (x,s,lam_iq).
        %   Ji*dx + ds = -ciq - s
        %   s.*dlamiq + lam_iq.*ds = mu - s.*lam_iq
        % Substitution gives dlamiq = ratio*Ji*dx + (lam_iq.*ciq+mu)./s.
        % The first term adds curvature to M, the second a residual to N.
        % The local proximal term contributes to both of these blocks.
        ratio = spdiags(lam_iq./s,0,Niq,Niq);
        M = sens.Hess + sens.Ji' * ratio * sens.Ji + rho*nlp.sigma;
        N = Lx + sens.Ji' * ((lam_iq.*ciq + mu)./s) + rho*nlp.sigma*(x-z);
        % The first Nx rows enforce stationarity. The last Neq
        % rows enforce Je*dx = -ceq, leaving dlameq unrestricted.
        % Equilibrating K limits scale differences as s approaches
        % zero, when entries of lam_iq./s can be large.
        K = [M,sens.Je';sens.Je,sparse(Neq,Neq)];
        dxdlameq = localDerivative.solve_scaled(K,[-N;-ceq]);
        % Recover the two eliminated directions from the same linearized
        % constraints used above. Only s and lam_iq must stay positive.
        dx     = dxdlameq(1:Nx, 1);
        dlameq = dxdlameq((1:Neq)+Nx, 1);
        ds     = - ciq - s - sens.Ji * dx;
        dlamiq = -lam_iq + (mu - lam_iq.*ds)./s;
        % Apply alphap to x, s and the free equality multipliers. Limit
        % alphad independently so lam_iq stays positive. The fraction
        % rule keeps at least 1-tau of each positive entry after a step.
        alphap = fraction2boundary(s,ds,tau);
        alphad = fraction2boundary(lam_iq,dlamiq,tau);
        x = x + alphap * dx;
        s = s + alphap * ds;
        lam_iq = lam_iq  + alphad * dlamiq;
        lam_eq = lam_eq  + alphap * dlameq;
        if any(~isfinite([x;s;lam_eq;lam_iq])) || any([s;lam_iq] <= 0)
            error('baladin:numerical', 'Invalid local step. Check the starting point and partition.');
        end

        % Reevaluate the Lagrangian Hessian at the new local multipliers.
        [sens.grad, sens.Ji, sens.Je, sens.Hess] = nlp.barrier_funs.sens(x,sparse([lam_iq;lam_eq]));
        fval = nlp.original_funs.f(x);
        cval = nlp.barrier_funs.con(x,sparse(Niq,1));
        ciq  = cval(1:Niq,1);
        ceq  = cval(Niq+1:Niq+Neq,1);
        Lx = sens.grad + nlp.Ai'*lam_cons + sens.Ji'*lam_iq + sens.Je'*lam_eq;
        % The full inequality residual c+s measures whether the current
        % slack is consistent even when c(x) is already strictly negative.
        sd = max(s_max,norm([lam_iq;lam_eq],1)/max(1,Ncon))/s_max;
        feascond = norm([ceq;ciq+s],inf);
        gradcond = norm(Lx + rho*nlp.sigma*(x-z),inf) / sd;
        compcond = norm(s.*lam_iq-e1*mu,inf);
        if any(~isfinite([feascond;gradcond;compcond;fval;Lx]))
            error('baladin:numerical', 'Nonfinite local residual. Check the case and initial point.');
        end
        if print_level
            fprintf('\n%3d  %13.5E %8.2E %8.2E %8.2E %4.1f %8.2E %8.2E %8.2E', ...
                i, fval, feascond, compcond, gradcond, log10(mu),norm([dx;ds],inf),alphap, alphad);
        end
        E = max([feascond,gradcond,compcond]);
        if E <= tol_nlp
            converged = true;
        end
    end
    % Coordination uses stationarity without the local proximal penalty.
    % Recover the same reduced system as above with rho = 0, grouping
    % its residual as sens.grad + mu*sens.grad_mu. The coordinator can
    % then lower mu without another evaluation of the AC derivatives.
    gradcond = norm(Lx,inf) / sd;
    compcond_0 = norm(s.*lam_iq,inf);
    ratio = spdiags(lam_iq./s,0,Niq,Niq);
    sens.grad_mu = sens.Ji' * (1./s);
    sens.grad = Lx + sens.Ji' * (lam_iq.*ciq./s);
    sens.Hess = sens.Hess + sens.Ji' * ratio * sens.Ji;
    sens.gval = ceq;
    % Keep the local point so recovery can use the new barrier target.
    % The affine form dlam_iq = Alam*ds + blam uses the current mu.
    sens.s = s;
    sens.lam_iq = lam_iq;
    sens.lam_eq = lam_eq;
    sens.bs   = -ciq - s;
    sens.blam = -lam_iq + mu./s;
    sens.Alam = -ratio;

    % Sum Ai*x across regions to test consensus. The field dual_residual
    % retains the weighted displacement from z. The serial stopping test
    % uses error and error_0 below for the local optimality conditions.
    sens.primal_residual = nlp.Ai * x;
    sens.dual_residual   = nlp.sigma*(x-z);
    sens.A = nlp.Ai;
    sens.Nx = nlp.Nxi;
    sens.Nlam = nlp.Nlami;
    sens.Neq = Neq;
    % Keep the raw model values for reporting. error uses the barrier
    % target s.*lam_iq = mu and controls when to decrease mu. error_0
    % uses s.*lam_iq = 0 and enters the original OPF stopping test.
    [info.fval,info.viol] = nlp.original_funs.evaluate_trial_point(x,inf);
    sens.error = norm([feascond,gradcond,compcond],inf);
    sens.error_0 = norm([feascond,gradcond,compcond_0],inf);
    info.iter = i;
end
