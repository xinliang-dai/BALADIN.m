function nlp = build_barrier_functions(nlp,x0,Df)
    % build_barrier_functions - Convert two-sided bounds to barrier rows.
    %
    %   nlp = nlp.build_barrier_functions(x0, Df)
    %
    %   The SQP solver works with c(x) + s = 0, e(x) = 0 and s > 0.
    %   The rows of nlp.barrier_funs.con(x,s) and their multipliers are
    %
    %     Nlineq   Variable limits             lam_iq
    %     Nnineq   Nonlinear limits            lam_iq
    %     Nneq     Nonlinear equalities        lam_eq
    %     Nleq     Fixed variables             lam_eq
    %
    %   Each of the first Niq = Nlineq + Nnineq rows gets one slack.
    %   The last Neq = Nneq + Nleq rows have no slack. The order inside
    %   each inequality block is upper only, lower only, upper sides of
    %   intervals, then lower sides of the same intervals.
    %
    %   For lambda = [lam_iq;lam_eq], evaluate the x derivatives with
    %     [grad,Ji,Je,Hess] = nlp.barrier_funs.sens(x,lambda);
    %   With three outputs it returns [grad,J,Hess] with J = [Ji;Je].
    %   Df scales the objective across regions. The nonlinear row scales
    %   are local, determined at x0 and held fixed during the solve.
    %
    % See also decoupledNLP.solve_nlp_sqp, localFuns.

    % Bound classification follows MIPS. See THIRD_PARTY_NOTICES.md
    % in the project root for the upstream copyright and license.

    % Keep the original width even for unbounded rows. The derivative
    % callback still expects one multiplier per row of con(x).
    Ncon = nlp.Neq+nlp.Niq;
    [leq,lgt,llt,ldb] = split_bounds(nlp.original_funs.lbx, nlp.original_funs.ubx);
    % A two-sided limit requires two slacks.
    Nlineq = numel(lgt)+numel(llt)+numel(ldb)*2;
    Nleq   = numel(leq);
    % For an upper bound use x - ub <= 0. For a lower bound use
    % lb - x <= 0, hence the negative rows of the identity in Ai.
    % This local Ai selects variable limits. The property nlp.Ai
    % couples the regional voltages in the consensus equations.
    AA = speye(nlp.Nxi);
    Ae  = AA(leq,:);
    be  = nlp.original_funs.ubx(leq,1);
    cleq = @(x) Ae*x -be;
    Ai  = [AA(llt,:);-AA(lgt,:);AA(ldb,:);-AA(ldb,:)];
    bi  = [nlp.original_funs.ubx(llt,1);-nlp.original_funs.lbx(lgt,1);...
        nlp.original_funs.ubx(ldb,1);-nlp.original_funs.lbx(ldb,1)];
    % Select columns explicitly so even an empty block is 0-by-1.
    clineq = @(x,s) Ai*x -bi + s(1:Nlineq,1);
    if Ncon
        % Split nonlinear bounds using the same sign convention as Ai.
        % Fully unbounded rows drop out of both selectors. For example,
        % a fixed voltage magnitude is enforced at its owner. Its copy
        % still has a raw magnitude row, with both bounds infinite.
        [neq,ngt,nlt,ndb] = split_bounds(nlp.original_funs.lbcon, nlp.original_funs.ubcon);
        Nneq   = numel(neq);
        Nnineq = numel(ngt)+numel(nlt)+numel(ndb)*2;
        re  = nlp.original_funs.ubcon(neq,1);
        ri  = [nlp.original_funs.ubcon(nlt,1);-nlp.original_funs.lbcon(ngt,1);...
            nlp.original_funs.ubcon(ndb,1);-nlp.original_funs.lbcon(ndb,1)];
        % Select the same raw row twice for a voltage interval. Before
        % scaling, the upper row is |V|^2 - Vmax^2 and the lower row
        % is Vmin^2 - |V|^2. Their Jacobian rows have opposite signs.
        Ce     = sparse(1:Nneq,neq,ones(Nneq,1),Nneq,Ncon);
        Ci     = sparse(1:Nnineq, [nlt;ngt;ndb;ndb],...
            [ones(numel(nlt),1); -ones(numel(ngt),1); ones(numel(ndb),1); -ones(numel(ndb),1)],...
            Nnineq,Ncon);
        if isempty(nlp.original_funs.sens) || isempty(Df)
            error('baladin:derivatives', 'Automatic scaling requires derivatives and a cost scale.');
        end
        % Each row with infinity norm above gmax gets a factor
        % gmax / norm(row,inf). Smaller rows, including zero rows,
        % retain unit scale. Variable bounds already have unit
        % coefficients and are handled separately by Ae and Ai.
        lam       = sparse(Ncon,1);
        [~,Jac,~] = nlp.original_funs.sens(x0,lam);
        Je = Ce*Jac;
        Ji = Ci*Jac;
        gmax = nlp.option.gmax;
        dce = gmax ./ max(gmax, full(max(abs(Je), [], 2)));
        dci = gmax ./ max(gmax, full(max(abs(Ji), [], 2)));
        Dce = spdiags(dce, 0, Nneq, Nneq);
        Dci = spdiags(dci, 0, Nnineq, Nnineq);
        Ce = Dce*Ce;
        Ci = Dci*Ci;
        Cnon = [Ci;Ce];
        % Slacks are defined in scaled units. Scale each right-hand
        % side once, then add the slack with an identity Jacobian.
        rhs = [Dci*ri; Dce*re];
        nonlinear = @(x,s) Cnon * nlp.original_funs.con(x) - rhs ...
                         + [s(Nlineq+1:end,1); zeros(Nneq,1)];
    else
        Nnineq = 0;
        Nneq = 0;
        Ci = sparse(0,0);
        Ce = sparse(0,0);
        Cnon = sparse(0,0);
        nonlinear = @(x,s) zeros(0,1);
    end
    nlp.Neq   = Nleq+Nneq;
    nlp.Niq = Nlineq+Nnineq;
    nlp.Nsi = nlp.Niq;
    % The logarithmic term acts on the slacks only. The regional cost
    % callback still returns physical cost for reporting to the user.
    e   = ones(1,nlp.Niq);
    f_b = @(x,s,mu) Df*nlp.original_funs.f(x) - mu*(e*log(s));
    constraint = @(x,s) vertcat(clineq(x,s), nonlinear(x,s), cleq(x));

    % The original callback forms the Hessian of f + lambda' * con.
    % For a two-sided row the signed multiplier before dividing by Df
    % is d_upper*lam_upper - d_lower*lam_lower. Cnon' accumulates these
    % terms in raw row order. The zero blocks skip affine variable
    % bounds, whose second derivatives vanish. Dividing by Df here
    % cancels the multiplication by Df in barrier_derivative for the
    % constraint terms, leaving the cost curvature scaled by Df.
    Con_full   = [sparse(Ncon,Nlineq),Cnon'/Df,sparse(Ncon,Nleq)];
    nlp.barrier_funs = localFuns(f_b,-inf*ones(nlp.Nxi,1),inf*ones(nlp.Nxi,1),...
                    constraint,sparse(nlp.Neq+nlp.Niq,1),sparse(nlp.Neq+nlp.Niq,1));
    nlp.barrier_funs.sens = @(x,lambda) barrier_derivative(nlp.original_funs.sens,Ae,Ai,Ce,Ci,x,Con_full*lambda,Df);
    % Pad variable and nonlinear selectors to share the row order of
    % Ji and Je. For example, Je = Ce * J_original + Be.
    nlp.Ci = [sparse(Nlineq,Ncon);Ci];
    nlp.Ce = [Ce;sparse(Nleq,Ncon)];
    nlp.Bi = [Ai;sparse(Nnineq,nlp.Nxi)];
    nlp.Be = [sparse(Nneq,nlp.Nxi);Ae];
end

function [eq,gt,lt,db] = split_bounds(lb,ub)
    % Classify each row once. A finite interval yields separate upper
    % and lower rows. A fully unbounded row yields neither.
    % gt and lt index lower-only and upper-only bounds, respectively.
    fixed = isfinite(lb) & lb == ub;
    eq = find(fixed);
    gt = find(isfinite(lb) & ~isfinite(ub));
    lt = find(~isfinite(lb) & isfinite(ub));
    db = find(~fixed & isfinite(lb) & isfinite(ub));
end

function [grad,Ji,Je,Hess] = barrier_derivative(sens,Ae,Ai,Ce,Ci,x,lambda,Df)
    % The callback receives multipliers in the original con(x) order.
    % Form derivatives with respect to x only. The derivative of c+s
    % with respect to s is the identity, used directly in solve_nlp_sqp.
    [grad, jacobian, Hess] = sens(x,lambda);
    Je = [Ce*jacobian;Ae];
    Ji = [Ai;Ci*jacobian];
    grad = grad*Df;
    Hess = Hess*Df;
    % The three-output form returns [grad, combined Jacobian, Hessian].
    if nargout<4
        Ji = vertcat(Ji,Je);
        Je = Hess;
    end
end
