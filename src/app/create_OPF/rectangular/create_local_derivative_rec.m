function [g_out,J_out,H_out, invGxu] = create_local_derivative_rec(u,w,pg,lam,Ybus,Yf,Yt,Cg,Cf,Ct,Ccore,Nbus,Ngen,Nbranch,idx_limit,idx_ref,cost_param, ineq_line,C)
    % create_local_derivative_rec - Differentiate the rectangular OPF.
    %
    %   [g, J, H] = create_local_derivative_rec(...)
    %
    %   g is the cost gradient and each row of J differentiates one
    %   constraint with respect to [U; W; Pg; Qg]. H is the symmetric
    %   Hessian of cost + lam' * constraints. The callback created by
    %   parseDistProblem.create_local_opf_rec binds all case data.
    %
    %   lam follows noncon(x) before barrier scaling or bound splitting.
    %   Row blocks are |V|^2, rated from ends, rated to ends, core P
    %   balances, core Q balances and fixed variables, in that order.
    %   idx_ref lists all fixed variables, including W at the reference.
    %   cost_param(:,1:2) holds the slope and intercept of d cost/d Pg.
    %   Use lam = [] or zeros to evaluate the objective Hessian alone.
    %
    %   [gr,Jr,Hr,invGxu] returns reduced derivatives. With
    %   D = C.Cu - C.Cx*invGxu, these are D'*g, J_ineq*D and D'*H*D.
    %   Serial BALADIN uses the full-space three-output form
    %   and performs its own condensation later.
    %
    % See also create_local_jacobian_volt_rec, create_local_jacobian_eq_rec,
    %          create_local_lagrangian_hessian_rec, create_local_derivative_bl_rec.

    % Scaling needs only g. The Pg block starts after both voltage blocks,
    % even when no generators belong to this region.
    if nargout<2
        Nx       =  (Nbus+Ngen)*2;
        gp       = cost_param(:,1).*pg+cost_param(:,2);
        idx_g    = (1:Ngen) + Nbus*2;
        g_out = sparse(idx_g,ones(Ngen,1),gp, Nx,1);
    else
        % Empty multipliers request objective curvature alone. The cost
        % Hessian is generally nonzero even at zero constraint prices.
        lam = lam(:);
        flag_hess = any(lam);
        % Here Nlimit counts rated branches. The constraint vector has
        % 2*Nlimit line rows because both ends of each branch are rated.
        Nlimit   = numel(idx_limit);
        % With P_MW = baseMVA*pg, the quadratic cost derivative is
        % 2*c2*baseMVA^2*pg + c1*baseMVA. The two coefficients have
        % already been scaled by create_local_opf_rec.
        idx_g    = (1:Ngen) + Nbus*2;
        Nx       =  (Nbus+Ngen)*2;
        gp       = cost_param(:,1).*pg+cost_param(:,2);
        grad     = sparse(idx_g,ones(Ngen,1),gp, Nx,1);
        % A single squared-magnitude row carries both voltage bounds.
        J_ineq   = create_local_jacobian_volt_rec(u,w,Nbus,Ngen);
        % Nodal balances precede all fixed-variable equalities.
        J_eq     = create_local_jacobian_eq_rec(u,w,Ybus,Cg,Ccore,Nbus,Ngen,idx_ref);
        % The cost coefficients already include baseMVA factors. The
        % affine fixed-variable equalities contribute no second derivative.
        if flag_hess
            Hess     = create_local_lagrangian_hessian_rec(cost_param(:,1),lam,Ybus,Ccore,Nbus,Ngen,Nlimit);
        else
            Hess = sparse(idx_g,idx_g,cost_param(:,1),Nx,Nx);
        end
        if ~isempty(idx_limit)
            % Constraint rows start with Nbus squared magnitudes followed
            % by the two ends of rated branches. Expand multipliers back
            % to all branch rows so they align with Yf and Yt.
            if flag_hess
                [lam_f, lam_t]   = deal(sparse(size(Yf,1),1));
                lam_f(idx_limit) = lam((1:Nlimit)+Nbus);
                lam_t(idx_limit) = lam((1:Nlimit)+Nbus+Nlimit);
                Lam_f            = diag_sparse(lam_f);
                Lam_t            = diag_sparse(lam_t);
                [J_bl, Hess_bl]  = create_local_derivative_bl_rec(u,w,Lam_f,Lam_t,Yf,Yt,Nbus,Ngen,Nbranch,idx_limit,Cf,Ct,ineq_line);
            else
                J_bl  = create_local_derivative_bl_rec(u,w,[],[],Yf,Yt,Nbus,Ngen,Nbranch,idx_limit,Cf,Ct,ineq_line);
                Hess_bl =  sparse(Nx,Nx);
            end
            J_ineq           = vertcat(J_ineq,J_bl);
            Hess             = Hess+Hess_bl;
        end
        if nargout<4
            J_out   = vertcat(J_ineq,J_eq);
            H_out = Hess;
            g_out = grad;
        else
            % Differentiate equality feasibility with respect to controls.
            % The implicit derivative is -Gx\Gu, with the minus sign
            % applied when forming the reduced Jacobian and Hessian.
            Gx       = J_eq*C.Cx;
            Gu       = J_eq*C.Cu;
            determin = det(Gx);
            if determin~=0
                invGxu = Gx\Gu;
            else
                invGxu = lsqminnorm(Gx,Gu);
            end
            Hess   = triu(Hess.',1) + tril(Hess);
            Gxu    = C.Cx*invGxu;
            % A control step du induces a full step D*du with
            % D = C.Cu - Gxu. Expand D'*Hess*D using the cross term
            % GHxu and project the inequality rows onto the same step.
            GHxu   =  Gxu'*(Hess*C.Cu);
            HH     = C.Cu'*Hess*C.Cu +  Gxu'*Hess*Gxu - GHxu - GHxu';
            J_out = J_ineq*C.Cu - J_ineq*Gxu;
            H_out = HH;
            % Apply the chain rule to cost as well. In a single region
            % fixing W_ref can make the first Pg a dependent variable.
            % Its cost changes when any control changes that dispatch.
            g_out = C.Cu'*grad - Gxu'*grad;
        end
    end
end
